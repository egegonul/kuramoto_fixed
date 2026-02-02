#!/bin/bash

# Automation script to run simulations for all circuits with different fixed I/O configurations
# This script generates histogram images for each configuration

SCRIPT_DIR=$(dirname "$0")
OUTPUT_BASE_DIR="automated_results"
IMAGES_DIR="histogram_pdfs"
NUM_ITERATIONS=100

# Simulator selection: "" for default (GPU), "--cpu" for CPU, "--gpu" for GPU
# Change this to "--cpu" if you don't have CUDA support
SIMULATOR_FLAG=""

# Create base output directory and images directory
mkdir -p $OUTPUT_BASE_DIR
mkdir -p $IMAGES_DIR

echo "=========================================="
echo "Starting Automated Circuit Simulations"
echo "=========================================="
echo ""

# ============================================
# NAND GATE (inputs: A, B; output: G1)
# Fix input combinations (AB = 00, 01, 10, 11) and outputs
# ============================================
echo "=== NAND Gate ==="
CIRCUIT="nand.bench"

# Inputs A=0, B=0
echo "Running: NAND with A=0, B=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/nand_AB_00"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:0 B:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/nand_AB_00.pdf
cp $RESULT_DIR/nand_AB_00.pdf $IMAGES_DIR/

# Inputs A=0, B=1
echo "Running: NAND with A=0, B=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/nand_AB_01"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:0 B:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/nand_AB_01.pdf
cp $RESULT_DIR/nand_AB_01.pdf $IMAGES_DIR/

# Inputs A=1, B=0
echo "Running: NAND with A=1, B=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/nand_AB_10"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:1 B:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/nand_AB_10.pdf
cp $RESULT_DIR/nand_AB_10.pdf $IMAGES_DIR/

# Inputs A=1, B=1
echo "Running: NAND with A=1, B=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/nand_AB_11"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:1 B:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/nand_AB_11.pdf
cp $RESULT_DIR/nand_AB_11.pdf $IMAGES_DIR/

# Output G1 fixed to 0
echo "Running: NAND with G1=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/nand_G1_0"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix G1:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/nand_G1_0.pdf
cp $RESULT_DIR/nand_G1_0.pdf $IMAGES_DIR/

# Output G1 fixed to 1
echo "Running: NAND with G1=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/nand_G1_1"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix G1:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/nand_G1_1.pdf
cp $RESULT_DIR/nand_G1_1.pdf $IMAGES_DIR/

echo ""

# ============================================
# HALF ADDER (inputs: A, B; outputs: SUM, CARRY)
# Fix some input combinations and outputs
# ============================================
echo "=== Half Adder (HA) ==="
CIRCUIT="ha.bench"

# Inputs A=0, B=0
echo "Running: HA with A=0, B=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/ha_AB_00"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:0 B:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/ha_AB_00.pdf
cp $RESULT_DIR/ha_AB_00.pdf $IMAGES_DIR/

# Inputs A=1, B=1
echo "Running: HA with A=1, B=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/ha_AB_11"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:1 B:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/ha_AB_11.pdf
cp $RESULT_DIR/ha_AB_11.pdf $IMAGES_DIR/

# Outputs SUM=0, CARRY=0
echo "Running: HA with SUM=0, CARRY=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/ha_SC_00"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:0 CARRY:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/ha_SC_00.pdf
cp $RESULT_DIR/ha_SC_00.pdf $IMAGES_DIR/

# Outputs SUM=0, CARRY=1
echo "Running: HA with SUM=0, CARRY=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/ha_SC_01"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:0 CARRY:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/ha_SC_01.pdf
cp $RESULT_DIR/ha_SC_01.pdf $IMAGES_DIR/

# Outputs SUM=1, CARRY=0
echo "Running: HA with SUM=1, CARRY=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/ha_SC_10"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:1 CARRY:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/ha_SC_10.pdf
cp $RESULT_DIR/ha_SC_10.pdf $IMAGES_DIR/

# Outputs SUM=1, CARRY=1
echo "Running: HA with SUM=1, CARRY=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/ha_SC_11"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:1 CARRY:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/ha_SC_11.pdf
cp $RESULT_DIR/ha_SC_11.pdf $IMAGES_DIR/

echo ""

# ============================================
# FULL ADDER (inputs: A, B, CI; outputs: SUM, CO)
# Fix some input combinations and outputs
# ============================================
echo "=== Full Adder (FA) ==="
CIRCUIT="fa.bench"

