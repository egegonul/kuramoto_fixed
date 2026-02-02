#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
#include <time.h>
#include <stdbool.h>
#include <cuda_runtime.h>
#include <curand_kernel.h>

#define PI 3.14159265358979323846f
#define MAX_LITERALS_PER_CLAUSE 3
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
// Data Structures
// ============================================================================

typedef struct {
    int literals[MAX_LITERALS_PER_CLAUSE];
    int num_literals;
} Clause;

typedef struct {
    int num_vars;
    int num_clauses;
    Clause* clauses;
} CNFFormula;

// CSR (Compressed Sparse Row) format for the coupling matrix
typedef struct {
    float* values;      // Non-zero values
    int* col_indices;   // Column indices of non-zero values
    int* row_ptrs;      // Row pointers (size = num_rows + 1)
    int num_rows;
    int nnz;            // Number of non-zero elements
} CSRMatrix;

// Simulation parameters structure
typedef struct {
    float K;            // Coupling strength
    float Ks_max;       // SHIL maximum strength
    float Kn;           // Noise strength
    float end_time;     // Simulation end time
    float h;            // Time step (resolution)
    float beta;         // Beta parameter for tanh(beta * sin(...))
    float beta_start;   // Starting beta for annealing
    float beta_end;     // Ending beta for annealing
    bool beta_annealing;// Whether to anneal beta over time
    int N_stable;       // SHIL stability parameter
    float ref_phase;    // Reference phase
} SimParams;

// ============================================================================
// CNF Parser (Host)
// ============================================================================

CNFFormula* parse_cnf(const char* filename) {
    FILE* file = fopen(filename, "r");
    if (!file) {
        fprintf(stderr, "Error: Cannot open file %s\n", filename);
        return NULL;
    }
    
    CNFFormula* formula = (CNFFormula*)malloc(sizeof(CNFFormula));
    formula->num_vars = 0;
    formula->num_clauses = 0;
    formula->clauses = NULL;
    
    char line[1024];
    int clause_idx = 0;
    
    while (fgets(line, sizeof(line), file)) {
        if (line[0] == 'c') continue;
        
        if (line[0] == 'p') {
            if (sscanf(line, "p cnf %d %d", &formula->num_vars, &formula->num_clauses) != 2) {
                fprintf(stderr, "Error: Invalid problem line\n");
                free(formula);
                fclose(file);
                return NULL;
            }
            formula->clauses = (Clause*)calloc(formula->num_clauses, sizeof(Clause));
            continue;
        }
        
        if (formula->clauses && clause_idx < formula->num_clauses) {
            int lit;
            char* ptr = line;
            Clause* clause = &formula->clauses[clause_idx];
            clause->num_literals = 0;
            
            while (sscanf(ptr, "%d", &lit) == 1) {
                if (lit == 0) {
                    clause_idx++;
                    break;
                }
                if (clause->num_literals < MAX_LITERALS_PER_CLAUSE) {
                    clause->literals[clause->num_literals++] = lit;
                }
                while (*ptr && (*ptr == ' ' || *ptr == '\t')) ptr++;
                if (*ptr == '-') ptr++;
                while (*ptr && *ptr >= '0' && *ptr <= '9') ptr++;
            }
        }
    }
    
    fclose(file);
    printf("Parsed CNF: %d variables, %d clauses\n", formula->num_vars, formula->num_clauses);
    return formula;
}

void free_cnf(CNFFormula* formula) {
    if (formula) {
        free(formula->clauses);
        free(formula);
    }
}

// ============================================================================
// 3OR Ising Mapping - Build Dense then Convert to CSR
// ============================================================================

// Build dense coupling matrix (temporary)
float* build_3or_ising_dense(CNFFormula* formula, int* total_spins) {
    int n = formula->num_vars;
    int m = formula->num_clauses;
    int N = 1 + n + m;
    
    *total_spins = N;
    
    float* J = (float*)calloc(N * N, sizeof(float));
    
    for (int c = 0; c < m; c++) {
        Clause* clause = &formula->clauses[c];
        if (clause->num_literals < 1) continue;
        
        int lit_a = clause->literals[0];
        int lit_b = (clause->num_literals >= 2) ? clause->literals[1] : clause->literals[0];
        int lit_c = (clause->num_literals >= 3) ? clause->literals[2] : clause->literals[0];
        
        int sign_a = (lit_a > 0) ? 1 : -1;
        int sign_b = (lit_b > 0) ? 1 : -1;
        int sign_c = (lit_c > 0) ? 1 : -1;
        
        int s_a = 1 + abs(lit_a) - 1;
        int s_b = 1 + abs(lit_b) - 1;
        int s_c = 1 + abs(lit_c) - 1;
        int s_m = 1 + n + c;
        
        // REF couplings (index 0)
        J[0 * N + s_a] += sign_a;
        J[s_a * N + 0] += sign_a;
        J[0 * N + s_b] += sign_b;
        J[s_b * N + 0] += sign_b;
        J[0 * N + s_c] += -sign_c;
        J[s_c * N + 0] += -sign_c;
        J[0 * N + s_m] += -3;
        J[s_m * N + 0] += -3;
        
        // Inter-spin couplings
        if (s_a != s_b) {
            J[s_a * N + s_b] += sign_a * sign_b;
            J[s_b * N + s_a] += sign_a * sign_b;
        }
        J[s_a * N + s_m] += -2 * sign_a;
        J[s_m * N + s_a] += -2 * sign_a;
        J[s_b * N + s_m] += -2 * sign_b;
        J[s_m * N + s_b] += -2 * sign_b;
        J[s_c * N + s_m] += sign_c;
        J[s_m * N + s_c] += sign_c;
    }
    
    return J;
}

