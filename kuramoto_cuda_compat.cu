/**
 * CUDA-accelerated Kuramoto Oscillator Simulator
 * 
 * This is a GPU-accelerated version of kuramoto.c with the same interface:
 * - Reads graph from rudy.txt (RUDY format)
 * - Reads fixed oscillators from fixed_oscillators.txt
 * - Outputs: phase_evolution.dat, hamiltonian.dat, ks_modulation.dat
 * - No command-line arguments (same as kuramoto.c)
 *
 * The simulation uses Forward Euler integration with SHIL (second-harmonic injection locking)
 * for solving Ising/Max-Cut problems using Kuramoto oscillator dynamics.
 */

#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <cuda_runtime.h>
#include <curand_kernel.h>

#define PI 3.14159265358979323846f
#define BLOCK_SIZE 256

// Error checking macro
#define CUDA_CHECK(call) \
    do { \
        cudaError_t err = call; \
        if (err != cudaSuccess) { \
            fprintf(stderr, "CUDA error at %s:%d: %s\n", __FILE__, __LINE__, \
                    cudaGetErrorString(err)); \
            exit(EXIT_FAILURE); \
        } \
    } while(0)

// ============================================================================
// Host Functions - File I/O (same as kuramoto.c)
// ============================================================================

// Read graph from file (RUDY format)
void read_graph(const char* filename, int* n_ptr, float** J_ptr) {
    FILE* file = fopen(filename, "r");
    if (file == NULL) {
        printf("Error opening file: %s\n", filename);
        exit(1);
    }
    
    int n, num_edges;
    if (fscanf(file, "%d %d", &n, &num_edges) != 2) {
        printf("Error reading node and edge count from file\n");
        fclose(file);
        exit(1);
    }
    
    // Allocate J matrix (flattened for GPU)
    float* J = (float*)calloc(n * n, sizeof(float));
    
    int u, v, weight;
    for (int i = 0; i < num_edges; i++) {
        if (fscanf(file, "%d %d %d", &u, &v, &weight) != 3) {
            printf("Error reading edge %d from file\n", i);
            fclose(file);
            exit(1);
        }
        
        // Convert to 0-indexed
        u--;
        v--;
        
        // Set both directions for symmetry
        J[u * n + v] = (float)weight;
        J[v * n + u] = (float)weight;
    }
    
    fclose(file);
    
    *n_ptr = n;
    *J_ptr = J;
}

// Read fixed oscillators from file
void read_fixed_oscillators(const char* filename, int** fixed_oscillators_ptr, 
                           float** fixed_phases_ptr, int* num_fixed_ptr,
                           float* possible_stable_sols, int N) {
    FILE* file = fopen(filename, "r");
    if (file == NULL) {
        printf("Error opening fixed oscillators file: %s\n", filename);
        *num_fixed_ptr = 0;
        return;
    }
    
    int num_fixed;
    if (fscanf(file, "%d", &num_fixed) != 1) {
        printf("Error reading number of fixed oscillators\n");
        fclose(file);
        *num_fixed_ptr = 0;
        return;
    }
    
    int* fixed_oscillators = (int*)malloc(num_fixed * sizeof(int));
    float* fixed_phases = (float*)malloc(num_fixed * sizeof(float));
    
    for (int i = 0; i < num_fixed; i++) {
        int osc_idx, phase_idx;
        if (fscanf(file, "%d %d", &osc_idx, &phase_idx) != 2) {
            printf("Error reading fixed oscillator %d\n", i);
            fclose(file);
            free(fixed_oscillators);
            free(fixed_phases);
            *num_fixed_ptr = 0;
            return;
        }
        
        // Convert to 0-indexed
        fixed_oscillators[i] = osc_idx - 1;
        
        if (phase_idx < 0 || phase_idx >= N) {
            printf("Invalid phase index %d for oscillator %d\n", phase_idx, osc_idx);
            phase_idx = 0;
        }
        
        fixed_phases[i] = possible_stable_sols[phase_idx];
    }
    
    fclose(file);
    
    *fixed_oscillators_ptr = fixed_oscillators;
    *fixed_phases_ptr = fixed_phases;
    *num_fixed_ptr = num_fixed;
    
    printf("Read %d fixed oscillators from file %s\n", num_fixed, filename);
}

// ============================================================================
// CUDA Kernels
// ============================================================================

