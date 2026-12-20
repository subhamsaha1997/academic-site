---
title: "Writing a triangular solver in CUDA"
date: 2026-12-20
description: "My first CUDA kernel gave 1,024 threads a job that 31 could do. I tried a warp per column, counted the work in the rest of the solver and found a missing edge in my CUDA Graph."
---

Here's how I picked the number of threads per block in my first CUDA
triangular solver, leaving out the check that caps it at 1,024.

<pre class="trsm-code"><code>dim3 blockDim(blocksize * blocksize);</code></pre>

I had a 32 × 32 tile of floats, so I launched 32 × 32 threads. This
worked out quite nicely for loading a square tile into shared memory.
Then I got to the first subtraction and had to find something to do
with the other 993 threads.

In this post I'll work through two implementations of single-precision
TRSM, the BLAS routine for solving a triangular system with multiple
right-hand sides. I want to see how far I can get by changing which
thread owns which number. Halfway through, I'll do a calculation I
should probably have done before writing either kernel.

<table class="trsm-counts">
  <caption>One diagonal solve, 32 rows and 1,024 right-hand sides</caption>
  <thead><tr><th scope="col">Per CUDA block</th><th scope="col">Kernel 1</th><th scope="col">Kernel 2</th></tr></thead>
  <tbody>
    <tr><th scope="row">Threads</th><td>1,024</td><td>1,024</td></tr>
    <tr><th scope="row">Columns solved</th><td>1</td><td>32</td></tr>
    <tr><th scope="row">Threads subtracting at pivot 0</th><td>31</td><td>992</td></tr>
    <tr><th scope="row">Block barriers</th><td>65</td><td>2</td></tr>
    <tr><th scope="row">Floats loaded from A</th><td>528</td><td>1,024</td></tr>
  </tbody>
</table>

