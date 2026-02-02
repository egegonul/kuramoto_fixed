#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>
#include <time.h>
#include <unistd.h> // For access()

#define PI 3.14159265358979323846

// Function declarations
void thresholding(double* delphi, double* possible_stable_sols, int n, int N, double* thresholded_delphi);
double calc_hamil(double** J, double* delphi, double* possible_stable_sols, int n, int N);
void ForwardEuler(double* t, double** delphi, double h, double** J, double K, double* Ks, 
                 double Kn, int N, double* ham, double* possible_stable_sols, int steps, int n,
                 int* fixed_oscillators, double* fixed_phases, int num_fixed);
void triangle_Ks(double* t, double* Ks, double Ks_max, int steps);
void read_graph(const char* filename, int* n_ptr, double*** J_ptr);
void read_fixed_oscillators(const char* filename, int** fixed_oscillators_ptr, 
                           double** fixed_phases_ptr, int* num_fixed_ptr, 
                           double* possible_stable_sols, int N);
void group_nodes_by_phase(double* final_phases, double* possible_stable_sols, int n, int N, 
                         int** group1_ptr, int* group1_size_ptr, 
                         int** group2_ptr, int* group2_size_ptr);
double calc_solution_hamiltonian(double** J, int n, int* group1, int group1_size, 
                               int* group2, int group2_size);
double calc_cut_size(double** J, int* group1, int group1_size, int* group2, int group2_size);
void calc_max_cut_info(double** J, int n, int* group1, int group1_size, 
                      int* group2, int group2_size, double* max_cut_ptr, 
                      double* total_weight_ptr, int* cut_edge_count_ptr, 
                      int* total_edge_count_ptr);

// Random number generator between 0 and 1
double rand_double() {
    return (double)rand() / RAND_MAX;
}

// Gaussian random number generator (Box-Muller transform)
double rand_normal(double mean, double stddev) {
    static double n2 = 0.0;
    static int n2_cached = 0;
    
    if (n2_cached) {
        n2_cached = 0;
        return mean + n2 * stddev;
    }
    
    double x, y, r;
    do {
        x = 2.0 * rand_double() - 1.0;
        y = 2.0 * rand_double() - 1.0;
        r = x*x + y*y;
    } while (r >= 1.0 || r == 0.0);
    
    double d = sqrt(-2.0 * log(r) / r);
    double n1 = x * d;
    n2 = y * d;
    n2_cached = 1;
    
    return mean + n1 * stddev;
}

// Threshold phases to the nearest stable solution
void thresholding(double* delphi, double* possible_stable_sols, int n, int N, double* thresholded_delphi) {
    for (int i = 0; i < n; i++) {
        double delphi_val = delphi[i];
        
        // Wrap phase to [0,1)
        if (delphi_val >= 1.0) {
            delphi_val -= 1.0;
        } else if (delphi_val < 0.0) {
            delphi_val += 1.0;
        }
        
        // Map to the nearest stable solution
        double min_dist = fabs(possible_stable_sols[0] - delphi_val);
        int min_idx = 0;
        
        for (int j = 1; j < N; j++) {
            double dist = fabs(possible_stable_sols[j] - delphi_val);
            if (dist < min_dist) {
                min_dist = dist;
                min_idx = j;
            }
        }
        
        thresholded_delphi[i] = possible_stable_sols[min_idx];
    }
}

// Calculate Hamiltonian energy
double calc_hamil(double** J, double* delphi, double* possible_stable_sols, int n, int N) {
    double* thresholded_delphi = (double*)malloc(n * sizeof(double));
    thresholding(delphi, possible_stable_sols, n, N, thresholded_delphi);
    
    double func_val = 0.0;
    for (int i = 0; i < n; i++) {
        for (int j = i + 1; j < n; j++) {
            func_val += J[i][j] * cos(2.0 * PI * (thresholded_delphi[i] - thresholded_delphi[j]));
        }
    }
    
    free(thresholded_delphi);
    return func_val;
}

