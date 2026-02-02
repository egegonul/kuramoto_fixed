#!/bin/bash

# Script to run all clamping combinations for a circuit
# Usage: ./run_all_combinations.sh <bench_file> [num_iterations] [--cpu|--gpu]

set -e  # Exit on error

# Check arguments
if [ $# -lt 1 ]; then
    echo "Usage: $0 <bench_file> [num_iterations] [--cpu|--gpu]"
    echo ""
    echo "Example:"
    echo "  $0 fa.bench 100"
    echo "  $0 fa.bench 100 --cpu    # Use CPU version"
    echo "  $0 fa.bench 100 --gpu    # Use GPU/CUDA version (default)"
    echo ""
    echo "This script will:"
    echo "  1. Parse the circuit to find all inputs and outputs"
    echo "  2. Generate all possible clamping combinations"
    echo "  3. Run simulations for each combination"
    echo "  4. Save histograms in organized folders"
    exit 1
fi

BENCH_FILE=$1
NUM_ITERATIONS=${2:-100}  # Default to 100 iterations
SCRIPT_DIR=$(dirname "$0")

# Simulator selection: "" for default (GPU), "--cpu" for CPU, "--gpu" for GPU
SIMULATOR_FLAG=""
if [ "$3" == "--cpu" ]; then
    SIMULATOR_FLAG="--cpu"
elif [ "$3" == "--gpu" ]; then
    SIMULATOR_FLAG="--gpu"
fi

# Extract circuit name from bench file
CIRCUIT_NAME=$(basename "$BENCH_FILE" .bench)
OUTPUT_BASE_DIR="results_${CIRCUIT_NAME}"

echo "========================================================================"
echo "RUNNING ALL CLAMPING COMBINATIONS FOR ${CIRCUIT_NAME}"
echo "========================================================================"
echo ""
echo "Bench file: $BENCH_FILE"
echo "Iterations per combination: $NUM_ITERATIONS"
echo "Output directory: $OUTPUT_BASE_DIR"
echo ""

# Create output directory
mkdir -p "$OUTPUT_BASE_DIR"

# Parse inputs and outputs from bench file
echo "Parsing circuit..."
INPUTS=()
OUTPUTS=()

while IFS= read -r line; do
    # Remove leading/trailing whitespace
    line=$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    
    # Skip empty lines and comments
    if [[ -z "$line" || "$line" =~ ^# ]]; then
        continue
    fi
    
    # Parse INPUT lines
    if [[ "$line" =~ ^INPUT ]]; then
        input_name=$(echo "$line" | sed -n 's/^INPUT[[:space:]]*(\([^)]*\))/\1/p')
        if [ -n "$input_name" ]; then
            INPUTS+=("$input_name")
        fi
    fi
    
    # Parse OUTPUT lines
    if [[ "$line" =~ ^OUTPUT ]]; then
        output_name=$(echo "$line" | sed -n 's/^OUTPUT[[:space:]]*(\([^)]*\))/\1/p')
        if [ -n "$output_name" ]; then
            OUTPUTS+=("$output_name")
        fi
    fi
done < "$BENCH_FILE"

echo "Found ${#INPUTS[@]} inputs: ${INPUTS[*]}"
echo "Found ${#OUTPUTS[@]} outputs: ${OUTPUTS[*]}"
echo ""

# Function to generate all binary combinations for a given length
generate_combinations() {
    local n=$1
    local combinations=()
    for ((i=0; i<$((2**n)); i++)); do
        binary=$(printf "%0${n}b" $i)
        combinations+=("$binary")
    done
    echo "${combinations[@]}"
}

# Generate all input combinations
INPUT_COMBINATIONS=($(generate_combinations ${#INPUTS[@]}))
echo "Total input combinations: ${#INPUT_COMBINATIONS[@]}"

# Generate all output combinations
OUTPUT_COMBINATIONS=($(generate_combinations ${#OUTPUTS[@]}))
echo "Total output combinations: ${#OUTPUT_COMBINATIONS[@]}"

echo ""
echo "========================================================================"
echo "STARTING SIMULATIONS"
echo "========================================================================"
echo ""

total_runs=$((${#INPUT_COMBINATIONS[@]} + ${#OUTPUT_COMBINATIONS[@]}))
current_run=0

# Run all input clamping combinations (forward mode)
echo "=== FORWARD MODE (Clamping Inputs) ==="
echo ""

for combo in "${INPUT_COMBINATIONS[@]}"; do
    ((current_run++))
    
    # Build fix string
    fix_args=""
    for ((i=0; i<${#INPUTS[@]}; i++)); do
        bit=${combo:$i:1}
        fix_args+="${INPUTS[$i]}:$bit "
    done
    
    # Create descriptive name
    combo_name="inputs_${combo}"
    combo_dir="${OUTPUT_BASE_DIR}/forward/${combo_name}"
    mkdir -p "$combo_dir"
    
    echo "[$current_run/$total_runs] Running: Inputs = $combo"
    echo "  Clamping: $fix_args"
    
    # Run simulation
    ./run.sh "$BENCH_FILE" $SIMULATOR_FLAG --fix $fix_args --iterations "$NUM_ITERATIONS" > "${combo_dir}/run_log.txt" 2>&1
    
    # Move histogram to combo directory
    if [ -f "simulation_results/clamped_to_free_histogram.png" ]; then
        cp "simulation_results/clamped_to_free_histogram.png" "${combo_dir}/histogram.png"
    fi
    
    # Save summary info
    echo "Combination: $combo_name" > "${combo_dir}/info.txt"
    echo "Mode: Forward (Inputs clamped)" >> "${combo_dir}/info.txt"
    echo "Clamped signals: $fix_args" >> "${combo_dir}/info.txt"
    echo "Iterations: $NUM_ITERATIONS" >> "${combo_dir}/info.txt"
    
    echo "  ✓ Saved to ${combo_dir}"
    echo ""
done

echo ""
echo "=== REVERSE MODE (Clamping Outputs) ==="
echo ""

# Run all output clamping combinations (reverse mode)
for combo in "${OUTPUT_COMBINATIONS[@]}"; do
    ((current_run++))
    
    # Build fix string
    fix_args=""
    for ((i=0; i<${#OUTPUTS[@]}; i++)); do
        bit=${combo:$i:1}
        fix_args+="${OUTPUTS[$i]}:$bit "
    done
    
    # Create descriptive name
    combo_name="outputs_${combo}"
    combo_dir="${OUTPUT_BASE_DIR}/reverse/${combo_name}"
    mkdir -p "$combo_dir"
    
    echo "[$current_run/$total_runs] Running: Outputs = $combo"
    echo "  Clamping: $fix_args"
    
    # Run simulation
    ./run.sh "$BENCH_FILE" $SIMULATOR_FLAG --fix $fix_args --iterations "$NUM_ITERATIONS" > "${combo_dir}/run_log.txt" 2>&1
    
    # Move histogram to combo directory
    if [ -f "simulation_results/clamped_to_free_histogram.png" ]; then
        cp "simulation_results/clamped_to_free_histogram.png" "${combo_dir}/histogram.png"
    fi
    
    # Save summary info
    echo "Combination: $combo_name" > "${combo_dir}/info.txt"
    echo "Mode: Reverse (Outputs clamped)" >> "${combo_dir}/info.txt"
    echo "Clamped signals: $fix_args" >> "${combo_dir}/info.txt"
    echo "Iterations: $NUM_ITERATIONS" >> "${combo_dir}/info.txt"
    
    echo "  ✓ Saved to ${combo_dir}"
    echo ""
done

echo ""
echo "========================================================================"
echo "ALL SIMULATIONS COMPLETED"
echo "========================================================================"
echo ""
echo "Summary:"
echo "  Total combinations tested: $total_runs"
echo "  Forward mode (inputs clamped): ${#INPUT_COMBINATIONS[@]}"
echo "  Reverse mode (outputs clamped): ${#OUTPUT_COMBINATIONS[@]}"
echo "  Results saved in: $OUTPUT_BASE_DIR/"
echo ""
echo "Directory structure:"
echo "  $OUTPUT_BASE_DIR/"
echo "    ├── forward/        (input clamping combinations)"
echo "    │   ├── inputs_000/"
echo "    │   ├── inputs_001/"
echo "    │   └── ..."
echo "    └── reverse/        (output clamping combinations)"
echo "        ├── outputs_00/"
echo "        ├── outputs_01/"
echo "        └── ..."
echo ""
echo "Each directory contains:"
echo "  - histogram.png      (visualization)"
echo "  - info.txt          (combination details)"
echo "  - run_log.txt       (simulation output)"
echo ""
echo "Done!"

