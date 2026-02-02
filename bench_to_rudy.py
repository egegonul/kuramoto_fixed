import re
import networkx as nx
import os
import argparse
from collections import defaultdict

# Gate definitions from the paper (using the format: [ca, cb, cab, cza, czb, cz])
GATE_DEFS = {
    "FALSE": [0, 0, 0, 0, 0, 1],
    "NOT_A_AND_NOT_B": [1, 1, 1, 2, 2, 2],
    "OR": [1, 1, 1, -2, -2, -2],
    "A_AND_NOT_B": [-1, 1, -1, -2, 2, 2],
    "NOT_A": [0, 0, 0, 1, 0, 0],
    "NOT_A_OR_NOT_B": [-1, -1, 1, 2, 2, -2],
    "AND": [-1, -1, 1, -2, -2, 2],
    "NOT_B_OR_A_AND_B": [1, -1, -1, -2, 2, -2],
    "A": [0, 0, 0, -1, 0, 0],
    # Additional gates needed for the example
    "NAND": [-1, -1, 1, 2, 2, -2],  # NAND is equivalent to NOT_A_OR_NOT_B in the paper
    "NOR": [1, 1, 1, 2, 2, 2],      # NOR is equivalent to NOT_A_AND_NOT_B
    "XOR": [-1, -1, -1, 2, 2, -2],  # Approximate XOR 
    "XNOR": [1, 1, 1, -2, -2, 2]    # Approximate XNOR
}

def parse_bench_file(bench_content):
    """Parse a bench format file and return inputs, outputs, and gates."""
    inputs = []
    outputs = []
    gates = {}
    
    for line in bench_content.strip().split('\n'):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
            
        if line.startswith('INPUT'):
            match = re.match(r'INPUT\s*\((.+)\)', line)
            if match:
                inputs.append(match.group(1).strip())
        elif line.startswith('OUTPUT'):
            match = re.match(r'OUTPUT\s*\((.+)\)', line)
            if match:
                outputs.append(match.group(1).strip())
        else:
            match = re.match(r'(.+)=\s*(\w+)\((.+)\)', line)
            if match:
                output_name = match.group(1).strip()
                gate_type = match.group(2).strip()
                inputs_str = match.group(3).strip()
                gate_inputs = [x.strip() for x in inputs_str.split(',')]
                gates[output_name] = (gate_type, gate_inputs)
    
    return inputs, outputs, gates