// Modified Forward Euler integration with fixed oscillators
void ForwardEuler(double* t, double** delphi, double h, double** J, double K, double* Ks, 
                 double Kn, int N, double* ham, double* possible_stable_sols, int steps, int n,
                 int* fixed_oscillators, double* fixed_phases, int num_fixed) {
    
    // Pre-allocate arrays for improved performance
    double* current_phase = (double*)malloc(n * sizeof(double));
    double* derivative = (double*)malloc(n * sizeof(double));
    double* noise = (double*)malloc(n * sizeof(double));
    double* sin_term = (double*)malloc(n * sizeof(double));
    double sqrt_h = sqrt(h);
    
    // Create an array to quickly check if an oscillator is fixed
    int* is_fixed = (int*)calloc(n, sizeof(int));
    for (int i = 0; i < num_fixed; i++) {
        is_fixed[fixed_oscillators[i]] = 1;
    }
    
    // Set initial fixed phases
    for (int i = 0; i < num_fixed; i++) {
        int osc_idx = fixed_oscillators[i];
        delphi[osc_idx][0] = fixed_phases[i];
    }
    
    for (int step = 1; step < steps; step++) {
        // Copy current phase for this step
        for (int i = 0; i < n; i++) {
            current_phase[i] = delphi[i][step - 1];
        }
        
        // Compute all sin terms for the second part of the derivative
        for (int i = 0; i < n; i++) {
            sin_term[i] = sin(2.0 * PI * N * current_phase[i]);
        }
        
        // Compute derivatives for all oscillators
        memset(derivative, 0, n * sizeof(double));
        
        // Compute pairwise interactions (vectorized approach)
        for (int i = 0; i < n; i++) {
            // Skip derivative calculation for fixed oscillators
            if (is_fixed[i]) {
                continue;
            }
            
            for (int j = 0; j < n; j++) {
                if (i != j) {
                    double phase_diff = current_phase[i] - current_phase[j];
                    derivative[i] += J[i][j] * sin(2.0 * PI * phase_diff);
                }
            }
            // Add the drive term
            derivative[i] = K * derivative[i] + Ks[step - 1] * sin_term[i];
            
            // Generate noise term
            noise[i] = Kn * rand_normal(0.0, sqrt_h);
            
            // Update phase
            delphi[i][step] = current_phase[i] + h * derivative[i] + noise[i];
        }
        
        // Set fixed oscillator phases for this step
        for (int i = 0; i < num_fixed; i++) {
            int osc_idx = fixed_oscillators[i];
            delphi[osc_idx][step] = fixed_phases[i];
        }
        
        // Compute Hamiltonian
        ham[step - 1] = calc_hamil(J, current_phase, possible_stable_sols, n, N);
    }
    
    // Last timestep Hamiltonian
    double* final_phase = (double*)malloc(n * sizeof(double));
    for (int i = 0; i < n; i++) {
        final_phase[i] = delphi[i][steps - 1];
    }
    ham[steps - 1] = calc_hamil(J, final_phase, possible_stable_sols, n, N);
    
    // Clean up
    free(current_phase);
    free(derivative);
    free(noise);
    free(sin_term);
    free(final_phase);
    free(is_fixed);
}

// Generate triangular waveform for Ks over time
void triangle_Ks(double* t, double* Ks, double Ks_max, int steps) {
    int j = 0;
    int t_end = (int)round(t[steps - 1]);
    
    for (int i = 1; i <= t_end; i++) {
        // Rising edge
        while (j < steps && t[j] <= 0.5 * (2 * i - 1)) {
            Ks[j] = 2 * Ks_max * t[j] - 2 * Ks_max * (i - 1);
            j++;
        }
        // Falling edge
        while (j < steps && t[j] > 0.5 * (2 * i - 1) && t[j] < i) {
            Ks[j] = -2 * Ks_max * t[j] + 2 * Ks_max * i;
            j++;
        }
    }
}

// Read graph from file
void read_graph(const char* filename, int* n_ptr, double*** J_ptr) {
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
    
    // Allocate J matrix
    double** J = (double**)malloc(n * sizeof(double*));
    for (int i = 0; i < n; i++) {
        J[i] = (double*)calloc(n, sizeof(double)); // Initialize to 0
    }
    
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
        J[u][v] = weight;
        J[v][u] = weight;
    }
    
    fclose(file);
    
    *n_ptr = n;
    *J_ptr = J;
}

