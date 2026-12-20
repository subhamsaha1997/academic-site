// Kernel 2. Each warp owns one right-hand side and shares A with 31 others.
#include "benchmark.cuh"

__global__ void warpSolve(Tile t) {
    __shared__ float A[width][width];
    __shared__ float x[width][width];
    const int lane = threadIdx.x % width;
    const int warp = threadIdx.x / width;
    const int rhs = blockIdx.x * width + warp;
    const std::size_t idx = std::size_t(rhs) * t.n + lane;
    const bool valid = rhs < t.k && lane < t.rows;

    // Even warps without a right-hand side help load A and reach both barriers.
    if (warp < t.rows && lane < t.cols) A[warp][lane] = t.A[warp * t.n + lane];
    x[warp][lane] = valid ? t.B[idx] : 0.0f;
    __syncthreads();

    float v = x[warp][lane];
    for (int i = 0; i < t.rows; ++i) {
        if (lane == i) v /= A[i][i];
        const float xi = __shfl_sync(0xffffffffu, v, i);
        if (lane > i && lane < t.rows) v -= A[lane][i] * xi;
    }
    x[warp][lane] = v;
    __syncthreads();

    if (valid) t.X[idx] = x[warp][lane];
}

__global__ void warpSubtract(Tile t) {
    __shared__ float A[width][width];
    __shared__ float x[width][width];
    const int lane = threadIdx.x % width;
    const int warp = threadIdx.x / width;
    const int rhs = blockIdx.x * width + warp;
    const std::size_t idx = std::size_t(rhs) * t.n + lane;

    if (warp < t.rows && lane < t.cols) A[warp][lane] = t.A[warp * t.n + lane];
    if (rhs < t.k && lane < t.cols) x[warp][lane] = t.X[idx];
    __syncthreads();

    if (rhs < t.k && lane < t.rows) {
        float dot = 0.0f;
        for (int i = 0; i < t.cols; ++i) dot += A[lane][i] * x[warp][i];
        t.B[idx] -= dot;
    }
}

int main(int argc, char **argv) {
    return benchmark(argc, argv, {reinterpret_cast<void *>(warpSolve),
                                  reinterpret_cast<void *>(warpSubtract), width});
}
