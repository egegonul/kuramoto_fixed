import re
import sys

def parse_simulation_output(output_text):
    """Parse the simulation output to extract node groupings."""
    # Extract the clusters
    cluster1_pattern = r"Cluster center 0.250 cycles \(90.0°\): Nodes (.*)"
    cluster2_pattern = r"Cluster center 0.750 cycles \(270.0°\): Nodes (.*)"
    
    cluster1_match = re.search(cluster1_pattern, output_text)
    cluster2_match = re.search(cluster2_pattern, output_text)
    
    if not (cluster1_match and cluster2_match):
        print("Error: Could not find cluster information in the simulation output.")
        return None, None
    
    cluster1_nodes = [int(node) for node in cluster1_match.group(1).strip().split()]
    cluster2_nodes = [int(node) for node in cluster2_match.group(1).strip().split()]
    
    return cluster1_nodes, cluster2_nodes

def read_node_mapping(mapping_file):
    """Read the node mapping file."""
    node_map = {}
    node_types = {"INPUT": [], "OUTPUT": [], "INTERNAL": [], "FIXED": []}
    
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
                
                node_map[node_id] = {"name": name, "type": node_type}
                
                if node_type in node_types:
                    node_types[node_type].append(node_id)
    
    return node_map, node_types

def analyze_simulation_results(simulation_output, node_mapping_file):
    """Analyze the simulation results with respect to the node mapping."""
    # Parse the simulation output
    cluster1_nodes, cluster2_nodes = parse_simulation_output(simulation_output)
    if not (cluster1_nodes and cluster2_nodes):
        return
    
    # Read the node mapping
    try:
        node_map, node_types = read_node_mapping(node_mapping_file)
    except Exception as e:
        print(f"Error reading node mapping file: {e}")
        return
    
    # Categorize nodes by type and cluster
    categories = {
        "Cluster 0.250 (TRUE)": {
            "INPUT": [],
            "OUTPUT": [],
            "INTERNAL": [],
            "FIXED": []
        },
        "Cluster 0.750 (FALSE)": {
            "INPUT": [],
            "OUTPUT": [],
            "INTERNAL": [],
            "FIXED": []
        }
    }
    
    # Process nodes in Cluster 1 (TRUE)
    for node_id in cluster1_nodes:
        if node_id in node_map:
            node_info = node_map[node_id]
            categories["Cluster 0.250 (TRUE)"][node_info["type"]].append(node_info["name"])
    
    # Process nodes in Cluster 2 (FALSE)
    for node_id in cluster2_nodes:
        if node_id in node_map:
            node_info = node_map[node_id]
            categories["Cluster 0.750 (FALSE)"][node_info["type"]].append(node_info["name"])
    
    # Print analysis
    print("\n=== SIMULATION RESULTS ANALYSIS ===\n")
    
    for cluster, types in categories.items():
        print(f"{cluster}:")
        for type_name, nodes in types.items():
            if type_name != "FIXED":  # Skip fixed spins in the output
                if nodes:
                    print(f"  {type_name}s: {', '.join(nodes)}")
                else:
                    print(f"  {type_name}s: None")
        print()
    
    # Print truth value assignments
    print("=== TRUTH VALUE ASSIGNMENTS ===\n")
    
    # Inputs
    inputs_true = categories["Cluster 0.250 (TRUE)"]["INPUT"]
    inputs_false = categories["Cluster 0.750 (FALSE)"]["INPUT"]
    
    print("Input Assignments:")
    for input_name in sorted(inputs_true + inputs_false):
        value = "TRUE" if input_name in inputs_true else "FALSE"
        print(f"  {input_name} = {value}")
    
    # Outputs
    outputs_true = categories["Cluster 0.250 (TRUE)"]["OUTPUT"]
    outputs_false = categories["Cluster 0.750 (FALSE)"]["OUTPUT"]
    
    print("\nOutput Results:")
    for output_name in sorted(outputs_true + outputs_false):
        value = "TRUE" if output_name in outputs_true else "FALSE"
        print(f"  {output_name} = {value}")

def main():
    # Check command line arguments
    if len(sys.argv) < 3:
        print("Usage: python analyze_results.py <simulation_output_file> <node_mapping_file>")
        return
    
    simulation_output_file = sys.argv[1]
    node_mapping_file = sys.argv[2]
    
    # Read the simulation output
    try:
        with open(simulation_output_file, 'r') as f:
            simulation_output = f.read()
    except Exception as e:
        print(f"Error reading simulation output file: {e}")
        return
    
    # Analyze the results
    analyze_simulation_results(simulation_output, node_mapping_file)

if __name__ == "__main__":
    main()