def bench_to_rudy(bench_content):
    """Convert bench format to Rudy graph format."""
    inputs, outputs, gates = parse_bench_file(bench_content)
    
    # Create a graph to represent the circuit
    G = nx.Graph()
    
    # Map from signal names to node IDs
    node_map = {}
    node_counter = 1
    fixed_spins = []
    gate_fixed_spins = []  # Keep track of fixed spins in gates
    
    # Assign node IDs to inputs
    for input_name in inputs:
        node_map[input_name] = node_counter
        node_counter += 1
    
    # Use a dictionary to keep track of connections and their weights
    edge_weights = defaultdict(int)  # Using int for weight accumulation
    
    # Process each gate
    for gate_output, (gate_type, gate_inputs) in gates.items():
        if gate_type not in GATE_DEFS:
            print(f"Warning: Gate type {gate_type} not supported. Skipping.")
            continue
            
        # Assign node IDs to gate inputs if they don't have one yet
        for input_name in gate_inputs:
            if input_name not in node_map:
                node_map[input_name] = node_counter
                node_counter += 1
        
        # Assign node ID to gate output if it doesn't have one yet
        if gate_output not in node_map:
            node_map[gate_output] = node_counter
            node_counter += 1
        
        # Add fixed spin (auxiliary node) - this is the fixed spin in the middle of each gate
        fixed_spin_id = node_counter
        fixed_spins.append(fixed_spin_id)
        gate_fixed_spins.append((fixed_spin_id, gate_output))  # Associate with gate output for better naming
        node_counter += 1
        
        # Get the corresponding node IDs
        input_a_id = node_map[gate_inputs[0]]
        
        output_id = node_map[gate_output]
        
        # Get the gate definition
        gate_def = GATE_DEFS[gate_type]
        
        if len(gate_inputs) == 1:  # Unary gate
            # For unary gates, we still use the same structure but with specific weights
            # Add edges for the unary gate (using edge_weights to accumulate weights for duplicate edges)
            edge_key = tuple(sorted([input_a_id, fixed_spin_id]))
            edge_weights[edge_key] += gate_def[0]
            
            edge_key = tuple(sorted([input_a_id, output_id]))
            edge_weights[edge_key] += gate_def[3]
            
            edge_key = tuple(sorted([fixed_spin_id, output_id]))
            edge_weights[edge_key] += gate_def[5]
        else:  # Binary gate
            input_b_id = node_map[gate_inputs[1]]
            
            # Add edges for the binary gate (using edge_weights to accumulate weights for duplicate edges)
            edge_key = tuple(sorted([input_a_id, fixed_spin_id]))
            edge_weights[edge_key] += gate_def[0]
            
            edge_key = tuple(sorted([input_b_id, fixed_spin_id]))
            edge_weights[edge_key] += gate_def[1]
            
            edge_key = tuple(sorted([input_a_id, input_b_id]))
            edge_weights[edge_key] += gate_def[2]
            
            edge_key = tuple(sorted([input_a_id, output_id]))
            edge_weights[edge_key] += gate_def[3]
            
            edge_key = tuple(sorted([input_b_id, output_id]))
            edge_weights[edge_key] += gate_def[4]
            
            edge_key = tuple(sorted([fixed_spin_id, output_id]))
            edge_weights[edge_key] += gate_def[5]
    
    # Convert accumulated edge weights to list of edges
    edges = [(u, v, weight) for (u, v), weight in edge_weights.items()]
    
    # Count total nodes and edges
    total_nodes = node_counter - 1
    total_edges = len(edges)
    
    # Sort edges to ensure nodes on the left-hand side are in increasing order
    edges.sort(key=lambda x: (x[0], x[1]))
    
    # Generate Rudy format
    rudy_output = f"{total_nodes} {total_edges}\n"
    for u, v, weight in edges:
        rudy_output += f"{u} {v} {weight}\n"
    
    # Generate node mapping information
    node_info = {}
    for name, node_id in node_map.items():
        node_info[node_id] = name
    
    # Add fixed spins to node_info with simple ANC naming
    for i, (spin_id, gate_output) in enumerate(gate_fixed_spins):
        node_info[spin_id] = f"ANC{i+1}"
    
    return rudy_output, node_map, node_info, inputs, outputs, fixed_spins, gate_fixed_spins

def read_bench_file(file_path):
    """Read a bench file from disk."""
    try:
        with open(file_path, 'r') as f:
            return f.read()
    except Exception as e:
        print(f"Error reading bench file: {e}")
        return None

def node_name_to_id(signal_name, node_map):
    """Convert a signal name to its node ID."""
    if signal_name in node_map:
        return node_map[signal_name]
    return None

