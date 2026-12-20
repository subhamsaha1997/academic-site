NVCC ?= nvcc
NVCCFLAGS ?= -O3 -std=c++17
PROGRAMS = gtrsm gtrsm-warp

.PHONY: all check clean
all: $(PROGRAMS)

$(PROGRAMS): %: %.cu benchmark.cuh graph.cuh
	$(NVCC) $(NVCCFLAGS) $< -o $@ -lcublas

check: all
	./gtrsm --check
	./gtrsm-warp --check

clean:
	rm -f $(PROGRAMS)
