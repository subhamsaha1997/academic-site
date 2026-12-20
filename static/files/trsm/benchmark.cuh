#pragma once

#include "graph.cuh"
#include <cublas_v2.h>

#include <cmath>
#include <cstring>
#include <random>

inline void check_blas(cublasStatus_t status, const char *call) {
    if (status != CUBLAS_STATUS_SUCCESS) {
        std::fprintf(stderr, "%s failed (cuBLAS status %d)\n", call, int(status));
        std::exit(EXIT_FAILURE);
    }
}

using Matrix = std::vector<float>;

struct Problem {
    int n, k;
    Matrix A, X, B;

    Problem(int rows, int columns)
        : n(rows), k(columns), A(std::size_t(n) * n), X(std::size_t(n) * k), B(X.size()) {
        std::mt19937 rng(42);
        std::uniform_real_distribution<float> sample(-1.0f, 1.0f);
        for (int i = 0; i < n; ++i) {
            for (int j = 0; j < i; ++j) A[i * n + j] = sample(rng);
            A[i * n + i] = n + 1.0f + sample(rng);
        }
        for (auto &v : X) v = sample(rng);
        for (int col = 0; col < k; ++col)
            for (int i = 0; i < n; ++i)
                B[col * n + i] = static_cast<float>(product(X, i, col));
    }

    double product(const Matrix &x, int row, int col) const {
        double sum = 0;
        for (int j = 0; j <= row; ++j)
            sum += double(A[row * n + j]) * x[col * n + j];
        return sum;
    }

    bool verify(const char *name, const Matrix &x) const {
        double error = 0, residual = 0, scale = 0;
        for (int col = 0; col < k; ++col) {
            for (int i = 0; i < n; ++i) {
                const int p = col * n + i;
                if (!std::isfinite(x[p])) {
                    std::fprintf(stderr, "%s: nonfinite X[%d,%d]\n", name, i, col);
                    return false;
                }
                error = std::max(error, std::abs(double(x[p]) - X[p]));
                residual = std::max(residual, std::abs(product(x, i, col) - B[p]));
                scale = std::max(scale, std::abs(double(B[p])));
            }
        }
        const double relative = scale ? residual / scale : residual;
        std::printf("%s: max error %.3e, relative residual %.3e\n", name, error, relative);
        // Regression limits for these diagonally dominant FP32 examples.
        return error <= 1e-4 && relative <= 1e-4;
    }
};

template <class Solve>
float measure(Solve solve, float *B, const float *original, std::size_t bytes,
              int repeats) {
    cudaEvent_t start, stop;
    CUDA_CHECK(cudaEventCreate(&start));
    CUDA_CHECK(cudaEventCreate(&stop));
    std::vector<float> times(repeats);
    for (int i = -1; i < repeats; ++i) {
        // Both solvers modify B. Restore all columns outside the timed interval.
        CUDA_CHECK(cudaMemcpy(B, original, bytes, cudaMemcpyDeviceToDevice));
        CUDA_CHECK(cudaEventRecord(start));
        solve();
        CUDA_CHECK(cudaEventRecord(stop));
        CUDA_CHECK(cudaEventSynchronize(stop));
        if (i >= 0) CUDA_CHECK(cudaEventElapsedTime(&times[i], start, stop));
    }
    CUDA_CHECK(cudaEventDestroy(stop));
    CUDA_CHECK(cudaEventDestroy(start));
    std::sort(times.begin(), times.end());
    return times[repeats / 2];
}

inline bool run_case(int n, int k, Kernels kernels, int repeats) {
    std::printf("N=%d K=%d\n", n, k);
    Problem problem(n, k);
    Matrix result(problem.B.size());
    const auto a_bytes = problem.A.size() * sizeof(float);
    const auto bytes = result.size() * sizeof(float);
    float *A, *B, *X, *original;
    CUDA_CHECK(cudaMalloc(&A, a_bytes));
    CUDA_CHECK(cudaMalloc(&B, bytes));
    CUDA_CHECK(cudaMalloc(&X, bytes));
    CUDA_CHECK(cudaMalloc(&original, bytes));
    CUDA_CHECK(cudaMemcpy(A, problem.A.data(), a_bytes, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(original, problem.B.data(), bytes, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemset(X, 0xff, bytes));  // Unwritten entries stay NaN.

    auto graph = build_graph(n, k, A, X, B, kernels);
    cublasHandle_t handle;
    check_blas(cublasCreate(&handle), "cublasCreate");
    auto replay = [&] { CUDA_CHECK(cudaGraphLaunch(graph, 0)); };
    auto reference = [&] {
        // cuBLAS sees row-major A as upper triangular A^T. Transpose it back.
        const float alpha = 1.0f;
        check_blas(cublasStrsm(handle, CUBLAS_SIDE_LEFT, CUBLAS_FILL_MODE_UPPER,
                               CUBLAS_OP_T, CUBLAS_DIAG_NON_UNIT, n, k,
                               &alpha, A, n, B, n), "cublasStrsm");
    };

    const float graph_ms = measure(replay, B, original, bytes, repeats);
    CUDA_CHECK(cudaMemcpy(result.data(), X, bytes, cudaMemcpyDeviceToHost));
    const bool graph_ok = problem.verify("Graph", result);

    const float blas_ms = measure(reference, B, original, bytes, repeats);
    CUDA_CHECK(cudaMemcpy(result.data(), B, bytes, cudaMemcpyDeviceToHost));
    const bool blas_ok = problem.verify("cuBLAS", result);

    check_blas(cublasDestroy(handle), "cublasDestroy");
    CUDA_CHECK(cudaGraphExecDestroy(graph));
    CUDA_CHECK(cudaFree(original));
    CUDA_CHECK(cudaFree(X));
    CUDA_CHECK(cudaFree(B));
    CUDA_CHECK(cudaFree(A));
    if (!graph_ok || !blas_ok) {
        std::fprintf(stderr, "Verification failed for N=%d K=%d\n", n, k);
        return false;
    }
    if (repeats > 1)
        std::printf("Median of %d runs: graph %.4f ms, cuBLAS %.4f ms\n",
                    repeats, graph_ms, blas_ms);
    return true;
}

inline int benchmark(int argc, char **argv, Kernels kernels) {
    if (argc == 1)
        return run_case(1024, 1024, kernels, 11) ? EXIT_SUCCESS : EXIT_FAILURE;
    if (argc != 2 || std::strcmp(argv[1], "--check") != 0) {
        std::fprintf(stderr, "Usage: %s [--check]\n", argv[0]);
        return EXIT_FAILURE;
    }

    // Three or more block rows are needed to exercise two writers to one row.
    for (int n : {1, 31, 32, 33, 64, 65, 96, 127})
        for (int k : {1, 31, 32, 33, 65})
            if (!run_case(n, k, kernels, 1)) return EXIT_FAILURE;
    std::puts("All 40 cases passed.");
    return EXIT_SUCCESS;
}
