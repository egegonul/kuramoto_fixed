#!/usr/bin/env python3
import os
import re
import sys
import numpy as np
import matplotlib.pyplot as plt
from collections import defaultdict, Counter
from itertools import product

def parse_simulation_output(file_path):
    """Parse a simulation output file to extract node clusters."""
    with open(file_path, 'r') as f:
        content = f.read()
    
    # Extract nodes in each cluster
    cluster1_match = re.search(r"Cluster center 0.250 cycles \(90.0°\): Nodes (.*)", content)
    cluster2_match = re.search(r"Cluster center 0.750 cycles \(270.0°\): Nodes (.*)", content)
    
    if cluster1_match and cluster2_match:
        cluster1_nodes = [int(node) for node in cluster1_match.group(1).strip().split()]
        cluster2_nodes = [int(node) for node in cluster2_match.group(1).strip().split()]
        return cluster1_nodes, cluster2_nodes
    else:
        return [], []

def read_node_mapping(file_path):
    """Read node mapping file to get node information."""
    node_types = {}
    node_info = {}
    node_ids = {}
    
    with open(file_path, 'r') as f:
        current_section = None
        
        for line in f:
            line = line.strip()
            
            if not line or line.startswith('#'):
                continue
            
            if line.startswith('##'):
                section_name = line.replace('##', '').strip()
                if 'INPUT' in section_name:
                    current_section = "INPUT"
                elif 'OUTPUT' in section_name:
                    current_section = "OUTPUT"
                elif 'INTERNAL' in section_name:
                    current_section = "INTERNAL"
                elif 'FIXED' in section_name:
                    current_section = "FIXED"
                continue
            
            if 'Node' in line and ':' in line:
                parts = line.split(':')
                node_id = int(parts[0].replace('Node', '').strip())
                name_part = parts[1].strip()
                
                if '(' in name_part:
                    name = name_part.split('(')[0].strip()
                    node_type = name_part.split('(')[1].replace(')', '').strip()
                else:
                    name = name_part
                    node_type = current_section if current_section else "UNKNOWN"
                
                node_types[node_id] = node_type
                node_info[node_id] = name
                node_ids[name] = node_id
    
    return node_types, node_info, node_ids

def get_node_value(node_id, cluster1_nodes, cluster2_nodes):
    """Determine if a node is in cluster 1 (TRUE/1) or cluster 2 (FALSE/0)."""
    if node_id in cluster1_nodes:
        return 1  # TRUE (90°)
    elif node_id in cluster2_nodes:
        return 0  # FALSE (270°)
    else:
        return None

def read_fixed_oscillators(file_path):
    """Read the fixed_oscillators.txt to determine which nodes are clamped."""
    clamped_nodes = set()
    try:
        with open(file_path, 'r') as f:
            lines = f.readlines()
            num_fixed = int(lines[0].strip())
            for i in range(1, num_fixed + 1):
                if i < len(lines):
                    parts = lines[i].strip().split()
                    if len(parts) >= 2:
                        node_id = int(parts[0])
                        clamped_nodes.add(node_id)
    except:
        pass
    return clamped_nodes