def main():
    # Parse command line arguments
    parser = argparse.ArgumentParser(description='Convert bench format to Rudy graph format')
    parser.add_argument('bench_file', help='Path to the bench file')
    parser.add_argument('--fix', nargs='+', help='List of signals to fix and their values (format: signal:value)')
    args = parser.parse_args()
    
    # Read the bench file
    bench_content = read_bench_file(args.bench_file)
    if bench_content is None:
        return
    
    rudy_graph, node_map, node_info, inputs, outputs, fixed_spins, gate_fixed_spins = bench_to_rudy(bench_content)
    
    # Write the Rudy graph to a file
    with open("rudy.txt", "w") as f:
        f.write(rudy_graph)
    
    print("Rudy graph has been written to 'rudy.txt'")
    
    # Write node mapping to a file
    with open("node_mapping.txt", "w") as f:
        f.write(f"# Node mapping for {args.bench_file}\n\n")
        
        # Write inputs
        f.write("## INPUTS\n")
        for input_name in inputs:
            node_id = node_map[input_name]
            f.write(f"Node {node_id}: {input_name} (INPUT)\n")
        
        # Write outputs
        f.write("\n## OUTPUTS\n")
        for output_name in outputs:
            node_id = node_map[output_name]
            f.write(f"Node {node_id}: {output_name} (OUTPUT)\n")
        
        # Write internal nodes
        f.write("\n## INTERNAL NODES\n")
        for name, node_id in node_map.items():
            if name not in inputs and name not in outputs:
                f.write(f"Node {node_id}: {name} (INTERNAL)\n")
        
        # Write fixed spins
        f.write("\n## FIXED SPINS\n")
        for i, (spin_id, gate_output) in enumerate(gate_fixed_spins):
            f.write(f"Node {spin_id}: ANC{i+1} (FIXED)\n")
    
    print("Node mapping has been written to 'node_mapping.txt'")
    
    # Create fixed_oscillators.txt file (for the C simulation)
    with open("fixed_oscillators.txt", "w") as f:
        phase_true = 0  # phase index 0 = 0.25 (90 degrees, TRUE)
        phase_false = 1  # phase index 1 = 0.75 (270 degrees, FALSE)
        
        # Always fix all gate fixed spins to the TRUE phase (0.25) as per the paper
        # These are the fixed spins in the middle of each gate
        fixed_nodes = [(spin_id, phase_true) for spin_id, _ in gate_fixed_spins]
        
        # Process additional signals to fix from arguments
        if args.fix:
            for fix_spec in args.fix:
                parts = fix_spec.split(':')
                if len(parts) != 2:
                    print(f"Warning: Invalid fix specification '{fix_spec}'. Format should be signal:value.")
                    continue
                
                signal_name, value = parts
                # Convert signal name to node ID
                node_id = node_name_to_id(signal_name, node_map)
                if node_id is None:
                    print(f"Warning: Signal '{signal_name}' not found in the circuit.")
                    continue
                
                # Determine phase index based on value
                value = value.lower().strip()
                if value in ('true', '1', 't'):
                    phase_idx = phase_true
                    fixed_nodes.append((node_id, phase_idx))
                    print(f"Fixing {signal_name} (Node {node_id}) to TRUE (phase 0.25)")
                elif value in ('false', '0', 'f'):
                    phase_idx = phase_false
                    fixed_nodes.append((node_id, phase_idx))
                    print(f"Fixing {signal_name} (Node {node_id}) to FALSE (phase 0.75)")
                else:
                    print(f"Warning: Invalid value '{value}' for signal '{signal_name}'. Use 'true'/'1' or 'false'/'0'.")
        else:
            # Default: Fix the first output to TRUE if no additional nodes specified
            output_node = node_map[outputs[0]]
            fixed_nodes.append((output_node, phase_true))
            print(f"Fixing {outputs[0]} (Node {output_node}) to TRUE (phase 0.25) by default.")
        
        # Write to file
        f.write(f"{len(fixed_nodes)}\n")
        for node_id, phase_idx in fixed_nodes:
            f.write(f"{node_id} {phase_idx}\n")
        
        print(f"Fixed {len(gate_fixed_spins)} gate fixed spins to TRUE (phase 0.25)")
    
    print("Fixed oscillators configuration has been written to 'fixed_oscillators.txt'")
    
    # Print summary
    print("\nCircuit Summary:")
    print(f"Total nodes: {len(node_map) + len(fixed_spins)}")
    print(f"Input nodes: {len(inputs)}")
    print(f"Output nodes: {len(outputs)}")
    print(f"Internal nodes: {len(node_map) - len(inputs) - len(outputs)}")
    print(f"Fixed spins from gates: {len(gate_fixed_spins)}")
    print(f"Total fixed nodes: {len(fixed_nodes)}")
    
    print("\nInput Nodes:", [f"{i}:{node_map[i]}" for i in inputs])
    print("Output Nodes:", [f"{o}:{node_map[o]}" for o in outputs])

if __name__ == "__main__":
    main()
