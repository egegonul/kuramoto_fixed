#!/usr/bin/env python3
"""
Analyze the energy landscape of an Ising graph by computing
the Hamiltonian for all possible spin configurations.
"""

import sys
import numpy as np
import matplotlib.pyplot as plt
from itertools import product
import os

def read_rudy_file(filename):
    """Read the Ising graph from rudy.txt format."""
    with open(filename, 'r') as f:
        lines = f.readlines()
    
    # First line: number of nodes and edges
    num_nodes, num_edges = map(int, lines[0].strip().split())
    
    # Initialize coupling matrix
    J = np.zeros((num_nodes, num_nodes))
    
    # Read edges
    for i in range(1, len(lines)):
        parts = lines[i].strip().split()
        if len(parts) >= 3:
            u, v, weight = int(parts[0]), int(parts[1]), int(parts[2])
            # Convert to 0-indexed
            J[u-1][v-1] = weight
            J[v-1][u-1] = weight  # Symmetric
    
    return num_nodes, J

def read_fixed_oscillators(filename):
    """Read which nodes are fixed and their values."""
    fixed_nodes = {}  # node_id (0-indexed) -> phase_index
    
    if not os.path.exists(filename):
        return fixed_nodes
    
    try:
        with open(filename, 'r') as f:
            lines = f.readlines()
            num_fixed = int(lines[0].strip())
            for i in range(1, num_fixed + 1):
                if i < len(lines):
                    parts = lines[i].strip().split()
                    if len(parts) >= 2:
                        node_id = int(parts[0]) - 1  # Convert to 0-indexed
                        phase_idx = int(parts[1])
                        fixed_nodes[node_id] = phase_idx
    except Exception as e:
        print(f"Warning: Could not read fixed oscillators: {e}")
    
    return fixed_nodes

def read_node_mapping(filename):
    """Read node names and types."""
    node_info = {}
    node_types = {}
    
    if not os.path.exists(filename):
        return node_info, node_types
    
    with open(filename, 'r') as f:
        for line in f:
            line = line.strip()
            if 'Node' in line and ':' in line:
                parts = line.split(':')
                node_id = int(parts[0].replace('Node', '').strip()) - 1  # 0-indexed
                name_part = parts[1].strip()
                
                if '(' in name_part:
                    name = name_part.split('(')[0].strip()
                    node_type = name_part.split('(')[1].replace(')', '').strip()
                else:
                    name = name_part
                    node_type = "UNKNOWN"
                
                node_info[node_id] = name
                node_types[node_id] = node_type
    
    return node_info, node_types

def calculate_hamiltonian(J, spins):
    """
    Calculate the Hamiltonian energy for a given spin configuration.
    H = -Σ_ij J_ij * s_i * s_j (negative because we want to minimize)
    
    Spins: 0 -> -1, 1 -> +1 (standard Ising convention)
    """
    n = len(spins)
    # Convert 0/1 to -1/+1
    ising_spins = np.array([2*s - 1 for s in spins])
    
    H = 0.0
    for i in range(n):
        for j in range(i + 1, n):
            H += J[i][j] * ising_spins[i] * ising_spins[j]
    
    return H

def enumerate_all_states(num_nodes, fixed_nodes):
    """
    Generate all possible spin configurations respecting fixed nodes.
    Returns: list of (spin_config, free_nodes_config) tuples
    """
    free_nodes = [i for i in range(num_nodes) if i not in fixed_nodes]
    num_free = len(free_nodes)
    
    states = []
    
    # Enumerate all 2^num_free combinations for free nodes
    for free_config in product([0, 1], repeat=num_free):
        # Build full configuration
        full_config = [0] * num_nodes
        
        # Set fixed nodes
        for node_id, phase_idx in fixed_nodes.items():
            full_config[node_id] = phase_idx  # 0 or 1
        
        # Set free nodes
        for i, node_id in enumerate(free_nodes):
            full_config[node_id] = free_config[i]
        
        states.append((full_config, free_config))
    
    return states, free_nodes