def analyze_circuit_results(results_dir, num_iterations):
    """Analyze simulation results for reversible logic circuit."""
    # Read node mapping
    node_types, node_info, node_ids = read_node_mapping(os.path.join(results_dir, "node_mapping.txt"))
    
    # Read which nodes are clamped (fixed)
    clamped_node_ids = read_fixed_oscillators(os.path.join(results_dir, "fixed_oscillators.txt"))
    
    # Identify input and output nodes
    input_nodes = {node_id: name for node_id, name in node_info.items() if node_types.get(node_id) == "INPUT"}
    output_nodes = {node_id: name for node_id, name in node_info.items() if node_types.get(node_id) == "OUTPUT"}
    
    # Determine which are clamped and which are free
    clamped_inputs = {node_id: name for node_id, name in input_nodes.items() if node_id in clamped_node_ids}
    free_inputs = {node_id: name for node_id, name in input_nodes.items() if node_id not in clamped_node_ids}
    
    clamped_outputs = {node_id: name for node_id, name in output_nodes.items() if node_id in clamped_node_ids}
    free_outputs = {node_id: name for node_id, name in output_nodes.items() if node_id not in clamped_node_ids}
    
    # Combine to get all clamped and all free nodes
    all_clamped = {**clamped_inputs, **clamped_outputs}
    all_free = {**free_inputs, **free_outputs}
    
    # Sort for consistent ordering
    sorted_clamped = sorted(all_clamped.items(), key=lambda x: x[1])
    sorted_free = sorted(all_free.items(), key=lambda x: x[1])
    
    print(f"\n=== Circuit Configuration ===")
    print(f"Total inputs: {len(input_nodes)} ({', '.join([name for _, name in sorted(input_nodes.items(), key=lambda x: x[1])])})")
    print(f"Total outputs: {len(output_nodes)} ({', '.join([name for _, name in sorted(output_nodes.items(), key=lambda x: x[1])])})")
    print(f"\nClamped (FIXED) nodes: {len(all_clamped)}")
    for node_id, name in sorted_clamped:
        node_type = "INPUT" if node_id in input_nodes else "OUTPUT"
        print(f"  - {name} (Node {node_id}, {node_type})")
    print(f"\nFree nodes: {len(all_free)}")
    for node_id, name in sorted_free:
        node_type = "INPUT" if node_id in input_nodes else "OUTPUT"
        print(f"  - {name} (Node {node_id}, {node_type})")
    print(f"\nTotal iterations to analyze: {num_iterations}\n")
    
    # Collect results from all iterations
    all_results = []
    for i in range(1, num_iterations + 1):
        output_file = os.path.join(results_dir, f"simulation_output_{i}.txt")
        if os.path.exists(output_file):
            cluster1_nodes, cluster2_nodes = parse_simulation_output(output_file)
            if cluster1_nodes or cluster2_nodes:
                all_results.append((i, cluster1_nodes, cluster2_nodes))
    
    print(f"Successfully parsed {len(all_results)} simulation outputs\n")
    
    # Track clamped -> free mappings
    clamped_to_free = Counter()
    
    for iteration, cluster1_nodes, cluster2_nodes in all_results:
        # Get clamped values (X-axis)
        clamped_values = []
        for node_id, name in sorted_clamped:
            value = get_node_value(node_id, cluster1_nodes, cluster2_nodes)
            if value is not None:
                clamped_values.append(value)
        
        # Get free values (Y-axis / output)
        free_values = []
        for node_id, name in sorted_free:
            value = get_node_value(node_id, cluster1_nodes, cluster2_nodes)
            if value is not None:
                free_values.append(value)
        
        # Create mapping
        if len(clamped_values) == len(sorted_clamped) and len(free_values) == len(sorted_free):
            clamped_key = ''.join(str(v) for v in clamped_values)
            free_key = ''.join(str(v) for v in free_values)
            clamped_to_free[(clamped_key, free_key)] += 1
    
    # Print results
    print("=== Results: Clamped → Free Values ===")
    
    # Group by clamped value
    grouped = defaultdict(list)
    for (clamped_key, free_key), count in clamped_to_free.items():
        grouped[clamped_key].append((free_key, count))
    
    for clamped_key in sorted(grouped.keys()):
        clamped_desc = ', '.join(f"{name}={clamped_key[i]}" for i, (_, name) in enumerate(sorted_clamped))
        print(f"\nWhen CLAMPED values = {clamped_key} ({clamped_desc}):")
        
        free_results = grouped[clamped_key]
        total = sum(count for _, count in free_results)
        
        for free_key, count in sorted(free_results, key=lambda x: -x[1]):
            free_desc = ', '.join(f"{name}={free_key[i]}" for i, (_, name) in enumerate(sorted_free))
            percentage = (count / total * 100) if total > 0 else 0
            print(f"  → FREE values = {free_key} ({free_desc}): {count} times ({percentage:.1f}%)")
    
    # Create visualization
    create_histogram(clamped_to_free, sorted_clamped, sorted_free, results_dir)