# Inputs A=0, B=0, CI=0
echo "Running: FA with A=0, B=0, CI=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_ABC_000"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:0 B:0 CI:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_ABC_000.pdf
cp $RESULT_DIR/fa_ABC_000.pdf $IMAGES_DIR/

# Inputs A=1, B=1, CI=1
echo "Running: FA with A=1, B=1, CI=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_ABC_111"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix A:1 B:1 CI:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_ABC_111.pdf
cp $RESULT_DIR/fa_ABC_111.pdf $IMAGES_DIR/

# Outputs SUM=0, CO=0
echo "Running: FA with SUM=0, CO=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_SC_00"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:0 CO:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_SC_00.pdf
cp $RESULT_DIR/fa_SC_00.pdf $IMAGES_DIR/

# Outputs SUM=0, CO=1
echo "Running: FA with SUM=0, CO=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_SC_01"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:0 CO:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_SC_01.pdf
cp $RESULT_DIR/fa_SC_01.pdf $IMAGES_DIR/

# Outputs SUM=1, CO=0
echo "Running: FA with SUM=1, CO=0"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_SC_10"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:1 CO:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_SC_10.pdf
cp $RESULT_DIR/fa_SC_10.pdf $IMAGES_DIR/

# Outputs SUM=1, CO=1
echo "Running: FA with SUM=1, CO=1"
RESULT_DIR="${OUTPUT_BASE_DIR}/fa_SC_11"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix SUM:1 CO:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/fa_SC_11.pdf
cp $RESULT_DIR/fa_SC_11.pdf $IMAGES_DIR/

echo ""

# ============================================
# 4-BIT ADDER (inputs: A0-A3, B0-B3; outputs: S0-S3, CO3)
# Fix all outputs together (selected patterns)
# ============================================
echo "=== 4-bit Adder ==="
CIRCUIT="adder4.bench"

# All outputs = 00000
echo "Running: Adder4 with outputs = 00000"
RESULT_DIR="${OUTPUT_BASE_DIR}/adder4_out_00000"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix S0:0 S1:0 S2:0 S3:0 CO3:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/adder4_out_00000.pdf
cp $RESULT_DIR/adder4_out_00000.pdf $IMAGES_DIR/

# All outputs = 00001
echo "Running: Adder4 with outputs = 00001"
RESULT_DIR="${OUTPUT_BASE_DIR}/adder4_out_00001"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix S0:1 S1:0 S2:0 S3:0 CO3:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/adder4_out_00001.pdf
cp $RESULT_DIR/adder4_out_00001.pdf $IMAGES_DIR/

# All outputs = 01010
echo "Running: Adder4 with outputs = 01010"
RESULT_DIR="${OUTPUT_BASE_DIR}/adder4_out_01010"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix S0:0 S1:1 S2:0 S3:1 CO3:0 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/adder4_out_01010.pdf
cp $RESULT_DIR/adder4_out_01010.pdf $IMAGES_DIR/

# All outputs = 11111
echo "Running: Adder4 with outputs = 11111"
RESULT_DIR="${OUTPUT_BASE_DIR}/adder4_out_11111"
mkdir -p $RESULT_DIR
./run.sh $CIRCUIT $SIMULATOR_FLAG --fix S0:1 S1:1 S2:1 S3:1 CO3:1 --iterations $NUM_ITERATIONS
mv simulation_results/* $RESULT_DIR/
mv $RESULT_DIR/clamped_to_free_histogram.pdf $RESULT_DIR/adder4_out_11111.pdf
cp $RESULT_DIR/adder4_out_11111.pdf $IMAGES_DIR/

echo ""
echo "=========================================="
echo "All simulations completed!"
echo "=========================================="
echo ""
echo "Results locations:"
echo "  - Full results: $OUTPUT_BASE_DIR"
echo "  - All histogram images: $IMAGES_DIR"
echo ""
echo "Summary of generated images:"
echo "  NAND: 6 images (inputs AB=00/01/10/11, output G1=0/1)"
echo "  HA: 6 images (inputs AB=00/11, outputs SUM,CARRY=00/01/10/11)"
echo "  FA: 6 images (inputs ABC=000/111, outputs SUM,CO=00/01/10/11)"
echo "  Adder4: 4 images (outputs S0-S3,CO3=00000/00001/01010/11111)"
echo "  Total: 22 images"
echo ""
echo "All histogram PDFs have been saved to: $IMAGES_DIR/"
echo ""