// Convert dense matrix to CSR format
CSRMatrix* dense_to_csr(const float* dense, int N) {
    CSRMatrix* csr = (CSRMatrix*)malloc(sizeof(CSRMatrix));
    csr->num_rows = N;
    
    // First pass: count non-zeros
    int nnz = 0;
    for (int i = 0; i < N; i++) {
        for (int j = 0; j < N; j++) {
            if (dense[i * N + j] != 0.0f) {
                nnz++;
            }
        }
    }
    
    csr->nnz = nnz;
    csr->values = (float*)malloc(nnz * sizeof(float));
    csr->col_indices = (int*)malloc(nnz * sizeof(int));
    csr->row_ptrs = (int*)malloc((N + 1) * sizeof(int));
    
    // Second pass: fill arrays
    int idx = 0;
    for (int i = 0; i < N; i++) {
        csr->row_ptrs[i] = idx;
        for (int j = 0; j < N; j++) {
            float val = dense[i * N + j];
            if (val != 0.0f) {
                csr->values[idx] = val;
                csr->col_indices[idx] = j;
                idx++;
            }
        }
    }
    csr->row_ptrs[N] = nnz;
    
    return csr;
}

void free_csr(CSRMatrix* csr) {
    if (csr) {
        free(csr->values);
        free(csr->col_indices);
        free(csr->row_ptrs);
        free(csr);
    }
}

// Build 3OR Ising matrix directly in CSR format
CSRMatrix* build_3or_ising_csr(CNFFormula* formula, int* total_spins) {
    // First build dense, then convert (simpler and avoids bugs)
    float* dense = build_3or_ising_dense(formula, total_spins);
    CSRMatrix* csr = dense_to_csr(dense, *total_spins);
    free(dense);
    return csr;
}

// Write Ising graph in RUDY (Gset) format
void write_rudy_format_csr(const CSRMatrix* csr, const char* filename) {
    // Count edges (upper triangular only since symmetric)
    int num_edges = 0;
    for (int i = 0; i < csr->num_rows; i++) {
        for (int idx = csr->row_ptrs[i]; idx < csr->row_ptrs[i + 1]; idx++) {
            int j = csr->col_indices[idx];
            if (j > i) {
                num_edges++;
            }
        }
    }
    
    FILE* file = fopen(filename, "w");
    if (!file) {
        fprintf(stderr, "Error: Cannot open %s for writing\n", filename);
        return;
    }
    
    fprintf(file, "%d %d\n", csr->num_rows, num_edges);
    
    for (int i = 0; i < csr->num_rows; i++) {
        for (int idx = csr->row_ptrs[i]; idx < csr->row_ptrs[i + 1]; idx++) {
            int j = csr->col_indices[idx];
            if (j > i) {
                fprintf(file, "%d %d %d\n", i + 1, j + 1, (int)csr->values[idx]);
            }
        }
    }
    
    fclose(file);
    printf("Wrote Ising graph to %s (RUDY format): %d nodes, %d edges\n", 
           filename, csr->num_rows, num_edges);
}

// ============================================================================
// CUDA Kernels with CSR Sparse Format and tanh(beta * sin) coupling
// ============================================================================

// Initialize curand states
__global__ void init_curand_kernel(curandState* states, unsigned long seed, int num_runs) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < num_runs) {
        curand_init(seed + idx * 1099511628211ULL, idx, 0, &states[idx]);
    }
}

// Initialize phases randomly for all runs
__global__ void init_phases_kernel(
    float* phases,
    curandState* states,
    int num_spins,
    int num_runs,
    float ref_phase
) {
    int run = blockIdx.x;
    int spin = threadIdx.x;
    
    if (run >= num_runs) return;
    
    for (int s = spin; s < num_spins; s += blockDim.x) {
        int idx = run * num_spins + s;
        if (s == 0) {
            phases[idx] = ref_phase;
        } else {
            phases[idx] = curand_uniform(&states[run]);
        }
    }
}