// Initialize curand states
__global__ void init_curand_kernel(curandState* states, unsigned long seed, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        curand_init(seed + idx * 1099511628211ULL, idx, 0, &states[idx]);
    }
}

// Initialize phases randomly
__global__ void init_phases_kernel(float* phases, curandState* states, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        phases[idx] = curand_uniform(&states[idx]);
    }
}

// Apply fixed oscillator constraints
__global__ void apply_fixed_kernel(float* phases, int* fixed_oscillators, 
                                   float* fixed_phases, int num_fixed) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < num_fixed) {
        phases[fixed_oscillators[idx]] = fixed_phases[idx];
    }
}

// Compute triangle wave Ks modulation
__device__ __forceinline__ float triangle_ks_device(float t, float Ks_max) {
    // Period is 1.0, triangle wave
    int period = (int)t;
    float t_in_period = t - period;
    
    if (t_in_period <= 0.5f) {
        return 2.0f * Ks_max * t_in_period;
    } else {
        return 2.0f * Ks_max * (1.0f - t_in_period);
    }
}

// Main Forward Euler step kernel
__global__ void euler_step_kernel(
    float* phases,
    float* new_phases,
    const float* __restrict__ J,
    curandState* states,
    const int* __restrict__ is_fixed,
    int n,
    float t,
    float h,
    float K,
    float Ks_max,
    float Kn,
    int N_stable
) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= n) return;
    
    // Skip fixed oscillators
    if (is_fixed[i]) {
        new_phases[i] = phases[i];
        return;
    }
    
    float my_phase = phases[i];
    float sqrt_h = sqrtf(h);
    
    // Compute coupling sum
    float coupling_sum = 0.0f;
    for (int j = 0; j < n; j++) {
        if (i != j) {
            float Jij = J[i * n + j];
            if (Jij != 0.0f) {
                float phase_diff = my_phase - phases[j];
                coupling_sum += Jij * sinf(2.0f * PI * phase_diff);
            }
        }
    }
    
    // SHIL term (second-harmonic injection locking)
    float Ks = triangle_ks_device(t, Ks_max);
    float sin_term = sinf(2.0f * PI * N_stable * my_phase);
    
    // Derivative
    float derivative = K * coupling_sum + Ks * sin_term;
    
    // Noise term
    float noise = Kn * curand_normal(&states[i]) * sqrt_h;
    
    // Update phase
    new_phases[i] = my_phase + h * derivative + noise;
}

// Thresholding kernel - snap phases to nearest stable solution
__global__ void threshold_kernel(
    const float* phases,
    float* thresholded,
    const float* possible_stable_sols,
    int n,
    int N
) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= n) return;
    
    float phi = phases[i];
    
    // Wrap phase to [0,1)
    phi = phi - floorf(phi);
    
    // Find nearest stable solution
    float min_dist = fabsf(possible_stable_sols[0] - phi);
    int min_idx = 0;
    
    for (int j = 1; j < N; j++) {
        float dist = fabsf(possible_stable_sols[j] - phi);
        if (dist < min_dist) {
            min_dist = dist;
            min_idx = j;
        }
    }
    
    thresholded[i] = possible_stable_sols[min_idx];
}

// Compute Hamiltonian (reduction kernel)
__global__ void compute_hamiltonian_kernel(
    const float* phases,
    const float* __restrict__ J,
    float* partial_sums,
    int n
) {
    extern __shared__ float sdata[];
    
    int tid = threadIdx.x;
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    
    float sum = 0.0f;
    
    // Each thread computes partial sum for pairs where global_idx is the smaller index
    if (i < n) {
        for (int j = i + 1; j < n; j++) {
            float Jij = J[i * n + j];
            if (Jij != 0.0f) {
                float phase_diff = phases[i] - phases[j];
                sum += Jij * cosf(2.0f * PI * phase_diff);
            }
        }
    }
    
    sdata[tid] = sum;
    __syncthreads();
    
    // Reduction in shared memory
    for (unsigned int s = blockDim.x / 2; s > 0; s >>= 1) {
        if (tid < s) {
            sdata[tid] += sdata[tid + s];
        }
        __syncthreads();
    }
    
    if (tid == 0) {
        partial_sums[blockIdx.x] = sdata[0];
    }
}

// ============================================================================
// Host Helper Functions
// ============================================================================

