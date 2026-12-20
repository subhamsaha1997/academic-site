// Kernel 1. One CUDA block handles one right-hand side.
#include "benchmark.cuh"

__device__ int packed(int row, int col) {
    return row * (row + 1) / 2 + col;
}

__global__ void blockSolve(Tile t) {
    __shared__ float A[width * (width + 1) / 2];
    __shared__ float x[width];
    const int tid = threadIdx.x;
    const std::size_t offset = std::size_t(blockIdx.x) * t.n;

    for (int p = tid; p < width * width; p += blockDim.x) {
        const int row = p / width, col = p % width;
        if (row < t.rows && col <= row)
            A[packed(row, col)] = t.A[row * t.n + col];
    }
    if (tid < t.rows) x[tid] = t.B[offset + tid];
    __syncthreads();

    for (int i = 0; i < t.rows; ++i) {
        if (tid == 0) x[i] /= A[packed(i, i)];
        __syncthreads();

        const int j = i + 1 + tid;
        if (j < t.rows) x[j] -= A[packed(j, i)] * x[i];
        __syncthreads();
    }

    if (tid < t.rows) t.X[offset + tid] = x[tid];
}

__global__ void blockSubtract(Tile t) {
    __shared__ float A[width][width];
    __shared__ float x[width];
    const int tid = threadIdx.x;
    const std::size_t offset = std::size_t(blockIdx.x) * t.n;

    for (int p = tid; p < width * width; p += blockDim.x) {
        const int row = p / width, col = p % width;
        if (row < t.rows && col < t.cols) A[row][col] = t.A[row * t.n + col];
    }
    if (tid < t.cols) x[tid] = t.X[offset + tid];
    __syncthreads();

    if (tid < t.rows) {
        float dot = 0.0f;
        for (int i = 0; i < t.cols; ++i) dot += A[tid][i] * x[i];
        t.B[offset + tid] -= dot;
    }
}

int main(int argc, char **argv) {
    return benchmark(argc, argv, {reinterpret_cast<void *>(blockSolve),
                                  reinterpret_cast<void *>(blockSubtract), 1});
}