// Triangle wave Ks computation
__device__ __forceinline__ float triangle_ks(float t, float Ks_max) {
    float t_mod = fmodf(t, 1.0f);
    return (t_mod < 0.5f) ? (2.0f * Ks_max * t_mod) : (2.0f * Ks_max * (1.0f - t_mod));
}

// Compute beta at current time (for annealing)
__device__ __forceinline__ float compute_beta(float t, float end_time, 
                                               float beta_start, float beta_end,
                                               bool annealing) {
    if (!annealing) {
        return beta_start;  // Fixed beta
    }
    // Linear annealing from beta_start to beta_end
    float progress = fminf(t / end_time, 1.0f);
    return beta_start + progress * (beta_end - beta_start);
}

// Main simulation kernel - CSR format with tanh(beta * sin) coupling
// One block per run, threads collaborate on spins
__global__ void simulate_oim_csr_kernel(
    float* phases,
    const float* __restrict__ csr_values,
    const int* __restrict__ csr_col_indices,
    const int* __restrict__ csr_row_ptrs,
    curandState* states,
    float* final_hamiltonians,
    int* final_spins,
    int num_spins,
    int num_runs,
    int num_steps,
    float h,
    float K,
    float Ks_max,
    float Kn,
    int N_stable,
    float ref_phase,
    float beta_start,
    float beta_end,
    float end_time,
    bool beta_annealing
) {
    int run = blockIdx.x;
    if (run >= num_runs) return;
    
    int tid = threadIdx.x;
    
    // Shared memory for current phases and new phases
    extern __shared__ float shared_mem[];
    float* current_phases = shared_mem;
    float* new_phases = shared_mem + num_spins;
    
    // Load initial phases into shared memory
    for (int s = tid; s < num_spins; s += blockDim.x) {
        current_phases[s] = phases[run * num_spins + s];
    }
    __syncthreads();
    
    // Get thread-local RNG state
    curandState local_state = states[run + tid * num_runs];
    
    float sqrt_h = sqrtf(h);
    
    // Time integration loop
    for (int step = 0; step < num_steps; step++) {
        float t = step * h;
        float Ks = triangle_ks(t, Ks_max);
        float beta = compute_beta(t, end_time, beta_start, beta_end, beta_annealing);
        
        // Each thread updates some spins
        for (int spin = tid; spin < num_spins; spin += blockDim.x) {
            if (spin == 0) {
                // REF spin fixed
                new_phases[spin] = ref_phase;
            } else {
                float my_phase = current_phases[spin];
                
                // Compute coupling sum using CSR format
                float coupling_sum = 0.0f;
                int row_start = csr_row_ptrs[spin];
                int row_end = csr_row_ptrs[spin + 1];
                
                for (int idx = row_start; idx < row_end; idx++) {
                    int j = csr_col_indices[idx];
                    float Jij = csr_values[idx];
                    float phase_diff = my_phase - current_phases[j];
                    float sin_term = sinf(2.0f * PI * phase_diff);
                    // Modified coupling: tanh(beta * sin(phase_diff))
                    coupling_sum += Jij * tanhf(beta * sin_term);
                }
                
                // SHIL term
                float shil = Ks * sinf(2.0f * PI * N_stable * my_phase);
                
                // Derivative and noise
                float derivative = K * coupling_sum + shil;
                float noise = Kn * curand_normal(&local_state) * sqrt_h;
                
                // Update phase
                new_phases[spin] = my_phase + h * derivative + noise;
            }
        }
        __syncthreads();
        
        // Swap buffers
        for (int s = tid; s < num_spins; s += blockDim.x) {
            current_phases[s] = new_phases[s];
        }
        __syncthreads();
    }
    
    // Save RNG state back
    states[run + tid * num_runs] = local_state;
    
    // Threshold phases and compute Hamiltonian
    for (int s = tid; s < num_spins; s += blockDim.x) {
        float phi = current_phases[s];
        phi = phi - floorf(phi);
        
        float dist0 = fabsf(0.25f - phi);
        float dist1 = fabsf(0.75f - phi);
        
        // Wrap-around distance check
        float w0 = fabsf(0.25f - phi + 1.0f);
        float w1 = fabsf(0.75f - phi + 1.0f);
        if (w0 < dist0) dist0 = w0;
        if (w1 < dist1) dist1 = w1;
        w0 = fabsf(0.25f - phi - 1.0f);
        w1 = fabsf(0.75f - phi - 1.0f);
        if (w0 < dist0) dist0 = w0;
        if (w1 < dist1) dist1 = w1;
        
        // Store thresholded phase and spin
        new_phases[s] = (dist0 < dist1) ? 0.25f : 0.75f;
        final_spins[run * num_spins + s] = (dist0 < dist1) ? 1 : -1;
    }
    __syncthreads();
    
    // Compute Hamiltonian using CSR - parallel reduction
    float local_H = 0.0f;
    
    // Each thread handles a subset of rows
    for (int i = tid; i < num_spins; i += blockDim.x) {
        int row_start = csr_row_ptrs[i];
        int row_end = csr_row_ptrs[i + 1];
        
        for (int idx = row_start; idx < row_end; idx++) {
            int j = csr_col_indices[idx];
            // Only count upper triangular (i < j) to avoid double counting
            if (j > i) {
                float phase_diff = new_phases[i] - new_phases[j];
                local_H += csr_values[idx] * cosf(2.0f * PI * phase_diff);
            }
        }
    }
    
    // Reduce within block using shared memory
    __shared__ float reduction_buf[BLOCK_SIZE];
    reduction_buf[tid] = local_H;
    __syncthreads();
    
    for (int stride = blockDim.x / 2; stride > 0; stride >>= 1) {
        if (tid < stride && tid + stride < blockDim.x) {
            reduction_buf[tid] += reduction_buf[tid + stride];
        }
        __syncthreads();
    }
    
    if (tid == 0) {
        final_hamiltonians[run] = reduction_buf[0];
    }
}