def analyze_energy_landscape(rudy_file='rudy.txt', 
                             fixed_file='fixed_oscillators.txt',
                             mapping_file='node_mapping.txt'):
    """Main analysis function."""
    
    print("="*70)
    print("ISING GRAPH ENERGY LANDSCAPE ANALYSIS")
    print("="*70)
    print()
    
    # Read graph
    num_nodes, J = read_rudy_file(rudy_file)
    print(f"Graph: {num_nodes} nodes")
    print(f"Coupling matrix shape: {J.shape}")
    print()
    
    # Read fixed nodes
    fixed_nodes = read_fixed_oscillators(fixed_file)
    print(f"Fixed nodes: {len(fixed_nodes)}")
    for node_id, phase_idx in sorted(fixed_nodes.items()):
        print(f"  Node {node_id+1}: phase={phase_idx} (spin={'−1' if phase_idx==0 else '+1'})")
    print()
    
    # Read node mapping
    node_info, node_types = read_node_mapping(mapping_file)
    
    # Enumerate all states
    print("Enumerating all possible states...")
    states, free_nodes = enumerate_all_states(num_nodes, fixed_nodes)
    num_free = len(free_nodes)
    print(f"Free nodes: {num_free}")
    print(f"Total states to evaluate: {len(states)} (2^{num_free})")
    print()
    
    # Calculate Hamiltonian for each state
    energies = []
    state_labels = []
    
    print("="*70)
    print("STATE ENUMERATION")
    print("="*70)
    print()
    
    for idx, (full_config, free_config) in enumerate(states):
        H = calculate_hamiltonian(J, full_config)
        energies.append(H)
        
        # Create label for free nodes
        free_label = ''.join(map(str, free_config))
        state_labels.append(free_label)
        
        # Print state info
        free_node_str = ', '.join([f"{node_info.get(n, f'N{n+1}')}={free_config[i]}" 
                                   for i, n in enumerate(free_nodes)])
        print(f"State {idx:3d}: Free=[{free_label}] ({free_node_str}) → H = {H:8.2f}")
    
    print()
    print("="*70)
    print("ENERGY STATISTICS")
    print("="*70)
    print()
    
    energies = np.array(energies)
    print(f"Minimum energy: {energies.min():.2f}")
    print(f"Maximum energy: {energies.max():.2f}")
    print(f"Energy range: {energies.max() - energies.min():.2f}")
    print(f"Mean energy: {energies.mean():.2f}")
    print(f"Std deviation: {energies.std():.2f}")
    print()
    
    # Find ground states
    min_energy = energies.min()
    ground_states = [i for i, e in enumerate(energies) if abs(e - min_energy) < 1e-10]
    print(f"Ground states (E = {min_energy:.2f}): {len(ground_states)} configurations")
    for gs_idx in ground_states:
        print(f"  State {gs_idx}: {state_labels[gs_idx]}")
    print()
    
    # Find highest energy states
    max_energy = energies.max()
    highest_states = [i for i, e in enumerate(energies) if abs(e - max_energy) < 1e-10]
    print(f"Highest energy states (E = {max_energy:.2f}): {len(highest_states)} configurations")
    for hs_idx in highest_states:
        print(f"  State {hs_idx}: {state_labels[hs_idx]}")
    print()
    
    # Calculate Boltzmann probabilities at different temperatures
    print("="*70)
    print("BOLTZMANN DISTRIBUTION ANALYSIS")
    print("="*70)
    print()
    
    for T in [0.1, 0.5, 1.0, 2.0, 5.0]:
        if T > 0:
            beta = 1.0 / T
            exp_terms = np.exp(-beta * energies)
            Z = exp_terms.sum()
            probabilities = exp_terms / Z
            
            print(f"Temperature T = {T:.1f}:")
            for i, (label, prob) in enumerate(zip(state_labels, probabilities)):
                print(f"  State {label}: P = {prob:.4f} ({prob*100:.1f}%), E = {energies[i]:.2f}")
            print()
    
    # Create visualizations
    create_plots(energies, state_labels, free_nodes, node_info)
    
    return energies, state_labels