// Read fixed oscillators from file
void read_fixed_oscillators(const char* filename, int** fixed_oscillators_ptr, 
                           double** fixed_phases_ptr, int* num_fixed_ptr, 
                           double* possible_stable_sols, int N) {
    FILE* file = fopen(filename, "r");
    if (file == NULL) {
        printf("Error opening fixed oscillators file: %s\n", filename);
        *num_fixed_ptr = 0;
        return;
    }
    
    // First read the number of fixed oscillators
    int num_fixed;
    if (fscanf(file, "%d", &num_fixed) != 1) {
        printf("Error reading number of fixed oscillators\n");
        fclose(file);
        *num_fixed_ptr = 0;
        return;
    }
    
    // Allocate memory
    int* fixed_oscillators = (int*)malloc(num_fixed * sizeof(int));
    double* fixed_phases = (double*)malloc(num_fixed * sizeof(double));
    
    // Read each oscillator and its target phase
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
        
        // Convert to 0-indexed if needed (assuming file uses 1-indexed oscillators)
        fixed_oscillators[i] = osc_idx - 1;
        
        // Check if phase_idx is valid
        if (phase_idx < 0 || phase_idx >= N) {
            printf("Invalid phase index %d for oscillator %d\n", phase_idx, osc_idx);
            phase_idx = 0;  // Default to first phase
        }
        
        fixed_phases[i] = possible_stable_sols[phase_idx];
    }
    
    fclose(file);
    
    // Set return values
    *fixed_oscillators_ptr = fixed_oscillators;
    *fixed_phases_ptr = fixed_phases;
    *num_fixed_ptr = num_fixed;
    
    printf("Read %d fixed oscillators from file %s\n", num_fixed, filename);
}