// Warp-based kernel for small problems - CSR format with tanh(beta * sin) coupling
__global__ void simulate_oim_warp_csr_kernel(
    float* all_phases,
    const float* __restrict__ csr_values,
    const int* __restrict__ csr_col_indices,
    const int* __restrict__ csr_row_ptrs,
    curandState* states,
    float* final_hamiltonians,
    int* final_spins,
    int num_spins,
    int num_runs,
    int num_steps,
    float h,
    float K,
    float Ks_max,
    float Kn,
    int N_stable,
    float ref_phase,
    float beta_start,
    float beta_end,
    float end_time,
    bool beta_annealing
) {
    // Warp-based: each warp handles one run
    int warp_id = (blockIdx.x * blockDim.x + threadIdx.x) / 32;
    int lane_id = threadIdx.x % 32;
    
    if (warp_id >= num_runs) return;
    
    // Each thread in warp handles some spins
    float phases_local[32];  // Assuming num_spins <= 32 * 32 = 1024
    int spins_per_thread = (num_spins + 31) / 32;
    
    // Load initial phases
    curandState local_state = states[warp_id * 32 + lane_id];
    for (int i = 0; i < spins_per_thread; i++) {
        int spin = lane_id * spins_per_thread + i;
        if (spin < num_spins) {
            if (spin == 0) {
                phases_local[i] = ref_phase;
            } else {
                phases_local[i] = curand_uniform(&local_state);
            }
        }
    }
    
    float sqrt_h = sqrtf(h);
    
    // Time integration
    for (int step = 0; step < num_steps; step++) {
        float t = step * h;
        float Ks = triangle_ks(t, Ks_max);
        float beta = compute_beta(t, end_time, beta_start, beta_end, beta_annealing);
        
        // Gather all phases via warp shuffle for coupling computation
        for (int i = 0; i < spins_per_thread; i++) {
            int my_spin = lane_id * spins_per_thread + i;
            if (my_spin < num_spins && my_spin != 0) {
                float my_phase = phases_local[i];
                float coupling_sum = 0.0f;
                
                // Use CSR format - iterate over neighbors of my_spin
                int row_start = csr_row_ptrs[my_spin];
                int row_end = csr_row_ptrs[my_spin + 1];
                
                for (int idx = row_start; idx < row_end; idx++) {
                    int other_spin = csr_col_indices[idx];
                    float Jij = csr_values[idx];
                    
                    // Find which thread has other_spin and get its phase
                    int other_thread = other_spin / spins_per_thread;
                    int other_idx = other_spin % spins_per_thread;
                    
                    // Use warp shuffle to get phase from the right thread
                    float other_phase = __shfl_sync(0xFFFFFFFF, 
                        (other_idx < spins_per_thread && other_thread < 32) ? 
                            phases_local[other_idx] : 0.0f, 
                        other_thread);
                    
                    // Handle case where other_spin might be split across threads
                    if (other_thread >= 32 || other_idx >= spins_per_thread) {
                        // Fallback: recalculate proper indices
                        other_thread = other_spin / spins_per_thread;
                        if (other_thread < 32) {
                            other_idx = other_spin - other_thread * spins_per_thread;
                            if (other_idx < spins_per_thread) {
                                other_phase = __shfl_sync(0xFFFFFFFF, phases_local[other_idx], other_thread);
                            }
                        }
                    }
                    
                    float sin_term = sinf(2.0f * PI * (my_phase - other_phase));
                    // Modified coupling: tanh(beta * sin(phase_diff))
                    coupling_sum += Jij * tanhf(beta * sin_term);
                }
                
                float shil = Ks * sinf(2.0f * PI * N_stable * my_phase);
                float derivative = K * coupling_sum + shil;
                float noise = Kn * curand_normal(&local_state) * sqrt_h;
                
                phases_local[i] = my_phase + h * derivative + noise;
            }
        }
        __syncwarp();
    }
    
    // Threshold and compute Hamiltonian
    float local_H = 0.0f;
    
    for (int i = 0; i < spins_per_thread; i++) {
        int my_spin = lane_id * spins_per_thread + i;
        if (my_spin < num_spins) {
            float phi = phases_local[i];
            phi = phi - floorf(phi);
            
            float dist0 = fabsf(0.25f - phi);
            float dist1 = fabsf(0.75f - phi);
            float w = fabsf(0.25f - phi + 1.0f); if (w < dist0) dist0 = w;
            w = fabsf(0.75f - phi + 1.0f); if (w < dist1) dist1 = w;
            w = fabsf(0.25f - phi - 1.0f); if (w < dist0) dist0 = w;
            w = fabsf(0.75f - phi - 1.0f); if (w < dist1) dist1 = w;
            
            float thresh_phase = (dist0 < dist1) ? 0.25f : 0.75f;
            int spin_val = (dist0 < dist1) ? 1 : -1;
            
            final_spins[warp_id * num_spins + my_spin] = spin_val;
            phases_local[i] = thresh_phase;
            
            // Compute partial Hamiltonian using CSR
            int row_start = csr_row_ptrs[my_spin];
            int row_end = csr_row_ptrs[my_spin + 1];
            
            for (int idx = row_start; idx < row_end; idx++) {
                int other_spin = csr_col_indices[idx];
                // Only count upper triangular
                if (other_spin > my_spin) {
                    int other_thread = other_spin / spins_per_thread;
                    int other_idx = other_spin % spins_per_thread;
                    
                    float other_thresh = 0.0f;
                    if (other_thread < 32 && other_idx < spins_per_thread) {
                        other_thresh = __shfl_sync(0xFFFFFFFF, phases_local[other_idx], other_thread);
                    }
                    
                    local_H += csr_values[idx] * cosf(2.0f * PI * (thresh_phase - other_thresh));
                }
            }
        }
    }
    
    // Warp reduction for Hamiltonian
    for (int offset = 16; offset > 0; offset /= 2) {
        local_H += __shfl_down_sync(0xFFFFFFFF, local_H, offset);
    }
    
    if (lane_id == 0) {
        final_hamiltonians[warp_id] = local_H;
    }
    
    states[warp_id * 32 + lane_id] = local_state;
}