float compute_hamiltonian_host(float* d_phases, float* d_J, float* d_thresholded,
                               float* d_partial_sums, float* d_possible_sols,
                               int n, int N) {
    int num_blocks = (n + BLOCK_SIZE - 1) / BLOCK_SIZE;
    
    // First threshold the phases
    threshold_kernel<<<num_blocks, BLOCK_SIZE>>>(d_phases, d_thresholded, d_possible_sols, n, N);
    
    // Compute Hamiltonian using thresholded phases
    compute_hamiltonian_kernel<<<num_blocks, BLOCK_SIZE, BLOCK_SIZE * sizeof(float)>>>(
        d_thresholded, d_J, d_partial_sums, n);
    
    // Copy partial sums back and reduce on host
    float* h_partial = (float*)malloc(num_blocks * sizeof(float));
    CUDA_CHECK(cudaMemcpy(h_partial, d_partial_sums, num_blocks * sizeof(float), cudaMemcpyDeviceToHost));
    
    float total = 0.0f;
    for (int i = 0; i < num_blocks; i++) {
        total += h_partial[i];
    }
    
    free(h_partial);
    return total;
}

void triangle_ks_host(float* t, float* Ks, float Ks_max, int steps) {
    int j = 0;
    int t_end = (int)roundf(t[steps - 1]);
    
    for (int i = 1; i <= t_end; i++) {
        // Rising edge
        while (j < steps && t[j] <= 0.5f * (2 * i - 1)) {
            Ks[j] = 2.0f * Ks_max * t[j] - 2.0f * Ks_max * (i - 1);
            j++;
        }
        // Falling edge
        while (j < steps && t[j] > 0.5f * (2 * i - 1) && t[j] < i) {
            Ks[j] = -2.0f * Ks_max * t[j] + 2.0f * Ks_max * i;
            j++;
        }
    }
}

// Group nodes by their final phases
void group_nodes_by_phase(float* final_phases, float* possible_stable_sols, int n, int N,
                         int** group1_ptr, int* group1_size_ptr, 
                         int** group2_ptr, int* group2_size_ptr) {
    
    int group1_count = 0;
    int group2_count = 0;
    
    int* temp_group1 = (int*)malloc(n * sizeof(int));
    int* temp_group2 = (int*)malloc(n * sizeof(int));
    
    for (int i = 0; i < n; i++) {
        float phi = final_phases[i];
        
        // Wrap phase to [0,1)
        phi = phi - floorf(phi);
        
        // Find closest stable solution
        float min_dist = fabsf(possible_stable_sols[0] - phi);
        int closest_sol_idx = 0;
        
        for (int j = 1; j < N; j++) {
            float dist = fabsf(possible_stable_sols[j] - phi);
            if (dist < min_dist) {
                min_dist = dist;
                closest_sol_idx = j;
            }
        }
        
        // Assign to group (1-indexed node IDs)
        if (closest_sol_idx == 0) {
            temp_group1[group1_count++] = i + 1;
        } else {
            temp_group2[group2_count++] = i + 1;
        }
    }
    
    *group1_ptr = (int*)malloc(group1_count * sizeof(int));
    *group2_ptr = (int*)malloc(group2_count * sizeof(int));
    
    memcpy(*group1_ptr, temp_group1, group1_count * sizeof(int));
    memcpy(*group2_ptr, temp_group2, group2_count * sizeof(int));
    
    *group1_size_ptr = group1_count;
    *group2_size_ptr = group2_count;
    
    free(temp_group1);
    free(temp_group2);
}

// Calculate the Hamiltonian of the solution
float calc_solution_hamiltonian(float* J, int n, int* group1, int group1_size, 
                                int* group2, int group2_size) {
    float* spins = (float*)calloc(n, sizeof(float));
    
    for (int i = 0; i < group1_size; i++) {
        spins[group1[i] - 1] = 1.0f;
    }
    
    for (int i = 0; i < group2_size; i++) {
        spins[group2[i] - 1] = -1.0f;
    }
    
    float H = 0.0f;
    for (int i = 0; i < n; i++) {
        for (int j = i + 1; j < n; j++) {
            H += J[i * n + j] * spins[i] * spins[j];
        }
    }
    
    free(spins);
    return H;
}