def create_histogram(clamped_to_free, sorted_clamped, sorted_free, results_dir):
    """Create histogram with clamped values on X-axis and free values distribution."""
    
    # Get unique clamped and free combinations
    unique_clamped = sorted(set(clamped for clamped, _ in clamped_to_free.keys()))
    unique_free = sorted(set(free for _, free in clamped_to_free.keys()))
    
    # Determine figure size based on number of combinations
    fig_width = max(16, len(unique_free) * 2.5)
    fig, ax = plt.subplots(figsize=(fig_width, 10))
    
    # Create separated bins for each free value combination
    # Use wider spacing between groups
    group_width = 1.2  # Space allocated per bar plus gap
    x_positions = np.arange(len(unique_free)) * group_width
    bar_width = 0.5  # Width of each bar
    
    # Get counts for each free value
    counts = []
    for free_val in unique_free:
        # For simplicity, assume single clamped value (or sum across all clamped values)
        count = sum(clamped_to_free.get((clamped_val, free_val), 0) for clamped_val in unique_clamped)
        counts.append(count)
    
    # Color each bar differently
    colors = plt.cm.Set3(np.linspace(0, 1, len(unique_free)))
    
    # Plot bars
    bars = ax.bar(x_positions, counts, bar_width, 
                 color=colors, edgecolor='black', alpha=0.8, linewidth=2)
    
    # Add count labels on bars
    for bar in bars:
        height = bar.get_height()
        if height > 0:
            ax.text(bar.get_x() + bar.get_width()/2., height,
                   f'{int(height)}',
                   ha='center', va='bottom', fontsize=16, fontweight='bold')
    
    # Create detailed labels for X-axis with free values
    x_labels = []
    for free_val in unique_free:
        label_parts = [f"{name}={free_val[i]}" for i, (_, name) in enumerate(sorted_free)]
        x_labels.append(free_val + '\n' + '\n'.join(label_parts))
    
    # Set labels and title with larger fonts
    ax.set_xlabel('Free Values', fontsize=22, fontweight='bold')
    ax.set_ylabel('Frequency', fontsize=22, fontweight='bold')
    
    free_names = ', '.join([name for _, name in sorted_free])
    ax.set_title(f'Reversible NAND Gate Simulation (100 Runs) \nFree Values: {free_names}', 
                fontsize=24, fontweight='bold', pad=20)
    
    ax.set_xticks(x_positions)
    ax.set_xticklabels(x_labels, fontsize=18, fontweight='bold')
    
    # Add clamped value info as text on the plot
    clamped_names = ', '.join([name for _, name in sorted_clamped])
    clamped_vals = ', '.join([f"{name}={unique_clamped[0][i]}" for i, (_, name) in enumerate(sorted_clamped)])
    clamped_text = f"Clamped (Fixed): {clamped_vals}"
    
    # Place text in upper right corner
    ax.text(0.98, 0.97, clamped_text, 
           transform=ax.transAxes,
           fontsize=18, fontweight='bold',
           verticalalignment='top', horizontalalignment='right',
           bbox=dict(boxstyle='round', facecolor='wheat', alpha=0.8, 
                    edgecolor='black', linewidth=2))
    
    # Increase tick label sizes
    ax.tick_params(axis='both', which='major', labelsize=18, width=2, length=8)
    ax.tick_params(axis='both', which='minor', labelsize=16, width=1.5, length=6)
    
    # Make spines (borders) thicker
    for spine in ax.spines.values():
        spine.set_linewidth(2.5)
    
    ax.grid(axis='y', alpha=0.3, linewidth=1.5)
    
    # Set x-axis limits to add some padding
    ax.set_xlim(-0.5, len(unique_free) * group_width - 0.5)
    
    plt.tight_layout()
    
    # Save figure as PDF
    output_path = os.path.join(results_dir, 'clamped_to_free_histogram.pdf')
    plt.savefig(output_path, format='pdf', bbox_inches='tight')
    print(f"\n=== Histogram saved to {output_path} ===\n")
    
    plt.close()

def main():
    if len(sys.argv) < 3:
        print("Usage: python hist.py <results_directory> <num_iterations>")
        sys.exit(1)
    
    results_dir = sys.argv[1]
    try:
        num_iterations = int(sys.argv[2])
    except ValueError:
        print(f"Error: Number of iterations '{sys.argv[2]}' is not a valid integer")
        sys.exit(1)
    
    print("="*70)
    print("REVERSIBLE LOGIC CIRCUIT SIMULATION ANALYSIS")
    print("="*70)
    
    analyze_circuit_results(results_dir, num_iterations)

if __name__ == "__main__":
    main()