def create_plots(energies, state_labels, free_nodes, node_info):
    """Create visualization of the energy landscape."""
    
    num_states = len(energies)
    
    # Create figure with multiple subplots
    fig = plt.figure(figsize=(16, 10))
    
    # Plot 1: Energy landscape bar chart
    ax1 = plt.subplot(2, 2, 1)
    x_pos = np.arange(num_states)
    colors = plt.cm.viridis((energies - energies.min()) / (energies.max() - energies.min() + 1e-10))
    
    bars = ax1.bar(x_pos, energies, color=colors, edgecolor='black', linewidth=1.5)
    ax1.set_xlabel('State Configuration', fontsize=14, fontweight='bold')
    ax1.set_ylabel('Hamiltonian Energy', fontsize=14, fontweight='bold')
    ax1.set_title('Energy Landscape', fontsize=16, fontweight='bold')
    ax1.set_xticks(x_pos)
    ax1.set_xticklabels(state_labels, fontsize=12, rotation=0 if num_states <= 8 else 45)
    ax1.grid(axis='y', alpha=0.3)
    ax1.axhline(y=energies.min(), color='r', linestyle='--', linewidth=2, label='Ground State')
    ax1.legend(fontsize=12)
    
    # Add value labels on bars
    for bar, energy in zip(bars, energies):
        height = bar.get_height()
        ax1.text(bar.get_x() + bar.get_width()/2., height,
                f'{energy:.1f}',
                ha='center', va='bottom', fontsize=10, fontweight='bold')
    
    # Plot 2: Energy distribution histogram
    ax2 = plt.subplot(2, 2, 2)
    ax2.hist(energies, bins=min(20, num_states), edgecolor='black', linewidth=1.5, alpha=0.7)
    ax2.set_xlabel('Energy', fontsize=14, fontweight='bold')
    ax2.set_ylabel('Number of States', fontsize=14, fontweight='bold')
    ax2.set_title('Energy Distribution', fontsize=16, fontweight='bold')
    ax2.grid(axis='y', alpha=0.3)
    ax2.axvline(x=energies.min(), color='r', linestyle='--', linewidth=2, label='Min Energy')
    ax2.axvline(x=energies.mean(), color='g', linestyle='--', linewidth=2, label='Mean Energy')
    ax2.legend(fontsize=12)
    
    # Plot 3: Boltzmann probabilities at T=1.0
    ax3 = plt.subplot(2, 2, 3)
    T = 1.0
    beta = 1.0 / T
    exp_terms = np.exp(-beta * energies)
    Z = exp_terms.sum()
    probabilities = exp_terms / Z
    
    bars3 = ax3.bar(x_pos, probabilities, edgecolor='black', linewidth=1.5, alpha=0.8, color='coral')
    ax3.set_xlabel('State Configuration', fontsize=14, fontweight='bold')
    ax3.set_ylabel('Probability', fontsize=14, fontweight='bold')
    ax3.set_title(f'Boltzmann Distribution (T = {T})', fontsize=16, fontweight='bold')
    ax3.set_xticks(x_pos)
    ax3.set_xticklabels(state_labels, fontsize=12, rotation=0 if num_states <= 8 else 45)
    ax3.grid(axis='y', alpha=0.3)
    
    # Add percentage labels
    for bar, prob in zip(bars3, probabilities):
        height = bar.get_height()
        ax3.text(bar.get_x() + bar.get_width()/2., height,
                f'{prob*100:.1f}%',
                ha='center', va='bottom', fontsize=9, fontweight='bold')
    
    # Plot 4: Energy vs state index with sorted energies
    ax4 = plt.subplot(2, 2, 4)
    sorted_indices = np.argsort(energies)
    sorted_energies = energies[sorted_indices]
    sorted_labels = [state_labels[i] for i in sorted_indices]
    
    ax4.plot(range(num_states), sorted_energies, 'o-', linewidth=2, markersize=8, color='steelblue')
    ax4.set_xlabel('State Index (sorted by energy)', fontsize=14, fontweight='bold')
    ax4.set_ylabel('Hamiltonian Energy', fontsize=14, fontweight='bold')
    ax4.set_title('Sorted Energy Spectrum', fontsize=16, fontweight='bold')
    ax4.grid(True, alpha=0.3)
    
    # Annotate extrema
    ax4.annotate(f'Min: {sorted_energies[0]:.1f}',
                xy=(0, sorted_energies[0]),
                xytext=(10, 10), textcoords='offset points',
                fontsize=12, fontweight='bold',
                bbox=dict(boxstyle='round', facecolor='lightgreen', alpha=0.8))
    
    ax4.annotate(f'Max: {sorted_energies[-1]:.1f}',
                xy=(num_states-1, sorted_energies[-1]),
                xytext=(-10, -20), textcoords='offset points',
                fontsize=12, fontweight='bold',
                bbox=dict(boxstyle='round', facecolor='lightcoral', alpha=0.8))
    
    plt.tight_layout()
    
    # Save figure
    output_file = 'energy_landscape.png'
    plt.savefig(output_file, dpi=300, bbox_inches='tight')
    print(f"Visualization saved to {output_file}")
    
    plt.close()

def main():
    if len(sys.argv) < 2:
        print("Usage: python analyze_energy_landscape.py <rudy_file> [fixed_oscillators_file] [node_mapping_file]")
        print("\nExample:")
        print("  python analyze_energy_landscape.py rudy.txt")
        print("  python analyze_energy_landscape.py rudy.txt fixed_oscillators.txt node_mapping.txt")
        sys.exit(1)
    
    rudy_file = sys.argv[1]
    fixed_file = sys.argv[2] if len(sys.argv) >= 3 else 'fixed_oscillators.txt'
    mapping_file = sys.argv[3] if len(sys.argv) >= 4 else 'node_mapping.txt'
    
    analyze_energy_landscape(rudy_file, fixed_file, mapping_file)

if __name__ == "__main__":
    main()

