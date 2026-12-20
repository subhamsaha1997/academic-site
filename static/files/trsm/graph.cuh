#pragma once

#include <cuda_runtime.h>

#include <algorithm>
#include <cstddef>
#include <cstdio>
#include <cstdlib>
#include <vector>

inline void check_cuda(cudaError_t status, const char *call, int line) {
    if (status != cudaSuccess) {
        std::fprintf(stderr, "%s (line %d): %s\n", call, line, cudaGetErrorString(status));
        std::exit(EXIT_FAILURE);
    }
}

#define CUDA_CHECK(call) check_cuda((call), #call, __LINE__)

constexpr int width = 32;

// Pointers start at the tile. A is row-major, X and B are column-major.
// The leading dimension is n even when the last tile has fewer than 32 rows.
struct Tile {
    const float *A;
    float *X;
    float *B;
    int n, k, rows, cols;
};

struct Kernels {
    void *solve;
    void *update;
    int columns_per_block;
};

inline cudaGraphExec_t build_graph(int n, int k, const float *A, float *X,
                                   float *B, Kernels kernels) {
    cudaGraph_t graph;
    CUDA_CHECK(cudaGraphCreate(&graph, 0));
    const int count = 1 + (n - 1) / width;
    std::vector<cudaGraphNode_t> last_update(count, nullptr);

    auto add = [&](int row, int col, void *kernel, cudaGraphNode_t solution) {
        const int r = row * width;
        const int c = col * width;
        Tile tile{A + std::size_t(r) * n + c, X + c, B + r, n, k,
                  std::min(width, n - r), std::min(width, n - c)};
        void *args[] = {&tile};
        cudaKernelNodeParams params{};
        params.func = kernel;
        params.gridDim = dim3(1 + (k - 1) / kernels.columns_per_block);
        params.blockDim = dim3(width * width);
        params.kernelParams = args;

        // An update reads X[col] and overwrites B[row]. A solve only needs
        // the last writer to its row, since all earlier writers precede it.
        cudaGraphNode_t deps[2];
        int num_deps = 0;
        if (solution)         deps[num_deps++] = solution;
        if (last_update[row]) deps[num_deps++] = last_update[row];

        cudaGraphNode_t node;
        CUDA_CHECK(cudaGraphAddKernelNode(&node, graph, num_deps ? deps : nullptr,
                                          num_deps, &params));
        return node;
    };

    for (int col = 0; col < count; ++col) {
        auto solution = add(col, col, kernels.solve, nullptr);
        for (int row = col + 1; row < count; ++row) {
            last_update[row] = add(row, col, kernels.update, solution);
        }
    }

    cudaGraphExec_t exec;
    CUDA_CHECK(cudaGraphInstantiate(&exec, graph, 0));
    CUDA_CHECK(cudaGraphDestroy(graph));
    return exec;
}
