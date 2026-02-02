#!/bin/bash

# Set default values
FIXED_NODES=""
NUM_ITERATIONS=100  # Default to 100 iterations
USE_CPU=0           # Default to GPU (CUDA) version

# Function to display usage
usage() {
    echo "Usage: $0 <bench_file> [options]"
    echo "Options:"
    echo "  --fix signal1:value1 signal2:value2 ...  Fix specific signals to values (true/1/t or false/0/f)"
    echo "  --iterations N                         Number of simulation iterations to run (default: 100)"
    echo "  --cpu                                  Use CPU version instead of GPU (CUDA)"
    echo "  --gpu                                  Use GPU (CUDA) version (default)"
    echo "  --help                                 Display this help message"
    exit 1
}

# Parse command line arguments
PARAMS=""
while (( "$#" )); do
    case "$1" in
        --fix)
            shift
            while [[ $# -gt 0 && ! $1 =~ ^-- ]]; do
                FIXED_NODES="$FIXED_NODES $1"
                shift
            done
            ;;
        --iterations)
            shift
            NUM_ITERATIONS=$1
            shift
            ;;
        --cpu)
            USE_CPU=1
            shift
            ;;
        --gpu)
            USE_CPU=0
            shift
            ;;
        --help)
            usage
            ;;
        -*|--*=)
            echo "Error: Unsupported option $1" >&2
            usage
            ;;
        *)
            PARAMS="$PARAMS $1"
            shift
            ;;
    esac
done
eval set -- "$PARAMS"

# Check if the bench file is provided
if [ $# -lt 1 ]; then
    usage
fi

BENCH_FILE=$1
SCRIPT_DIR=$(dirname "$0")
RESULTS_DIR="simulation_results"

# Create results directory
mkdir -p $RESULTS_DIR

# Convert bench to rudy (suppress output)
if [ -n "$FIXED_NODES" ]; then
    python ${SCRIPT_DIR}/bench_to_rudy.py ${BENCH_FILE} --fix $FIXED_NODES > /dev/null
else
    python ${SCRIPT_DIR}/bench_to_rudy.py ${BENCH_FILE} > /dev/null
fi

if [ $? -ne 0 ]; then
    echo "Error: Failed to convert bench file to Rudy format."
    exit 1
fi

# Keep a copy of the original node mapping
cp node_mapping.txt $RESULTS_DIR/node_mapping.txt
cp rudy.txt $RESULTS_DIR/rudy.txt
cp fixed_oscillators.txt $RESULTS_DIR/fixed_oscillators.txt

# Determine which simulator to use and compile if necessary
if [ $USE_CPU -eq 1 ]; then
    SIMULATOR="./kuramoto"
    SIMULATOR_NAME="CPU"
    # Compile CPU version if not present or if source is newer
    if [ ! -f "$SIMULATOR" ] || [ "kuramoto.c" -nt "$SIMULATOR" ]; then
        echo "Compiling CPU simulator..."
        gcc -O3 -o kuramoto kuramoto.c -lm
        if [ $? -ne 0 ]; then
            echo "Error: Failed to compile CPU simulator."
            exit 1
        fi
    fi
else
    SIMULATOR="./kuramoto_cuda"
    SIMULATOR_NAME="GPU (CUDA)"
    # Compile CUDA version if not present or if source is newer
    if [ ! -f "$SIMULATOR" ] || [ "kuramoto_cuda_compat.cu" -nt "$SIMULATOR" ]; then
        echo "Compiling CUDA simulator..."
        nvcc -O3 -o kuramoto_cuda kuramoto_cuda_compat.cu -lcurand
        if [ $? -ne 0 ]; then
            echo "Error: Failed to compile CUDA simulator. Falling back to CPU version..."
            SIMULATOR="./kuramoto"
            SIMULATOR_NAME="CPU (fallback)"
            USE_CPU=1
            if [ ! -f "$SIMULATOR" ] || [ "kuramoto.c" -nt "$SIMULATOR" ]; then
                gcc -O3 -o kuramoto kuramoto.c -lm
                if [ $? -ne 0 ]; then
                    echo "Error: Failed to compile CPU simulator."
                    exit 1
                fi
            fi
        fi
    fi
fi

echo "Using $SIMULATOR_NAME simulator"

# Run multiple iterations of the simulation
for i in $(seq 1 $NUM_ITERATIONS); do
    # Run the simulation (suppress output)
    SIMULATION_OUTPUT="$RESULTS_DIR/simulation_output_$i.txt"
    $SIMULATOR > $SIMULATION_OUTPUT
    
    if [ $? -ne 0 ]; then
        echo "Error: Ising simulation failed on iteration $i."
        exit 1
    fi
    
    # Copy the data files for this iteration
    cp phase_evolution.dat $RESULTS_DIR/phase_evolution_$i.dat
    cp hamiltonian.dat $RESULTS_DIR/hamiltonian_$i.dat
    cp ks_modulation.dat $RESULTS_DIR/ks_modulation_$i.dat
done

# Analyze and present simulation results
python ${SCRIPT_DIR}/hist.py $RESULTS_DIR $NUM_ITERATIONS
