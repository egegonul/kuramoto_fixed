#!/bin/bash

# Complete Full Adder Analysis Script
# This script runs all possible input and output combinations for the full adder

SCRIPT_DIR=$(dirname "$0")
OUTPUT_BASE_DIR="fa_complete_results"
IMAGES_DIR="fa_complete_pdfs"
NUM_ITERATIONS=100
CIRCUIT="fa.bench"

# Simulator selection: "" for default (GPU), "--cpu" for CPU, "--gpu" for GPU
# Change this to "--cpu" if you don't have CUDA support
SIMULATOR_FLAG=""

# Create base output directory and images directory
mkdir -p $OUTPUT_BASE_DIR
mkdir -p $IMAGES_DIR

echo "=========================================="
echo "Full Adder Complete Analysis"
echo "=========================================="
echo ""
echo "Running all input and output combinations"
echo "Circuit: $CIRCUIT"
echo "Iterations per configuration: $NUM_ITERATIONS"
echo ""

# ============================================
# PART 1: Fix all input combinations (2^3 = 8)
# ============================================
echo "=== PART 1: Fixed Input Combinations ==="
echo ""

# Inputs A=0, B=0, CI=0
echo "Running: FA with A=0, B=0, CI=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_in_000"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:0 B:0 CI:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_in_000.pdf
cp $RESULT_DIR/fa_in_000.pdf $IMAGES_DIR/

# Inputs A=0, B=0, CI=1
echo "Running: FA with A=0, B=0, CI=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_in_001"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:0 B:0 CI:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_in_001.pdf
cp $RESULT_DIR/fa_in_001.pdf $IMAGES_DIR/

# Inputs A=0, B=1, CI=0
echo "Running: FA with A=0, B=1, CI=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_in_010"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:0 B:1 CI:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_in_010.pdf
cp $RESULT_DIR/fa_in_010.pdf $IMAGES_DIR/

# Inputs A=0, B=1, CI=1
echo "Running: FA with A=0, B=1, CI=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_in_011"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:0 B:1 CI:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_in_011.pdf
cp $RESULT_DIR/fa_in_011.pdf $IMAGES_DIR/

# Inputs A=1, B=0, CI=0
echo "Running: FA with A=1, B=0, CI=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_in_100"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:1 B:0 CI:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_in_100.pdf
cp $RESULT_DIR/fa_in_100.pdf $IMAGES_DIR/

# Inputs A=1, B=0, CI=1
echo "Running: FA with A=1, B=0, CI=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_in_101"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:1 B:0 CI:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_in_101.pdf
cp $RESULT_DIR/fa_in_101.pdf $IMAGES_DIR/

# Inputs A=1, B=1, CI=0
echo "Running: FA with A=1, B=1, CI=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_in_110"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:1 B:1 CI:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_in_110.pdf
cp $RESULT_DIR/fa_in_110.pdf $IMAGES_DIR/

# Inputs A=1, B=1, CI=1
echo "Running: FA with A=1, B=1, CI=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_in_111"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:1 B:1 CI:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_in_111.pdf
cp $RESULT_DIR/fa_in_111.pdf $IMAGES_DIR/

echo ""
echo "Part 1 complete: 8 input combinations"
echo ""

# ============================================
# PART 2: Fix all output combinations (2^2 = 4)
# ============================================
echo "=== PART 2: Fixed Output Combinations ==="
echo ""

# Outputs SUM=0, CO=0
echo "Running: FA with SUM=0, CO=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_out_00"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:0 CO:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_out_00.pdf
cp $RESULT_DIR/fa_out_00.pdf $IMAGES_DIR/

# Outputs SUM=0, CO=1
echo "Running: FA with SUM=0, CO=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_out_01"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:0 CO:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_out_01.pdf
cp $RESULT_DIR/fa_out_01.pdf $IMAGES_DIR/

# Outputs SUM=1, CO=0
echo "Running: FA with SUM=1, CO=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_out_10"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:1 CO:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_out_10.pdf
cp $RESULT_DIR/fa_out_10.pdf $IMAGES_DIR/

# Outputs SUM=1, CO=1
echo "Running: FA with SUM=1, CO=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_out_11"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:1 CO:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_out_11.pdf
cp $RESULT_DIR/fa_out_11.pdf $IMAGES_DIR/

echo ""
echo "Part 2 complete: 4 output combinations"
echo ""

# ============================================
# Summary
# ============================================
echo "=========================================="
echo "Full Adder Analysis Complete!"
echo "=========================================="
echo ""
echo "Results locations:"
echo "  - Full results: $OUTPUT_BASE_DIR"
echo "  - All histogram PDFs: $IMAGES_DIR"
echo ""
echo "Summary of generated images:"
echo "  Part 1 - Input combinations: 8 images (ABC=000 to 111)"
echo "  Part 2 - Output combinations: 4 images (SUM,CO=00,01,10,11)"
echo "  Total: 12 images"
echo ""
echo "Truth table verification (forward computation):"
echo "  ABC=000 → SUM=0, CO=0"
echo "  ABC=001 → SUM=1, CO=0"
echo "  ABC=010 → SUM=1, CO=0"
echo "  ABC=011 → SUM=0, CO=1"
echo "  ABC=100 → SUM=1, CO=0"
echo "  ABC=101 → SUM=0, CO=1"
echo "  ABC=110 → SUM=0, CO=1"
echo "  ABC=111 → SUM=1, CO=1"
echo ""
echo "Reverse computation analysis (output → inputs):"
echo "  SUM=0, CO=0 → ABC=000 (1 solution)"
echo "  SUM=0, CO=1 → ABC=011, 101, 110 (3 solutions)"
echo "  SUM=1, CO=0 → ABC=001, 010, 100 (3 solutions)"
echo "  SUM=1, CO=1 → ABC=111 (1 solution)"
echo ""
echo "All histogram PDFs have been saved to: $IMAGES_DIR/"
echo ""