// Calculate the cut size of the solution
float calc_cut_size(float* J, int n, int* group1, int group1_size, int* group2, int group2_size) {
    float cut_size = 0.0f;
    
    for (int i = 0; i < group1_size; i++) {
        for (int j = 0; j < group2_size; j++) {
            cut_size -= J[(group1[i] - 1) * n + (group2[j] - 1)];
        }
    }
    
    return cut_size;
}

// Calculate detailed information about the max-cut
void calc_max_cut_info(float* J, int n, int* group1, int group1_size, 
                      int* group2, int group2_size, float* max_cut_ptr, 
                      float* total_weight_ptr, int* cut_edge_count_ptr, 
                      int* total_edge_count_ptr) {
    
    float total_weight = 0.0f;
    float cut_weight = 0.0f;
    int cut_edge_count = 0;
    int total_edge_count = 0;
    
    for (int i = 0; i < n; i++) {
        for (int j = i + 1; j < n; j++) {
            if (J[i * n + j] != 0.0f) {
                total_weight += fabsf(J[i * n + j]);
                total_edge_count++;
            }
        }
    }
    
    for (int i = 0; i < group1_size; i++) {
        for (int j = 0; j < group2_size; j++) {
            int u = group1[i] - 1;
            int v = group2[j] - 1;
            
            if (J[u * n + v] != 0.0f) {
                cut_weight -= J[u * n + v];
                cut_edge_count++;
            }
        }
    }
    
    *max_cut_ptr = cut_weight;
    *total_weight_ptr = total_weight;
    *cut_edge_count_ptr = cut_edge_count;
    *total_edge_count_ptr = total_edge_count;
}

// ============================================================================
// Main Function
// ============================================================================