// Group nodes by their final phases
void group_nodes_by_phase(double* final_phases, double* possible_stable_sols, int n, int N,
                         int** group1_ptr, int* group1_size_ptr, 
                         int** group2_ptr, int* group2_size_ptr) {
    
    // Count how many nodes will go in each group
    int group1_count = 0;
    int group2_count = 0;
    
    // Temporary arrays to hold node assignments
    int* temp_group1 = (int*)malloc(n * sizeof(int));
    int* temp_group2 = (int*)malloc(n * sizeof(int));
    
    for (int i = 0; i < n; i++) {
        double phi = final_phases[i];
        
        // Wrap phase to [0,1)
        if (phi >= 1.0) {
            phi -= 1.0;
        } else if (phi < 0.0) {
            phi += 1.0;
        }
        
        // Find closest stable solution
        double min_dist = fabs(possible_stable_sols[0] - phi);
        int closest_sol_idx = 0;
        
        for (int j = 1; j < N; j++) {
            double dist = fabs(possible_stable_sols[j] - phi);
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
    
    // Allocate final arrays with the correct size
    *group1_ptr = (int*)malloc(group1_count * sizeof(int));
    *group2_ptr = (int*)malloc(group2_count * sizeof(int));
    
    // Copy values
    memcpy(*group1_ptr, temp_group1, group1_count * sizeof(int));
    memcpy(*group2_ptr, temp_group2, group2_count * sizeof(int));
    
    // Set sizes
    *group1_size_ptr = group1_count;
    *group2_size_ptr = group2_count;
    
    // Free temporary arrays
    free(temp_group1);
    free(temp_group2);
}

// Calculate the Hamiltonian of the solution
double calc_solution_hamiltonian(double** J, int n, int* group1, int group1_size, 
                               int* group2, int group2_size) {
    double* spins = (double*)calloc(n, sizeof(double));
    
    // Assign spins +1 to group1 and -1 to group2
    for (int i = 0; i < group1_size; i++) {
        spins[group1[i] - 1] = 1.0;  // Adjust for 1-indexing
    }
    
    for (int i = 0; i < group2_size; i++) {
        spins[group2[i] - 1] = -1.0;  // Adjust for 1-indexing
    }
    
    // Calculate Hamiltonian
    double H = 0.0;
    for (int i = 0; i < n; i++) {
        for (int j = i + 1; j < n; j++) {
            H += J[i][j] * spins[i] * spins[j];
        }
    }
    
    free(spins);
    return H;
}

// Calculate the cut size of the solution
double calc_cut_size(double** J, int* group1, int group1_size, int* group2, int group2_size) {
    double cut_size = 0.0;
    
    // Compute cut size (negative weights contribute positively in max-cut)
    for (int i = 0; i < group1_size; i++) {
        for (int j = 0; j < group2_size; j++) {
            // For max-cut with negative weights, we negate the weight
            cut_size -= J[group1[i] - 1][group2[j] - 1];
        }
    }
    
    return cut_size;
}

// Calculate detailed information about the max-cut
void calc_max_cut_info(double** J, int n, int* group1, int group1_size, 
                      int* group2, int group2_size, double* max_cut_ptr, 
                      double* total_weight_ptr, int* cut_edge_count_ptr, 
                      int* total_edge_count_ptr) {
    
    double total_weight = 0.0;
    double cut_weight = 0.0;
    int cut_edge_count = 0;
    int total_edge_count = 0;
    
    // Calculate total weight and edge count
    for (int i = 0; i < n; i++) {
        for (int j = i + 1; j < n; j++) {
            if (J[i][j] != 0) {
                total_weight += fabs(J[i][j]);
                total_edge_count++;
            }
        }
    }
    
    // Calculate cut weight and edge count
    for (int i = 0; i < group1_size; i++) {
        for (int j = 0; j < group2_size; j++) {
            int u = group1[i] - 1;  // Convert to 0-indexed
            int v = group2[j] - 1;  // Convert to 0-indexed
            
            if (J[u][v] != 0) {
                // For max-cut, negative weights contribute positively
                cut_weight -= J[u][v];
                cut_edge_count++;
            }
        }
    }
    
    *max_cut_ptr = cut_weight;
    *total_weight_ptr = total_weight;
    *cut_edge_count_ptr = cut_edge_count;
    *total_edge_count_ptr = total_edge_count;
}

// Main function
int main() {
    // Seed random number generator
    srand((unsigned int)time(NULL));
    
    // Read the graph from file
    int n;
    double** J;
    read_graph("rudy.txt", &n, &J);
    
    // Simulation time parameters
    int N = 2;  // Number of discrete stable phase solutions
    double t_start = 0.0;
    double t_stop = 10.0;
    double h = 1e-4;
    int steps = (int)((t_stop - t_start) / h) + 2;
    
    // Allocate memory for time array
    double* t = (double*)malloc(steps * sizeof(double));
    t[0] = t_start;
    for (int i = 1; i < steps; i++) {
        t[i] = t[i - 1] + h;
    }
    
    // Initialize phase differences (2D array)
    double** delphi = (double**)malloc(n * sizeof(double*));
    for (int i = 0; i < n; i++) {
        delphi[i] = (double*)malloc(steps * sizeof(double));
        // Initialize first timestep with random values
        delphi[i][0] = rand_double();
    }
    
    // Dynamics parameters
    double K = 8;     // Coupling strength
    double Ks_max = 15; // Maximum amplitude for Ks modulation
    double Kn = 0;     // Noise amplitude
    
    // Allocate and initialize Ks array
    double* Ks = (double*)calloc(steps, sizeof(double));
    triangle_Ks(t, Ks, Ks_max, steps);
    
    // Allocate memory for Hamiltonian values
    double* ham = (double*)calloc(steps, sizeof(double));
    
    // Define possible stable solutions
    double* possible_stable_sols = (double*)malloc(N * sizeof(double));
    for (int i = 0; i < N; i++) {
        possible_stable_sols[i] = (2.0 * i + 1.0) / (2.0 * N);
    }
    
    printf("Possible stable solutions: ");
    for (int i = 0; i < N; i++) {
        printf("%.3f ", possible_stable_sols[i]);
    }
    printf("\n");
    
    // Define fixed oscillators
    int num_fixed;
    int* fixed_oscillators;
    double* fixed_phases;
    
    // Check if fixed_oscillators.txt exists
    if (access("fixed_oscillators.txt", F_OK) != -1) {
        // Read fixed oscillators from file
        read_fixed_oscillators("fixed_oscillators.txt", &fixed_oscillators, 
                              &fixed_phases, &num_fixed, possible_stable_sols, N);
    } else {
        // Use default values
        printf("No fixed_oscillators.txt file found. Using default fixed oscillators.\n");
        
        // Default: fix oscillators 0 and 3
        num_fixed = 2;
        fixed_oscillators = (int*)malloc(num_fixed * sizeof(int));
        fixed_phases = (double*)malloc(num_fixed * sizeof(double));
        
        fixed_oscillators[0] = 0;  // First oscillator (0-indexed)
        fixed_phases[0] = possible_stable_sols[0];  // Fix to first stable solution
        
        fixed_oscillators[1] = 3;  // Fourth oscillator (0-indexed)
        fixed_phases[1] = possible_stable_sols[1];  // Fix to second stable solution
    }
    
    // Print fixed oscillator information
    printf("Fixed oscillators:\n");
    for (int i = 0; i < num_fixed; i++) {
        printf("Oscillator %d fixed to phase %.3f\n", 
               fixed_oscillators[i] + 1, fixed_phases[i]);
    }
    
    // Run simulation
    printf("Running simulation with %d nodes and %d time steps...\n", n, steps);
    clock_t start_time = clock();
    
    ForwardEuler(t, delphi, h, J, K, Ks, Kn, N, ham, possible_stable_sols, steps, n,
                fixed_oscillators, fixed_phases, num_fixed);
    
    clock_t end_time = clock();
    double elapsed_time = (double)(end_time - start_time) / CLOCKS_PER_SEC;
    printf("Simulation completed in %.3f seconds\n", elapsed_time);
    
    // Find minimum Hamiltonian
    double min_ham = ham[0];
    for (int i = 1; i < steps; i++) {
        if (ham[i] < min_ham) {
            min_ham = ham[i];
        }
    }
    printf("Minimum Hamiltonian: %.2f\n", min_ham);
    
    // Extract final phases
    double* final_phases = (double*)malloc(n * sizeof(double));
    for (int i = 0; i < n; i++) {
        final_phases[i] = delphi[i][steps - 1];
    }
    
    // Group nodes based on final phases
    int* group1;
    int* group2;
    int group1_size, group2_size;
    
    group_nodes_by_phase(final_phases, possible_stable_sols, n, N, 
                         &group1, &group1_size, &group2, &group2_size);
    
    // Print grouped nodes
    printf("\nGrouped Nodes Based on Final Phases:\n");
    printf("Cluster center %.3f cycles (%.1f°): Nodes ", 
           possible_stable_sols[0], possible_stable_sols[0] * 360.0);
    for (int i = 0; i < group1_size; i++) {
        printf("%d ", group1[i]);
    }
    printf("\n");
    
    printf("Cluster center %.3f cycles (%.1f°): Nodes ", 
           possible_stable_sols[1], possible_stable_sols[1] * 360.0);
    for (int i = 0; i < group2_size; i++) {
        printf("%d ", group2[i]);
    }
    printf("\n");
    
    // Calculate solution Hamiltonian
    double solutionHamiltonian = calc_solution_hamiltonian(J, n, group1, group1_size, group2, group2_size);
    printf("\nHamiltonian of the generated solution: %.2f\n", solutionHamiltonian);
    
    // Calculate cut size
    double cut_size = calc_cut_size(J, group1, group1_size, group2, group2_size);
    printf("Cut size of the generated solution: %.2f\n", cut_size);
    
    // Calculate max-cut information
    double max_cut, total_weight;
    int cut_edge_count, total_edge_count;
    
    calc_max_cut_info(J, n, group1, group1_size, group2, group2_size,
                     &max_cut, &total_weight, &cut_edge_count, &total_edge_count);
    
    printf("\n--- Max-Cut Analysis ---\n");
    printf("Max-Cut size: %.2f\n", -max_cut);
    printf("Total edge weight in graph: %.2f\n", total_weight);
    
    if (total_weight > 0) {
        printf("Cut ratio (cut weight / total weight): %.2f%%\n", (max_cut / total_weight * 100.0));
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
    
    // Write output to files for external plotting if needed
    FILE* phase_file = fopen("phase_evolution.dat", "w");
    fprintf(phase_file, "# Time");
    for (int i = 0; i < n; i++) {
        fprintf(phase_file, "\tOsc%d", i + 1);
    }
    fprintf(phase_file, "\n");
    
    for (int step = 0; step < steps; step++) {
        fprintf(phase_file, "%.6f", t[step]);
        for (int i = 0; i < n; i++) {
            fprintf(phase_file, "\t%.6f", delphi[i][step]);
        }
        fprintf(phase_file, "\n");
    }
    fclose(phase_file);
    
    FILE* ham_file = fopen("hamiltonian.dat", "w");
    fprintf(ham_file, "# Time\tHamiltonian\n");
    for (int step = 0; step < steps; step++) {
        fprintf(ham_file, "%.6f\t%.6f\n", t[step], ham[step]);
    }
    fclose(ham_file);
    
    FILE* ks_file = fopen("ks_modulation.dat", "w");
    fprintf(ks_file, "# Time\tKs\n");
    for (int step = 0; step < steps; step++) {
        fprintf(ks_file, "%.6f\t%.6f\n", t[step], Ks[step]);
    }
    fclose(ks_file);
    
    printf("\nOutput data files created for external plotting:\n");
    printf("- phase_evolution.dat\n");
    printf("- hamiltonian.dat\n");
    printf("- ks_modulation.dat\n");
    
    // Clean up memory
    for (int i = 0; i < n; i++) {
        free(J[i]);
        free(delphi[i]);
    }
    free(J);
    free(delphi);
    free(t);
    free(Ks);
    free(ham);
    free(possible_stable_sols);
    free(final_phases);
    free(group1);
    free(group2);
    free(fixed_oscillators);
    free(fixed_phases);
    
    return 0;
}