These are counts from the code. Both of my first attempts had the
same race in the CUDA Graph. I'll show how it happens below. The
[full source and build instructions](#source-code) include the fix.

## What can I parallelize?

I want to solve $AX=B$. In my test, all three matrices are
1,024 × 1,024 and $A$ is lower triangular. I can pick any column
of $B$ and solve $Ax=b$ without looking at the other columns.
What can I do in parallel *within* a column?

Let's shrink the system to three equations. I've already divided
the first row's right-hand side by its diagonal entry to get
$x_0=2$. Advance the figure by one step.

{{< trsm "solve" >}}

I can subtract $1\times 2$ from 8 and $2\times 2$ from 15 in
parallel. In fact, I can finish updating the last row with $x_0$
even before I know $x_1$. This is the useful bit about writing
forward substitution as a sequence of column updates.

I'll call the diagonal element I'm dividing by the *pivot*. At pivot
$i$ of a 32-row system, I have one division followed by $31-i$
independent multiply-subtracts. I'll use zero-based indices throughout.

## Kernel 1 · One CUDA block per column

For now, let's deal with just the first 32 rows of the full problem.
They depend only on the top-left tile of $A$. I'll need that same
tile for each of the 1,024 columns of $B$.

<pre class="trsm-code"><code>dim3 gridDim(K);         <span class="trsm-comment">// K = 1024 columns</span>
dim3 blockDim(32 * 32);  <span class="trsm-comment">// 1024 threads</span>

<span class="trsm-comment">// Inside the kernel</span>
int tid = threadIdx.x;
int col = blockIdx.x;
const float *b = B + col * N;
float *x = X + col * N;</code></pre>

I've stored $B$ and $X$ in column-major order, so `b[0]` through
`b[31]` are consecutive in memory. $A$ is row-major. I copy just
the lower triangle of its diagonal tile into shared memory, along
with the 32 entries of `b`. Here's the interesting part of
`blockSolve`, with the indexing simplified.

<pre class="trsm-code"><code>__syncthreads();  <span class="trsm-comment">// finish loading the tile</span>
for (int i = 0; i &lt; 32; ++i) {
    if (tid == 0)
        sx[i] /= sA[i][i];
    __syncthreads();

    int j = i + 1 + tid;
    if (j &lt; 32)
        sx[j] -= sA[j][i] * sx[i];
    __syncthreads();
}</code></pre>

The first barrier inside the loop lets everyone read the quotient.
The second makes sure thread 0 sees the updated right-hand side
before it does the next division. That's $1+2\times32=65$ calls
to `__syncthreads()` per block.

Now take thread 31. On its very first iteration it computes
`j = 0 + 1 + 31 = 32`, fails the bounds check and skips the
subtraction. From here on, `j` only gets larger. The same goes for
threads 32 through 1,023.

<details class="trsm-aside">
  <summary>Why did I load 528 floats with 1,024 threads?</summary>
  <p>I used the same block dimensions for two kernels. The update
  kernel loads a full 32 × 32 tile. The solve kernel packs rows of
  length 1, 2, …, 32 into 528 floats. Entry (j, i) lives at
  <code>j * (j + 1) / 2 + i</code>. Even the load leaves 496 threads
  without an entry of A to copy. The obvious control experiment is
  to launch just 32 threads and let each load several entries.
  The loop that loads A already strides by <code>blockDim.x</code>.</p>
</details>

A warp has 32 threads. If I can fit the entire solve into a warp,
I have 31 more warps in the block and plenty of columns left to solve.

## Kernel 2 · One warp per column

I'll give each lane in a warp a *fixed* row. In Kernel 1, thread 0 updated row 1, then row 2,
then row 3. In Kernel 2, lane 7 can load row 7 into a register and
keep it there until it's done.

<pre class="trsm-code"><code>int lane = threadIdx.x % 32;
int warp = threadIdx.x / 32;
int col  = blockIdx.x * 32 + warp;

float v = x[warp][lane];
for (int i = 0; i &lt; 32; ++i) {
    if (lane == i)
        v /= A[i][i];

    float xi = __shfl_sync(0xffffffff, v, i);
    if (lane &gt; i)
        v -= A[lane][i] * xi;
}
X[col * N + lane] = v;</code></pre>

I'm showing a full tile here, with the final store folded into the snippet. My kernel stages the
result through shared memory. It uses one block barrier after the
loads and another before copying the answers out.

What's in lane 7's register? For the first seven iterations it holds
whatever is left of $b_7$. On iteration 7, lane 7 divides by
$A_{77}$. From then on, the very same register holds $x_7$.

One detail matters for smaller inputs. Suppose I have 33 columns.
In the last block, only the first warp has a column to solve. I still
need the other warps to help load $A$. In `warpSolve` I guard the
loads and stores of the right-hand sides and let every lane reach
both barriers and the shuffle.

The [shuffle](https://docs.nvidia.com/cuda/archive/12.6.0/cuda-c-programming-guide/index.html#warp-shuffle-functions)
is how the other lanes get a copy. All 32 lanes execute it, each
offering its own `v`. The last argument selects **one** of those
values, the one in lane `i`. That's why the shuffle sits outside
both `if` statements.

{{< trsm "threads" >}}

Try pivot 30. On the left, thread 0 updates row 31. On the right,
lane 31 of every warp updates row 31 of a different column. Advance
once more and both pictures go blank. There's still a division to do.

Here's a slightly odd consequence. At pivot 0 I have 31 × 1,024
threads doing a subtraction across the first grid. In the second
grid I have 992 × 32. **They're the same number.** I just need
32 times fewer blocks to do the work.

### Did I make the loads worse?

I gave up packing the diagonal tile. Each block now copies all
1,024 floats, zeros and all. But look at the number of copies
I make of that tile across a single grid.

<pre class="trsm-code"><code>Kernel 1   1024 ×  528 × 4 B = 2112 KiB
Kernel 2     32 × 1024 × 4 B =  128 KiB</code></pre>

That's 16.5 times fewer bytes requested for $A$ even though each
block loads almost twice as much. I wouldn't expect to see 16.5 times
less traffic at DRAM. All the blocks read the same addresses, so
caches can absorb a lot of those repeated loads.

There's also a price to pay for making the grid this small. With
32 blocks, at most 32 streaming multiprocessors can work on this
particular launch at once. I'd try varying the number of warps per
block independently of the tile width. [Charara et al.](https://doi.org/10.1002/cpe.4187)
do exactly that in Section 4.1 of their paper on triangular kernels.

## How much of the solver did I just optimize?

So far I've solved the first 32 rows. I now need to subtract their
contribution from the other 992. In block notation, the two
operations I put in my [CUDA Graph](https://docs.nvidia.com/cuda/cuda-programming-guide/04-special-topics/cuda-graphs.html)
are

$$
S_j \colon\quad A_{jj}X_j = B_j,
$$

$$
U_{ij} \colon\quad B_i \gets B_i-A_{ij}X_j,\quad i>j.
$$

Each $A_{ij}$ is 32 × 32. Each $X_j$ is 32 × 1,024. After $S_0$
I have 31 updates, after $S_1$ I have 30, and so on.

Let's count multiplications for **one** right-hand side. Each
diagonal solve uses $31+30+\cdots+1=496$ products. Each update
computes 32 dot products of length 32. There are 32 solves and
496 updates.

<pre class="trsm-code"><code>Diagonal     32 ×  496 =  15,872 products
Off-diag    496 × 1024 = 507,904 products</code></pre>

So for every product in the substitution loop, there are **32
in the update kernel**.
That's where 97% of the products are. The fraction of time
could be quite different, since the divisions have to happen in
sequence. Still, I'd better take a look at `warpSubtract`.

## The update kernel · Reading a column of shared memory

Here's the inner loop. One warp works on one right-hand side,
and one lane computes one dot product.

<pre class="trsm-code"><code>float dot = 0.0f;
for (int i = 0; i &lt; t.cols; ++i)
    dot += A[lane][i] * x[warp][i];

t.B[idx] -= dot;</code></pre>

Take the iteration where `i = 3`. Every lane wants `x[warp][3]`.
They all read the same float, which shared memory can broadcast.
For $A$, the first four lanes want floats 3, 35, 67 and 99.
Those are four different addresses. Where do they land?

For a scalar FP32 load with 32 shared-memory banks, I can take
the word offset modulo 32, numbering banks relative to the start
of the tile. All four addresses land in bank 3. So do the other 28.

{{< trsm "banks" >}}

The [usual fix](https://docs.nvidia.com/cuda/cuda-c-best-practices-guide/index.html#shared-memory-in-matrix-multiplication-c-aat)
is to waste a little memory. Give each row a 33rd float and leave
it empty. Now the first four offsets are 3, 36, 69 and 102, which
land in banks 3, 4, 5 and 6. For any fixed column, the bank index
simplifies to

$$
(33\,\mathrm{lane}+i)\bmod 32
= (\mathrm{lane}+i)\bmod 32.
$$

### The next change I'd test

The extra column costs 32 floats, or 128 bytes per block. In the
downloadable version, I use a separate shared array for each tile.
That makes the experiment a one-line change in `warpSubtract`.

<pre class="trsm-code"><code>__shared__ float A[width][width + 1];</code></pre>

I'd leave the global leading dimension and the loop bounds alone.
Only the distance between successive rows of $A$ in shared memory
changes. I've kept the original 32-float stride in both versions so
I can measure the effect of padding separately.

## Before timing anything, can I get the right answer?

Go back to the last line of the update kernel, `t.B[idx] -= dot`.
Within a launch every thread writes to a different location. What
about two launches?

My first graph made $U_{ij}$ wait for $S_j$, and $S_i$ wait for all
the updates to row $i$. I thought that covered the dependencies.
Try it on the three equations from the beginning. The last row
starts at 15. $U_{20}$ subtracts 4 and $U_{21}$ subtracts 3.
Pay attention to the value that the second kernel **reads**.

{{< trsm "race" >}}

Both kernels can read 15. One writes 11, the other writes 12,
and the solve sees 12. It waited for both kernels, just as I asked
it to. Unfortunately, the answer is now $12/2=6$.

Click **Add the edge**. The second kernel reads 11, writes 8
and I get $x_2=4$. I now keep a handle to the most recent
writer to each block row. Here is how
I collect the dependencies for a node in `graph.cuh`.

<pre class="trsm-code"><code>cudaGraphNode_t deps[2];
int num_deps = 0;
if (solution)         deps[num_deps++] = solution;
if (last_update[row]) deps[num_deps++] = last_update[row];</code></pre>

An update waits for the solve that produced its input and for
the previous update to its destination, if there is one. I pass
both dependencies to `cudaGraphAddKernelNode` and save the new
node in `last_update[row]`. When I get to the diagonal solve,
I only have to wait for that last writer.

This chains writes to the same block row. I can still overlap
$U_{20}$ with $S_1$, which was the reason I wanted a graph in the
first place. The `depend(inout:row[i])` in
[SLATE's triangular solve](https://icl.utk.edu/files/publications/2019/icl-utk-1407-2019.pdf#page=28)
is worth a second look here.

<details class="trsm-aside">
  <summary>Do I really need all 528 kernel nodes?</summary>
  <p>After solving block row 0 I launch 31 updates. Only the update to
  row 1 can get me started on the next solve. What if I launch that
  one separately and combine the other 30 into a single matrix
  multiplication?</p>
  <p>Repeating this at each step gives 32 solves, 31 next-row updates
  and 30 larger updates. That's 93 nodes. I'd have to order the large
  updates and make each next-row update wait for the previous large
  update. Now row 2 might have to wait for 29 other rows before I
  can touch it again. How many rows to keep separate is the
  <em>lookahead</em> parameter in SLATE.</p>
</details>

## What I'd benchmark first

I'd start with a much less interesting change than the shuffle.
In Kernel 1 I'd give the solve nodes 32 threads and leave
the update nodes at 1,024. How much of the gain
I hope to get from Kernel 2 could I have got by deleting a multiply
in the launch configuration?

The programs below already compare the complete graph with
`cublasStrsm`. Next I'd time the diagonal solve and the update
separately and repeat the experiment with padding in the update
kernel.

<details class="trsm-aside">
  <summary>Why does the cuBLAS call say UPPER?</summary>
  <p>I wrote A into memory row by row. cuBLAS reads it column by
  column, so it sees the transpose of my lower triangular matrix.
  I tell it which half to read with <code>CUBLAS_FILL_MODE_UPPER</code>
  and ask it to transpose that matrix with <code>CUBLAS_OP_T</code>.
  B is already column-major. The solution overwrites it.</p>
</details>

One last detail that's easy to miss. My graph modifies $B$ in
place. If I instantiate it once and replay it a hundred times,
I need to restore $B$ **before every replay**, including warm-ups.
Otherwise I'm solving a hundred different problems.

## Source code

Open any file to read it here, or download all five into the same
directory. The two kernels share the [graph builder and benchmark](https://github.com/subhamsaha1997/academic-site/tree/main/static/files/trsm).
The listings below come from the same files the compiler reads.

{{< trsm-source >}}

With a CUDA-capable GPU, the CUDA Toolkit (12 or newer), cuBLAS
and Make installed, run

<pre class="trsm-code"><code>make check
./gtrsm
./gtrsm-warp</code></pre>

`make check` runs each solver on 40 combinations of matrix sizes
and right-hand sides, including 65 rows and 33 columns. That's a
useful case to try first. Two updates write to the last block row,
which has only one row in it, and the last group of right-hand
sides has just one column.

Without arguments each program solves the 1,024 × 1,024 example.
It forms $B$ from a known $X$ using double-precision accumulation,
warms up once and reports the median of 11 GPU event timings for
each solver. Graph setup, input resets and host transfers are outside
the timed interval. I check the last result against $X$ and divide
the largest absolute entry of $AX-B$ by the largest absolute entry
of $B$. The examples fail if either error exceeds 0.0001 or an
answer is nonfinite.

<aside class="trsm-aside">I borrowed the worklog format from
<a href="https://siboehm.com/articles/22/CUDA-MMM">Simon Boehm's CUDA matrix multiplication post</a>.
The figures here illustrate the indexing and one possible ordering
of memory accesses. The performance comparison is still open.</aside>
