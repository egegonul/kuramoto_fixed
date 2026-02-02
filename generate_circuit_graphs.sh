#!/bin/bash

# Script to generate circuit graph visualizations for all circuits

SCRIPT_DIR=$(dirname "$0")
OUTPUT_DIR="circuit_graphs"

# Create output directory
mkdir -p $OUTPUT_DIR

echo "=========================================="
echo "Generating Circuit Graph Visualizations"
echo "=========================================="
echo ""

# Function to generate graph for a circuit
generate_graph() {
    local bench_file=$1
    local circuit_name=$2
    
    echo "Processing: $circuit_name"
    
    # Convert bench to rudy (without fixing any nodes)
    python ${SCRIPT_DIR}/bench_to_rudy.py ${bench_file} > /dev/null 2>&1
    
    if [ $? -ne 0 ]; then
        echo "  Error: Failed to convert $bench_file"
        return 1
    fi
    
    # Generate graph visualization
    python ${SCRIPT_DIR}/visualize_graph.py rudy.txt node_mapping.txt ${OUTPUT_DIR}/${circuit_name}_graph.pdf > /dev/null 2>&1
    
    if [ $? -eq 0 ]; then
        echo "  ✓ Generated: ${OUTPUT_DIR}/${circuit_name}_graph.pdf"
    else
        echo "  ✗ Failed to generate graph for $circuit_name"
        return 1
    fi
}

# Generate graphs for each circuit
generate_graph "nand.bench" "nand"
generate_graph "ha.bench" "ha"
generate_graph "fa.bench" "fa"
generate_graph "adder4.bench" "adder4"

echo ""
echo "=========================================="
echo "Graph Generation Complete!"
echo "=========================================="
echo ""
echo "Generated graphs in: $OUTPUT_DIR/"
echo "  - nand_graph.pdf"
echo "  - ha_graph.pdf"
echo "  - fa_graph.pdf"
echo "  - adder4_graph.pdf"
echo ""

