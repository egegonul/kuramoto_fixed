#!/usr/bin/env python3
"""
Visualize the Ising graph from rudy.txt file.
Shows nodes, connections, and edge weights.
"""

import sys
import os
import networkx as nx
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.patches import FancyBboxPatch

def read_rudy_file(rudy_file):
    """Read the rudy.txt file and return graph data."""
    with open(rudy_file, 'r') as f:
        lines = f.readlines()
    
    # First line contains number of nodes and edges
    first_line = lines[0].strip().split()
    num_nodes = int(first_line[0])
    num_edges = int(first_line[1])
    
    # Read edges
    edges = []
    for i in range(1, len(lines)):
        parts = lines[i].strip().split()
        if len(parts) >= 3:
            u, v, weight = int(parts[0]), int(parts[1]), int(parts[2])
            edges.append((u, v, weight))
    
    return num_nodes, num_edges, edges

def read_node_mapping(mapping_file):
    """Read node mapping to get node names and types."""
    node_info = {}
    node_types = {}
    
    if not os.path.exists(mapping_file):
        return node_info, node_types
    
    with open(mapping_file, 'r') as f:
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
                
                node_info[node_id] = name
                node_types[node_id] = node_type
    
    return node_info, node_types

def visualize_ising_graph(rudy_file, mapping_file=None, output_file='ising_graph.pdf'):
    """Visualize the Ising graph with nodes and edge weights."""
    
    # Read graph data
    num_nodes, num_edges, edges = read_rudy_file(rudy_file)
    
    print(f"Graph statistics:")
    print(f"  Nodes: {num_nodes}")
    print(f"  Edges: {num_edges}")
    
    # Read node mapping if available
    node_info = {}
    node_types = {}
    if mapping_file and os.path.exists(mapping_file):
        node_info, node_types = read_node_mapping(mapping_file)
        print(f"  Loaded node mapping for {len(node_info)} nodes")
    
    # Create NetworkX graph
    G = nx.Graph()
    
    # Add all nodes
    for i in range(1, num_nodes + 1):
        G.add_node(i)
    
    # Add edges with weights
    for u, v, weight in edges:
        if G.has_edge(u, v):
            # If edge already exists, add to weight
            G[u][v]['weight'] += weight
        else:
            G.add_edge(u, v, weight=weight)
    
    # Categorize nodes by type
    input_nodes = [n for n in G.nodes() if node_types.get(n) == "INPUT"]
    output_nodes = [n for n in G.nodes() if node_types.get(n) == "OUTPUT"]
    fixed_nodes = [n for n in G.nodes() if node_types.get(n) == "FIXED"]
    internal_nodes = [n for n in G.nodes() if node_types.get(n) == "INTERNAL"]
    
    # Sort nodes for consistent ordering
    input_nodes.sort()
    output_nodes.sort()
    fixed_nodes.sort()
    internal_nodes.sort()
    
    print(f"  Input nodes: {len(input_nodes)}")
    print(f"  Output nodes: {len(output_nodes)}")
    print(f"  Fixed (ancillary) nodes: {len(fixed_nodes)}")
    print(f"  Internal nodes: {len(internal_nodes)}")
    
    # Create structured layout
    pos = {}
    
    # Layout parameters - increased spacing for better label visibility
    x_input = 0.0
    x_fixed = 3.0
    x_internal = 6.0
    x_output = 9.0
    y_spacing = 2.5
    
    # Position input nodes on the left
    for i, node in enumerate(input_nodes):
        y_offset = (len(input_nodes) - 1) * y_spacing / 2
        pos[node] = (x_input, i * y_spacing - y_offset)
    
    # Position fixed (ancillary) nodes in the middle-left
    for i, node in enumerate(fixed_nodes):
        y_offset = (len(fixed_nodes) - 1) * y_spacing / 2
        pos[node] = (x_fixed, i * y_spacing - y_offset)
    
    # Position internal nodes in the middle-right
    for i, node in enumerate(internal_nodes):
        y_offset = (len(internal_nodes) - 1) * y_spacing / 2
        pos[node] = (x_internal, i * y_spacing - y_offset)
    
    # Position output nodes on the right
    for i, node in enumerate(output_nodes):
        y_offset = (len(output_nodes) - 1) * y_spacing / 2
        pos[node] = (x_output, i * y_spacing - y_offset)
    
    # Determine figure size - larger for better spacing
    max_vertical = max(len(input_nodes), len(output_nodes), len(fixed_nodes), len(internal_nodes))
    fig_width = max(20, 10 + max_vertical * 1.5)
    fig_height = max(14, max_vertical * 3)
    fig, ax = plt.subplots(figsize=(fig_width, fig_height))
    
    # All nodes same color - light blue/gray
    node_color = '#7FB3D5'
    node_size = 4000
    
    # Draw nodes
    nx.draw_networkx_nodes(G, pos, node_color=node_color, 
                          node_size=node_size, alpha=0.9,
                          edgecolors='black', linewidths=3, ax=ax)
    
    # Draw edges - all same color with thickness based on weight magnitude
    edge_weights = [G[u][v]['weight'] for u, v in G.edges()]
    max_weight = max(abs(w) for w in edge_weights) if edge_weights else 1
    
    # All edges same color - dark gray
    edge_color = '#2C3E50'
    edge_widths = [abs(G[u][v]['weight']) / max_weight * 6 + 2 for u, v in G.edges()]
    
    nx.draw_networkx_edges(G, pos, width=edge_widths,
                          edge_color=edge_color, alpha=0.7, ax=ax)
    
    # Draw node labels
    labels = {}
    for node in G.nodes():
        if node in node_info:
            labels[node] = f"{node_info[node]}"
        else:
            labels[node] = str(node)
    
    nx.draw_networkx_labels(G, pos, labels, font_size=16, 
                           font_weight='bold', font_color='white', ax=ax)
    
    # Draw edge weight labels with better positioning to avoid nodes
    edge_labels = {(u, v): f"{G[u][v]['weight']:+d}" for u, v in G.edges()}
    
    # Node radius for collision detection (in data coordinates)
    node_radius = 0.6
    
    # Draw labels with offset to avoid overlapping nodes
    for (u, v), label in edge_labels.items():
        # Calculate midpoint
        x1, y1 = pos[u]
        x2, y2 = pos[v]
        mid_x = (x1 + x2) / 2
        mid_y = (y1 + y2) / 2
        
        # Calculate edge direction
        dx = x2 - x1
        dy = y2 - y1
        length = np.sqrt(dx**2 + dy**2)
        
        if length > 0:
            # Try different perpendicular offsets until we find one that doesn't overlap nodes
            best_offset = 0.5
            for test_offset in [0.5, -0.5, 0.8, -0.8, 1.0, -1.0]:
                offset_x = -dy / length * test_offset
                offset_y = dx / length * test_offset
                test_x = mid_x + offset_x
                test_y = mid_y + offset_y
                
                # Check if this position is far enough from all nodes
                min_dist = float('inf')
                for node in G.nodes():
                    node_x, node_y = pos[node]
                    dist = np.sqrt((test_x - node_x)**2 + (test_y - node_y)**2)
                    min_dist = min(min_dist, dist)
                
                # If label is far enough from all nodes, use this position
                if min_dist > node_radius + 0.3:
                    label_x = test_x
                    label_y = test_y
                    break
            else:
                # If no good position found, use default offset
                offset_x = -dy / length * 0.5
                offset_y = dx / length * 0.5
                label_x = mid_x + offset_x
                label_y = mid_y + offset_y
        else:
            label_x = mid_x
            label_y = mid_y
        
        # Draw the label
        ax.text(label_x, label_y, label, fontsize=12, fontweight='bold',
               ha='center', va='center',
               bbox=dict(boxstyle='round,pad=0.35', facecolor='wheat', 
                        alpha=0.98, edgecolor='black', linewidth=1.5),
               zorder=10)
    
    # Add column labels
    y_max = max(pos[n][1] for n in pos) + 1.5
    label_fontsize = 18
    
    if input_nodes:
        ax.text(x_input, y_max, 'INPUTS', ha='center', va='bottom', 
               fontsize=label_fontsize, fontweight='bold',
               bbox=dict(boxstyle='round,pad=0.5', facecolor='lightgreen', 
                        edgecolor='black', linewidth=2))
    
    if fixed_nodes:
        ax.text(x_fixed, y_max, 'ANCILLARY', ha='center', va='bottom', 
               fontsize=label_fontsize, fontweight='bold',
               bbox=dict(boxstyle='round,pad=0.5', facecolor='lightyellow', 
                        edgecolor='black', linewidth=2))
    
    if internal_nodes:
        ax.text(x_internal, y_max, 'INTERNAL', ha='center', va='bottom', 
               fontsize=label_fontsize, fontweight='bold',
               bbox=dict(boxstyle='round,pad=0.5', facecolor='lightcoral', 
                        edgecolor='black', linewidth=2))
    
    if output_nodes:
        ax.text(x_output, y_max, 'OUTPUTS', ha='center', va='bottom', 
               fontsize=label_fontsize, fontweight='bold',
               bbox=dict(boxstyle='round,pad=0.5', facecolor='lightblue', 
                        edgecolor='black', linewidth=2))
    
    # Set title
    ax.set_title('Ising Graph Structure\n' + 
                f'Nodes: {num_nodes}, Edges: {num_edges}', 
                fontsize=24, fontweight='bold', pad=20)
    
    ax.axis('off')
    
    # Set axis limits with padding
    all_x = [pos[n][0] for n in pos]
    all_y = [pos[n][1] for n in pos]
    x_margin = 1.5
    y_margin = 3.0
    ax.set_xlim(min(all_x) - x_margin, max(all_x) + x_margin)
    ax.set_ylim(min(all_y) - y_margin, max(all_y) + y_margin)
    
    plt.tight_layout()
    
    # Save figure as PDF
    plt.savefig(output_file, format='pdf', bbox_inches='tight', facecolor='white')
    print(f"\nGraph visualization saved to {output_file}")
    
    # Print some statistics
    print(f"\nEdge weight statistics:")
    if edge_weights:
        print(f"  Min weight: {min(edge_weights)}")
        print(f"  Max weight: {max(edge_weights)}")
        pos_edges = sum(1 for w in edge_weights if w > 0)
        neg_edges = sum(1 for w in edge_weights if w < 0)
        zero_edges = sum(1 for w in edge_weights if w == 0)
        print(f"  Positive edges: {pos_edges}")
        print(f"  Negative edges: {neg_edges}")
        print(f"  Zero edges: {zero_edges}")
    
    plt.close()

def main():
    if len(sys.argv) < 2:
        print("Usage: python visualize_graph.py <rudy_file> [node_mapping_file] [output_file]")
        print("\nExample:")
        print("  python visualize_graph.py rudy.txt")
        print("  python visualize_graph.py rudy.txt node_mapping.txt")
        print("  python visualize_graph.py rudy.txt node_mapping.txt my_graph.png")
        sys.exit(1)
    
    rudy_file = sys.argv[1]
    
    # Check if rudy file exists
    if not os.path.exists(rudy_file):
        print(f"Error: File {rudy_file} not found!")
        sys.exit(1)
    
    # Optional node mapping file
    mapping_file = None
    if len(sys.argv) >= 3:
        mapping_file = sys.argv[2]
        if not os.path.exists(mapping_file):
            print(f"Warning: Mapping file {mapping_file} not found. Proceeding without node names.")
            mapping_file = None
    
    # Optional output file
    output_file = 'ising_graph.pdf'
    if len(sys.argv) >= 4:
        output_file = sys.argv[3]
    
    print("="*70)
    print("ISING GRAPH VISUALIZATION")
    print("="*70)
    print()
    
    visualize_ising_graph(rudy_file, mapping_file, output_file)

if __name__ == "__main__":
    main()