int main() {
    // Check CUDA availability
    int device_count;
    cudaGetDeviceCount(&device_count);
    if (device_count == 0) {
        fprintf(stderr, "No CUDA devices found! Please run the CPU version (kuramoto.c) instead.\n");
        return 1;
    }
    
    cudaDeviceProp prop;
    cudaGetDeviceProperties(&prop, 0);
    printf("Using GPU: %s (SM %d.%d, %d SMs)\n", 
           prop.name, prop.major, prop.minor, prop.multiProcessorCount);
    
    // Seed random number generator (host side for any host operations)
    srand((unsigned int)time(NULL));
    
    // Read the graph from file
    int n;
    float* h_J;
    read_graph("rudy.txt", &n, &h_J);
    
    // Simulation time parameters (same as kuramoto.c)
    int N = 2;  // Number of discrete stable phase solutions
    float t_start = 0.0f;
    float t_stop = 10.0f;
    float h = 1e-4f;
    int steps = (int)((t_stop - t_start) / h) + 2;
    
    // Allocate time array on host
    float* h_t = (float*)malloc(steps * sizeof(float));
    h_t[0] = t_start;
    for (int i = 1; i < steps; i++) {
        h_t[i] = h_t[i - 1] + h;
    }
    
    // Dynamics parameters (same as kuramoto.c)
    float K = 8.0f;       // Coupling strength
    float Ks_max = 15.0f; // Maximum amplitude for Ks modulation
    float Kn = 0.0f;      // Noise amplitude
    
    // Allocate Ks array on host
    float* h_Ks = (float*)calloc(steps, sizeof(float));
    triangle_ks_host(h_t, h_Ks, Ks_max, steps);
    
    // Define possible stable solutions
    float* h_possible_stable_sols = (float*)malloc(N * sizeof(float));
    for (int i = 0; i < N; i++) {
        h_possible_stable_sols[i] = (2.0f * i + 1.0f) / (2.0f * N);
    }
    
    printf("Possible stable solutions: ");
    for (int i = 0; i < N; i++) {
        printf("%.3f ", h_possible_stable_sols[i]);
    }
    printf("\n");
    
    // Read fixed oscillators
    int num_fixed = 0;
    int* h_fixed_oscillators = NULL;
    float* h_fixed_phases = NULL;
    
    if (access("fixed_oscillators.txt", F_OK) != -1) {
        read_fixed_oscillators("fixed_oscillators.txt", &h_fixed_oscillators, 
                              &h_fixed_phases, &num_fixed, h_possible_stable_sols, N);
    } else {
        printf("No fixed_oscillators.txt file found. Using default fixed oscillators.\n");
        
        num_fixed = 2;
        h_fixed_oscillators = (int*)malloc(num_fixed * sizeof(int));
        h_fixed_phases = (float*)malloc(num_fixed * sizeof(float));
        
        h_fixed_oscillators[0] = 0;
        h_fixed_phases[0] = h_possible_stable_sols[0];
        
        h_fixed_oscillators[1] = 3;
        h_fixed_phases[1] = h_possible_stable_sols[1];
    }
    
    // Print fixed oscillator information
    printf("Fixed oscillators:\n");
    for (int i = 0; i < num_fixed; i++) {
        printf("Oscillator %d fixed to phase %.3f\n", 
               h_fixed_oscillators[i] + 1, h_fixed_phases[i]);
    }
    
    // Create is_fixed array for fast lookup
    int* h_is_fixed = (int*)calloc(n, sizeof(int));
    for (int i = 0; i < num_fixed; i++) {
        h_is_fixed[h_fixed_oscillators[i]] = 1;
    }
    
    // Allocate host arrays for phase evolution and Hamiltonian
    float** h_delphi = (float**)malloc(n * sizeof(float*));
    for (int i = 0; i < n; i++) {
        h_delphi[i] = (float*)malloc(steps * sizeof(float));
    }
    float* h_ham = (float*)calloc(steps, sizeof(float));
    
    // ========================================================================
    // CUDA Memory Allocation
    // ========================================================================
    
    float *d_J, *d_phases, *d_new_phases, *d_thresholded, *d_partial_sums, *d_possible_sols;
    int *d_fixed_oscillators, *d_is_fixed;
    float *d_fixed_phases;
    curandState *d_states;
    
    int num_blocks = (n + BLOCK_SIZE - 1) / BLOCK_SIZE;
    
    CUDA_CHECK(cudaMalloc(&d_J, n * n * sizeof(float)));
    CUDA_CHECK(cudaMalloc(&d_phases, n * sizeof(float)));
    CUDA_CHECK(cudaMalloc(&d_new_phases, n * sizeof(float)));
    CUDA_CHECK(cudaMalloc(&d_thresholded, n * sizeof(float)));
    CUDA_CHECK(cudaMalloc(&d_partial_sums, num_blocks * sizeof(float)));
    CUDA_CHECK(cudaMalloc(&d_possible_sols, N * sizeof(float)));
    CUDA_CHECK(cudaMalloc(&d_states, n * sizeof(curandState)));
    CUDA_CHECK(cudaMalloc(&d_is_fixed, n * sizeof(int)));
    
    if (num_fixed > 0) {
        CUDA_CHECK(cudaMalloc(&d_fixed_oscillators, num_fixed * sizeof(int)));
        CUDA_CHECK(cudaMalloc(&d_fixed_phases, num_fixed * sizeof(float)));
        CUDA_CHECK(cudaMemcpy(d_fixed_oscillators, h_fixed_oscillators, 
                             num_fixed * sizeof(int), cudaMemcpyHostToDevice));
        CUDA_CHECK(cudaMemcpy(d_fixed_phases, h_fixed_phases, 
                             num_fixed * sizeof(float), cudaMemcpyHostToDevice));
    }
    
    CUDA_CHECK(cudaMemcpy(d_J, h_J, n * n * sizeof(float), cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_possible_sols, h_possible_stable_sols, N * sizeof(float), cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_is_fixed, h_is_fixed, n * sizeof(int), cudaMemcpyHostToDevice));
    
    // Initialize random states
    init_curand_kernel<<<num_blocks, BLOCK_SIZE>>>(d_states, time(NULL), n);
    CUDA_CHECK(cudaDeviceSynchronize());
    
    // Initialize phases randomly
    init_phases_kernel<<<num_blocks, BLOCK_SIZE>>>(d_phases, d_states, n);
    CUDA_CHECK(cudaDeviceSynchronize());
    
    // Apply fixed oscillator constraints
    if (num_fixed > 0) {
        int fixed_blocks = (num_fixed + BLOCK_SIZE - 1) / BLOCK_SIZE;
        apply_fixed_kernel<<<fixed_blocks, BLOCK_SIZE>>>(d_phases, d_fixed_oscillators, 
                                                          d_fixed_phases, num_fixed);
        CUDA_CHECK(cudaDeviceSynchronize());
    }
    
    // Copy initial phases to host
    float* h_phases = (float*)malloc(n * sizeof(float));
    CUDA_CHECK(cudaMemcpy(h_phases, d_phases, n * sizeof(float), cudaMemcpyDeviceToHost));
    for (int i = 0; i < n; i++) {
        h_delphi[i][0] = h_phases[i];
    }
    
    // ========================================================================
    // Run Simulation
    // ========================================================================
    
    printf("Running simulation with %d nodes and %d time steps...\n", n, steps);
    
    cudaEvent_t start_event, stop_event;
    cudaEventCreate(&start_event);
    cudaEventCreate(&stop_event);
    cudaEventRecord(start_event);
    
    for (int step = 1; step < steps; step++) {
        float t = h_t[step - 1];
        
        // Euler step
        euler_step_kernel<<<num_blocks, BLOCK_SIZE>>>(
            d_phases, d_new_phases, d_J, d_states, d_is_fixed,
            n, t, h, K, Ks_max, Kn, N
        );
        
        // Swap pointers
        float* temp = d_phases;
        d_phases = d_new_phases;
        d_new_phases = temp;
        
        // Compute Hamiltonian every 1000 steps (for output file)
        if (step % 1000 == 0 || step == steps - 1) {
            h_ham[step] = compute_hamiltonian_host(d_phases, d_J, d_thresholded, 
                                                    d_partial_sums, d_possible_sols, n, N);
        }
        
        // Copy phases back periodically for output file (every 100 steps to reduce memory transfer)
        if (step % 100 == 0 || step == steps - 1) {
            CUDA_CHECK(cudaMemcpy(h_phases, d_phases, n * sizeof(float), cudaMemcpyDeviceToHost));
            for (int i = 0; i < n; i++) {
                h_delphi[i][step] = h_phases[i];
            }
        }
    }
    
    cudaEventRecord(stop_event);
    cudaEventSynchronize(stop_event);
    float elapsed_ms;
    cudaEventElapsedTime(&elapsed_ms, start_event, stop_event);
    
    printf("Simulation completed in %.3f seconds\n", elapsed_ms / 1000.0f);
    
    // Compute final Hamiltonian
    h_ham[steps - 1] = compute_hamiltonian_host(d_phases, d_J, d_thresholded,
                                                 d_partial_sums, d_possible_sols, n, N);
    
    // Find minimum Hamiltonian
    float min_ham = h_ham[0];
    for (int i = 1; i < steps; i++) {
        if (h_ham[i] < min_ham && h_ham[i] != 0.0f) {
            min_ham = h_ham[i];
        }
    }
    printf("Minimum Hamiltonian: %.2f\n", min_ham);
    
    // Copy final phases
    CUDA_CHECK(cudaMemcpy(h_phases, d_phases, n * sizeof(float), cudaMemcpyDeviceToHost));
    
    // Group nodes based on final phases
    int* group1;
    int* group2;
    int group1_size, group2_size;
    
    group_nodes_by_phase(h_phases, h_possible_stable_sols, n, N, 
                         &group1, &group1_size, &group2, &group2_size);
    
    // Print grouped nodes
    printf("\nGrouped Nodes Based on Final Phases:\n");
    printf("Cluster center %.3f cycles (%.1f°): Nodes ", 
           h_possible_stable_sols[0], h_possible_stable_sols[0] * 360.0f);
    for (int i = 0; i < group1_size; i++) {
        printf("%d ", group1[i]);
    }
    printf("\n");
    
    printf("Cluster center %.3f cycles (%.1f°): Nodes ", 
           h_possible_stable_sols[1], h_possible_stable_sols[1] * 360.0f);
    for (int i = 0; i < group2_size; i++) {
        printf("%d ", group2[i]);
    }
    printf("\n");
    
    // Calculate solution Hamiltonian
    float solutionHamiltonian = calc_solution_hamiltonian(h_J, n, group1, group1_size, group2, group2_size);
    printf("\nHamiltonian of the generated solution: %.2f\n", solutionHamiltonian);
    
    // Calculate cut size
    float cut_size = calc_cut_size(h_J, n, group1, group1_size, group2, group2_size);
    printf("Cut size of the generated solution: %.2f\n", cut_size);
    
    // Calculate max-cut information
    float max_cut, total_weight;
    int cut_edge_count, total_edge_count;
    
    calc_max_cut_info(h_J, n, group1, group1_size, group2, group2_size,
                     &max_cut, &total_weight, &cut_edge_count, &total_edge_count);
    
    printf("\n--- Max-Cut Analysis ---\n");
    printf("Max-Cut size: %.2f\n", -max_cut);
    printf("Total edge weight in graph: %.2f\n", total_weight);
    
    if (total_weight > 0) {
        printf("Cut ratio (cut weight / total weight): %.2f%%\n", (max_cut / total_weight * 100.0f));
    }
    
    printf("Edges in cut: %d out of %d total edges\n", cut_edge_count, total_edge_count);
    
    printf("\nPartition details:\n");
    printf("Set 1 contains %d nodes: ", group1_size);
    for (int i = 0; i < group1_size; i++) {
        printf("%d ", group1[i]);
    }
    printf("\n");
    
    printf("Set 2 contains %d nodes: ", group2_size);
    for (int i = 0; i < group2_size; i++) {
        printf("%d ", group2[i]);
    }
    printf("\n");
    
    // ========================================================================
    // Write Output Files (same format as kuramoto.c)
    // ========================================================================
    
    // Write phase evolution (sampled every 100 steps)
    FILE* phase_file = fopen("phase_evolution.dat", "w");
    fprintf(phase_file, "# Time");
    for (int i = 0; i < n; i++) {
        fprintf(phase_file, "\tOsc%d", i + 1);
    }
    fprintf(phase_file, "\n");
    
    for (int step = 0; step < steps; step += 100) {
        fprintf(phase_file, "%.6f", h_t[step]);
        for (int i = 0; i < n; i++) {
            fprintf(phase_file, "\t%.6f", h_delphi[i][step]);
        }
        fprintf(phase_file, "\n");
    }
    // Always write final step
    fprintf(phase_file, "%.6f", h_t[steps - 1]);
    for (int i = 0; i < n; i++) {
        fprintf(phase_file, "\t%.6f", h_delphi[i][steps - 1]);
    }
    fprintf(phase_file, "\n");
    fclose(phase_file);
    
    // Write Hamiltonian
    FILE* ham_file = fopen("hamiltonian.dat", "w");
    fprintf(ham_file, "# Time\tHamiltonian\n");
    for (int step = 0; step < steps; step += 100) {
        fprintf(ham_file, "%.6f\t%.6f\n", h_t[step], h_ham[step]);
    }
    fprintf(ham_file, "%.6f\t%.6f\n", h_t[steps - 1], h_ham[steps - 1]);
    fclose(ham_file);
    
    // Write Ks modulation
    FILE* ks_file = fopen("ks_modulation.dat", "w");
    fprintf(ks_file, "# Time\tKs\n");
    for (int step = 0; step < steps; step += 100) {
        fprintf(ks_file, "%.6f\t%.6f\n", h_t[step], h_Ks[step]);
    }
    fprintf(ks_file, "%.6f\t%.6f\n", h_t[steps - 1], h_Ks[steps - 1]);
    fclose(ks_file);
    
    printf("\nOutput data files created for external plotting:\n");
    printf("- phase_evolution.dat\n");
    printf("- hamiltonian.dat\n");
    printf("- ks_modulation.dat\n");
    
    // ========================================================================
    // Cleanup
    // ========================================================================
    
    // Free device memory
    cudaFree(d_J);
    cudaFree(d_phases);
    cudaFree(d_new_phases);
    cudaFree(d_thresholded);
    cudaFree(d_partial_sums);
    cudaFree(d_possible_sols);
    cudaFree(d_states);
    cudaFree(d_is_fixed);
    if (num_fixed > 0) {
        cudaFree(d_fixed_oscillators);
        cudaFree(d_fixed_phases);
    }
    
    cudaEventDestroy(start_event);
    cudaEventDestroy(stop_event);
    
    // Free host memory
    free(h_J);
    free(h_t);
    free(h_Ks);
    free(h_ham);
    free(h_possible_stable_sols);
    free(h_phases);
    free(h_is_fixed);
    if (h_fixed_oscillators) free(h_fixed_oscillators);
    if (h_fixed_phases) free(h_fixed_phases);
    free(group1);
    free(group2);
    
    for (int i = 0; i < n; i++) {
        free(h_delphi[i]);
    }
    free(h_delphi);
    
    return 0;
}