// ============================================================================
// Host Solver Functions
// ============================================================================

bool check_clause(Clause* clause, bool* assignment) {
    for (int i = 0; i < clause->num_literals; i++) {
        int lit = clause->literals[i];
        int var = abs(lit) - 1;
        bool var_val = assignment[var];
        if ((lit > 0 && var_val) || (lit < 0 && !var_val)) {
            return true;
        }
    }
    return false;
}

bool verify_sat_solution(CNFFormula* formula, bool* assignment, int verbose) {
    int satisfied = 0;
    int first_failed = -1;
    
    for (int c = 0; c < formula->num_clauses; c++) {
        if (check_clause(&formula->clauses[c], assignment)) {
            satisfied++;
        } else if (first_failed < 0) {
            first_failed = c;
        }
    }
    
    if (satisfied == formula->num_clauses) {
        if (verbose) {
            printf("VERIFICATION PASSED: All %d clauses satisfied\n", formula->num_clauses);
        }
        return true;
    } else {
        if (verbose) {
            printf("VERIFICATION FAILED: %d/%d clauses satisfied\n", satisfied, formula->num_clauses);
            if (first_failed >= 0) {
                Clause* fc = &formula->clauses[first_failed];
                printf("  First failed clause %d: (", first_failed + 1);
                for (int i = 0; i < fc->num_literals; i++) {
                    int lit = fc->literals[i];
                    int var = abs(lit) - 1;
                    printf("%s%d=%s", i > 0 ? " v " : "", lit, assignment[var] ? "T" : "F");
                }
                printf(")\n");
            }
        }
        return false;
    }
}

typedef struct {
    bool sat;
    bool* assignment;
    float final_hamiltonian;
    float expected_hamiltonian;
    int num_satisfied_clauses;
    int total_clauses;
} SATResult;

SATResult solve_sat_cuda(CNFFormula* formula, int num_runs, int verbose, 
                         const char* graph_file, SimParams params) {
    SATResult result;
    result.sat = false;
    result.assignment = (bool*)calloc(formula->num_vars, sizeof(bool));
    result.total_clauses = formula->num_clauses;
    result.num_satisfied_clauses = 0;
    
    // Build Ising network in CSR format
    int num_spins;
    CSRMatrix* h_csr = build_3or_ising_csr(formula, &num_spins);
    
    // Write graph to file if requested
    if (graph_file != NULL) {
        write_rudy_format_csr(h_csr, graph_file);
    }
    
    if (verbose) {
        printf("Built 3OR Ising network: %d spins (%d vars + %d clause aux + 1 REF)\n",
               num_spins, formula->num_vars, formula->num_clauses);
        printf("CSR format: %d non-zeros (sparsity: %.2f%%)\n", 
               h_csr->nnz, 100.0f * h_csr->nnz / (num_spins * num_spins));
        printf("Running %d parallel simulations on GPU...\n", num_runs);
        printf("Parameters: K=%.2f, Ks=%.2f, Kn=%.4f, end_time=%.2f, h=%.6f\n",
               params.K, params.Ks_max, params.Kn, params.end_time, params.h);
        if (params.beta_annealing) {
            printf("Beta annealing: %.2f -> %.2f\n", params.beta_start, params.beta_end);
        } else {
            printf("Fixed beta: %.2f\n", params.beta);
        }
    }
    
    // Simulation parameters
    int num_steps = (int)(params.end_time / params.h);
    
    result.expected_hamiltonian = -4.0f * formula->num_clauses;
    
    // Allocate device memory for CSR format
    float *d_csr_values, *d_phases, *d_hamiltonians;
    int *d_csr_col_indices, *d_csr_row_ptrs, *d_spins;
    curandState *d_states;
    
    size_t values_size = h_csr->nnz * sizeof(float);
    size_t col_indices_size = h_csr->nnz * sizeof(int);
    size_t row_ptrs_size = (num_spins + 1) * sizeof(int);
    size_t phases_size = num_runs * num_spins * sizeof(float);
    size_t ham_size = num_runs * sizeof(float);
    size_t spins_size = num_runs * num_spins * sizeof(int);
    size_t states_size = num_runs * BLOCK_SIZE * sizeof(curandState);
    
    CUDA_CHECK(cudaMalloc(&d_csr_values, values_size));
    CUDA_CHECK(cudaMalloc(&d_csr_col_indices, col_indices_size));
    CUDA_CHECK(cudaMalloc(&d_csr_row_ptrs, row_ptrs_size));
    CUDA_CHECK(cudaMalloc(&d_phases, phases_size));
    CUDA_CHECK(cudaMalloc(&d_hamiltonians, ham_size));
    CUDA_CHECK(cudaMalloc(&d_spins, spins_size));
    CUDA_CHECK(cudaMalloc(&d_states, states_size));
    
    // Copy CSR data to device
    CUDA_CHECK(cudaMemcpy(d_csr_values, h_csr->values, values_size, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_csr_col_indices, h_csr->col_indices, col_indices_size, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_csr_row_ptrs, h_csr->row_ptrs, row_ptrs_size, cudaMemcpyHostToDevice));
    
    // Initialize random states
    int init_blocks = (num_runs * BLOCK_SIZE + BLOCK_SIZE - 1) / BLOCK_SIZE;
    init_curand_kernel<<<init_blocks, BLOCK_SIZE>>>(d_states, time(NULL), num_runs * BLOCK_SIZE);
    CUDA_CHECK(cudaDeviceSynchronize());
    
    // Initialize phases
    int threads = min(num_spins, BLOCK_SIZE);
    init_phases_kernel<<<num_runs, threads>>>(d_phases, d_states, num_spins, num_runs, params.ref_phase);
    CUDA_CHECK(cudaDeviceSynchronize());
    
    // Run simulation
    cudaEvent_t start, stop;
    cudaEventCreate(&start);
    cudaEventCreate(&stop);
    cudaEventRecord(start);
    
    // Determine beta values for kernel
    float beta_start_val = params.beta_annealing ? params.beta_start : params.beta;
    float beta_end_val = params.beta_annealing ? params.beta_end : params.beta;
    
    // Choose kernel based on problem size
    size_t shared_mem = 2 * num_spins * sizeof(float);
    if (num_spins <= 256) {
        simulate_oim_csr_kernel<<<num_runs, min(num_spins, BLOCK_SIZE), shared_mem>>>(
            d_phases, d_csr_values, d_csr_col_indices, d_csr_row_ptrs,
            d_states, d_hamiltonians, d_spins,
            num_spins, num_runs, num_steps, params.h, params.K, params.Ks_max, 
            params.Kn, params.N_stable, params.ref_phase,
            beta_start_val, beta_end_val, params.end_time, params.beta_annealing
        );
    } else {
        simulate_oim_csr_kernel<<<num_runs, BLOCK_SIZE, shared_mem>>>(
            d_phases, d_csr_values, d_csr_col_indices, d_csr_row_ptrs,
            d_states, d_hamiltonians, d_spins,
            num_spins, num_runs, num_steps, params.h, params.K, params.Ks_max, 
            params.Kn, params.N_stable, params.ref_phase,
            beta_start_val, beta_end_val, params.end_time, params.beta_annealing
        );
    }
    
    CUDA_CHECK(cudaDeviceSynchronize());
    
    cudaEventRecord(stop);
    cudaEventSynchronize(stop);
    float ms = 0;
    cudaEventElapsedTime(&ms, start, stop);
    
    if (verbose) {
        printf("GPU kernel time: %.3f ms\n", ms);
    }
    
    // Copy results back
    float* h_hamiltonians = (float*)malloc(ham_size);
    int* h_spins = (int*)malloc(spins_size);
    
    CUDA_CHECK(cudaMemcpy(h_hamiltonians, d_hamiltonians, ham_size, cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaMemcpy(h_spins, d_spins, spins_size, cudaMemcpyDeviceToHost));
    
    // Find best result
    int best_run = 0;
    float best_H = h_hamiltonians[0];
    for (int r = 1; r < num_runs; r++) {
        if (h_hamiltonians[r] < best_H) {
            best_H = h_hamiltonians[r];
            best_run = r;
        }
    }
    
    result.final_hamiltonian = best_H;
    
    if (verbose >= 2) {
        float min_H = best_H, max_H = best_H, sum_H = 0;
        int success_count = 0;
        for (int r = 0; r < num_runs; r++) {
            if (h_hamiltonians[r] < min_H) min_H = h_hamiltonians[r];
            if (h_hamiltonians[r] > max_H) max_H = h_hamiltonians[r];
            sum_H += h_hamiltonians[r];
            if (fabsf(h_hamiltonians[r] - result.expected_hamiltonian) < 0.5f) {
                success_count++;
            }
        }
        printf("Hamiltonian stats: Min=%.2f, Max=%.2f, Mean=%.2f\n",
               min_H, max_H, sum_H / num_runs);
        printf("Success rate: %d/%d (%.1f%%)\n",
               success_count, num_runs, 100.0f * success_count / num_runs);
    }
    
    // Extract assignment
    for (int v = 0; v < formula->num_vars; v++) {
        result.assignment[v] = (h_spins[best_run * num_spins + 1 + v] == 1);
    }
    
    // Verify by plugging variables into clauses
    bool verified = verify_sat_solution(formula, result.assignment, verbose);
    result.num_satisfied_clauses = 0;
    for (int c = 0; c < formula->num_clauses; c++) {
        if (check_clause(&formula->clauses[c], result.assignment)) {
            result.num_satisfied_clauses++;
        }
    }
    
    // SAT only if verification passes
    if (verified) {
        result.sat = true;
    } else if (fabsf(best_H - result.expected_hamiltonian) < 0.5f) {
        if (verbose) {
            printf("WARNING: Hamiltonian indicates SAT but verification failed!\n");
        }
        result.sat = false;
    }
    
    // Cleanup
    free_csr(h_csr);
    free(h_hamiltonians);
    free(h_spins);
    cudaFree(d_csr_values);
    cudaFree(d_csr_col_indices);
    cudaFree(d_csr_row_ptrs);
    cudaFree(d_phases);
    cudaFree(d_hamiltonians);
    cudaFree(d_spins);
    cudaFree(d_states);
    cudaEventDestroy(start);
    cudaEventDestroy(stop);
    
    return result;
}

// ============================================================================
// Main
// ============================================================================

void print_usage(const char* prog) {
    printf("Usage: %s <cnf_file> [options]\n", prog);
    printf("Options:\n");
    printf("  -r <runs>       Number of parallel GPU runs (default: 4096)\n");
    printf("  -g <file>       Write Ising graph to file in RUDY format\n");
    printf("  -v              Verbose output\n");
    printf("  -vv             Very verbose output\n");
    printf("\nSimulation parameters:\n");
    printf("  -K <val>        Coupling strength (default: 8.0)\n");
    printf("  -Ks <val>       SHIL maximum strength (default: 15.0)\n");
    printf("  -Kn <val>       Noise strength (default: 0.01)\n");
    printf("  -t <val>        End time (default: 20.0)\n");
    printf("  -h <val>        Time step/resolution (default: 0.001)\n");
    printf("\nBeta (tanh coupling) parameters:\n");
    printf("  -beta <val>     Fixed beta value (default: 1.0)\n");
    printf("  -beta_start <val>  Starting beta for annealing\n");
    printf("  -beta_end <val>    Ending beta for annealing\n");
    printf("  -anneal         Enable beta annealing (linear increase over time)\n");
}

int main(int argc, char* argv[]) {
    if (argc < 2) {
        print_usage(argv[0]);
        return 1;
    }
    
    const char* cnf_file = argv[1];
    const char* graph_file = NULL;
    int num_runs = 4096;
    int verbose = 1;
    
    // Default simulation parameters
    SimParams params;
    params.K = 8.0f;
    params.Ks_max = 15.0f;
    params.Kn = 0.01f;
    params.end_time = 20.0f;
    params.h = 1e-3f;
    params.beta = 1.0f;
    params.beta_start = 0.1f;
    params.beta_end = 5.0f;
    params.beta_annealing = false;
    params.N_stable = 2;
    params.ref_phase = 0.25f;
    
    for (int i = 2; i < argc; i++) {
        if (strcmp(argv[i], "-r") == 0 && i + 1 < argc) {
            num_runs = atoi(argv[++i]);
        } else if (strcmp(argv[i], "-g") == 0 && i + 1 < argc) {
            graph_file = argv[++i];
        } else if (strcmp(argv[i], "-vv") == 0) {
            verbose = 2;
        } else if (strcmp(argv[i], "-v") == 0) {
            verbose = 1;
        } else if (strcmp(argv[i], "-K") == 0 && i + 1 < argc) {
            params.K = atof(argv[++i]);
        } else if (strcmp(argv[i], "-Ks") == 0 && i + 1 < argc) {
            params.Ks_max = atof(argv[++i]);
        } else if (strcmp(argv[i], "-Kn") == 0 && i + 1 < argc) {
            params.Kn = atof(argv[++i]);
        } else if (strcmp(argv[i], "-t") == 0 && i + 1 < argc) {
            params.end_time = atof(argv[++i]);
        } else if (strcmp(argv[i], "-dt") == 0 && i + 1 < argc) {
            // Using -dt to avoid conflict with -h for help
            params.h = atof(argv[++i]);
        } else if (strcmp(argv[i], "-beta") == 0 && i + 1 < argc) {
            params.beta = atof(argv[++i]);
        } else if (strcmp(argv[i], "-beta_start") == 0 && i + 1 < argc) {
            params.beta_start = atof(argv[++i]);
        } else if (strcmp(argv[i], "-beta_end") == 0 && i + 1 < argc) {
            params.beta_end = atof(argv[++i]);
        } else if (strcmp(argv[i], "-anneal") == 0) {
            params.beta_annealing = true;
        }
    }
    
    // Check CUDA
    int device_count;
    cudaGetDeviceCount(&device_count);
    if (device_count == 0) {
        fprintf(stderr, "No CUDA devices found!\n");
        return 1;
    }
    
    cudaDeviceProp prop;
    cudaGetDeviceProperties(&prop, 0);
    if (verbose) {
        printf("GPU: %s (SM %d.%d, %d SMs)\n", 
               prop.name, prop.major, prop.minor, prop.multiProcessorCount);
    }
    
    printf("======================================\n");
    printf("3OR SAT Solver (CUDA GPU - CSR Sparse)\n");
    printf("Coupling: tanh(beta * sin(phase_diff))\n");
    printf("======================================\n\n");
    
    CNFFormula* formula = parse_cnf(cnf_file);
    if (!formula) return 1;
    
    printf("Formula: %d variables, %d clauses\n", formula->num_vars, formula->num_clauses);
    printf("\nSolving with %d parallel GPU runs...\n", num_runs);
    
    cudaEvent_t total_start, total_stop;
    cudaEventCreate(&total_start);
    cudaEventCreate(&total_stop);
    cudaEventRecord(total_start);
    
    SATResult result = solve_sat_cuda(formula, num_runs, verbose, graph_file, params);
    
    cudaEventRecord(total_stop);
    cudaEventSynchronize(total_stop);
    float total_ms;
    cudaEventElapsedTime(&total_ms, total_start, total_stop);
    
    printf("\n======================================\n");
    printf("RESULTS\n");
    printf("======================================\n");
    printf("Total time: %.3f seconds\n", total_ms / 1000.0f);
    printf("Final Hamiltonian: %.2f\n", result.final_hamiltonian);
    printf("Expected minimum:  %.2f\n", result.expected_hamiltonian);
    printf("Satisfied clauses: %d / %d\n", result.num_satisfied_clauses, result.total_clauses);
    
    printf("\n");
    if (result.sat) {
        printf("*** SATISFIABLE ***\n\nSolution:\n");
        for (int v = 0; v < formula->num_vars; v++) {
            printf("  x%d = %s\n", v + 1, result.assignment[v] ? "TRUE" : "FALSE");
        }
        printf("\nCompact: ");
        for (int v = 0; v < formula->num_vars; v++) {
            printf("%d ", result.assignment[v] ? (v + 1) : -(v + 1));
        }
        printf("0\n");
    } else {
        printf("*** UNKNOWN (possibly UNSAT) ***\n");
        printf("\nBest partial (%d/%d clauses): ", result.num_satisfied_clauses, result.total_clauses);
        for (int v = 0; v < formula->num_vars; v++) {
            printf("%d ", result.assignment[v] ? (v + 1) : -(v + 1));
        }
        printf("0\n");
    }
    
    free(result.assignment);
    free_cnf(formula);
    cudaEventDestroy(total_start);
    cudaEventDestroy(total_stop);
    
    return result.sat ? 0 : 1;
}
