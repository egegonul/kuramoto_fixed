import numpy as np
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap
import os

def load_data_file(filename):
    """Load data from a .dat file, skipping comment lines starting with #"""
    if not os.path.exists(filename):
        print(f"Warning: File {filename} does not exist.")
        return None
    
    with open(filename, 'r') as f:
        lines = f.readlines()
    
    # Extract header (first line starting with #)
    header = None
    data_start = 0
    for i, line in enumerate(lines):
        if line.startswith('#'):
            header = line.strip('# \n').split()
            data_start = i + 1
            break
    
    # Parse data
    data = []
    for line in lines[data_start:]:
        if not line.strip() or line.startswith('#'):
            continue
        data.append([float(val) for val in line.strip().split()])
    
    if not data:
        print(f"Warning: No data found in {filename}.")
        return None
    
    return np.array(data), header

def plot_hamiltonian(time, hamiltonian):
    """Plot the Hamiltonian evolution over time"""
    plt.figure(figsize=(10, 6))
    plt.plot(time, hamiltonian, 'r-', linewidth=2)
    plt.xlabel('Time (cycles)', fontsize=12)
    plt.ylabel('Hamiltonian Energy', fontsize=12)
    plt.title('Hamiltonian Energy vs Time', fontsize=14)
    plt.grid(True, alpha=0.3)
    plt.tight_layout()
    plt.savefig('hamiltonian_evolution.png', dpi=300)
    print("Saved hamiltonian_evolution.png")
    return plt.gcf()

def plot_ks_modulation(time, ks):
    """Plot the Ks modulation over time"""
    plt.figure(figsize=(10, 6))
    plt.plot(time, ks, 'g-', linewidth=2)
    plt.xlabel('Time (cycles)', fontsize=12)
    plt.ylabel('Ks Value', fontsize=12)
    plt.title('Drive Strength (Ks) Modulation vs Time', fontsize=14)
    plt.grid(True, alpha=0.3)
    plt.tight_layout()
    plt.savefig('ks_modulation.png', dpi=300)
    print("Saved ks_modulation.png")
    return plt.gcf()

def plot_phase_evolution(time, phases, oscillator_labels=None):
    """Plot the phase evolution for each oscillator"""
    n_oscillators = phases.shape[1]
    
    # Create oscillator labels if not provided
    if oscillator_labels is None:
        oscillator_labels = [f"Osc{i+1}" for i in range(n_oscillators)]
    
    plt.figure(figsize=(12, 8))
    
    # Create a colormap that goes from blue to red
    colors = plt.cm.viridis(np.linspace(0, 1, n_oscillators))
    
    for i in range(n_oscillators):
        plt.plot(time, phases[:, i], '-', color=colors[i], linewidth=1.5, 
                 alpha=0.8, label=oscillator_labels[i])
    
    plt.xlabel('Time (cycles)', fontsize=12)
    plt.ylabel('Phase Value', fontsize=12)
    plt.title('Oscillator Phase Evolution vs Time', fontsize=14)
    plt.grid(True, alpha=0.3)
    
    # Add horizontal lines at stable phase values (0.25 and 0.75 for binary case)
    plt.axhline(y=0.25, color='k', linestyle='--', alpha=0.5, linewidth=1)
    plt.axhline(y=0.75, color='k', linestyle='--', alpha=0.5, linewidth=1)
    
    # Only add legend if there are fewer than 20 oscillators
    if n_oscillators <= 20:
        plt.legend(loc='center left', bbox_to_anchor=(1, 0.5))
    
    plt.tight_layout()
    plt.savefig('phase_evolution.png', dpi=300)
    print("Saved phase_evolution.png")
    return plt.gcf()

def plot_phase_heatmap(time, phases):
    """Create a heatmap visualization of phase evolution"""
    plt.figure(figsize=(12, 8))
    
    # Create a custom colormap that wraps around for phase values
    n_colors = 256
    phase_cmap = LinearSegmentedColormap.from_list('phase_cmap', 
                                                 ['#0000FF', '#00FFFF', '#00FF00', 
                                                  '#FFFF00', '#FF0000', '#FF00FF', '#0000FF'], 
                                                 N=n_colors)
    
    # Plot heatmap
    plt.pcolormesh(time, np.arange(phases.shape[1]), phases.T, 
                  cmap=phase_cmap, vmin=0, vmax=1, shading='auto')
    
    plt.xlabel('Time (cycles)', fontsize=12)
    plt.ylabel('Oscillator Index', fontsize=12)
    plt.title('Phase Evolution Heatmap', fontsize=14)
    
    # Add colorbar
    cbar = plt.colorbar(label='Phase Value')
    cbar.set_ticks([0, 0.25, 0.5, 0.75, 1.0])
    cbar.set_ticklabels(['0', '0.25', '0.5', '0.75', '1.0'])
    
    plt.tight_layout()
    plt.savefig('phase_heatmap.png', dpi=300)
    print("Saved phase_heatmap.png")
    return plt.gcf()

def plot_final_configuration(phases, n_stable_sols=2):
    """Create a visualization of the final oscillator configuration"""
    # Get final phases
    final_phases = phases[-1, :]
    n_oscillators = len(final_phases)
    
    # Determine stable phase values
    stable_sols = np.array([(2*i + 1)/(2*n_stable_sols) for i in range(n_stable_sols)])
    
    # Assign each oscillator to nearest stable solution
    groups = {}
    for sol in stable_sols:
        groups[sol] = []
        
    for i, phase in enumerate(final_phases):
        # Wrap phase to [0,1)
        if phase >= 1.0:
            phase -= 1.0
        elif phase < 0.0:
            phase += 1.0
            
        # Find closest stable solution
        dists = np.abs(stable_sols - phase)
        closest_sol = stable_sols[np.argmin(dists)]
        groups[closest_sol].append(i+1)  # 1-indexed nodes
    
    # Create visualization
    plt.figure(figsize=(8, 8))
    
    # Plot nodes in a circle
    radius = 10
    angles = np.linspace(0, 2*np.pi, n_oscillators, endpoint=False)
    
    node_x = radius * np.cos(angles)
    node_y = radius * np.sin(angles)
    
    # Colors for the groups
    colors = ['blue', 'red', 'green', 'orange', 'purple']
    
    # Draw nodes
    for i in range(n_oscillators):
        # Find which group this node belongs to
        group_idx = -1
        for j, (sol, nodes) in enumerate(groups.items()):
            if i+1 in nodes:
                group_idx = j
                break
        
        plt.scatter(node_x[i], node_y[i], s=300, color=colors[group_idx], 
                   edgecolor='black', zorder=10)
        plt.text(node_x[i], node_y[i], str(i+1), ha='center', va='center', 
                color='white', fontweight='bold')
    
    # Add group labels
    for i, (sol, nodes) in enumerate(groups.items()):
        label_angle = np.pi/4 + i*(np.pi/2)
        plt.text(1.3*radius*np.cos(label_angle), 1.3*radius*np.sin(label_angle),
                f"Group {i+1}\nPhase: {sol:.2f}\nNodes: {', '.join(map(str, sorted(nodes)))}", 
                ha='center', va='center', fontweight='bold', 
                bbox=dict(facecolor=colors[i], alpha=0.2, boxstyle='round'))
    
    plt.axis('equal')
    plt.axis('off')
    plt.title('Final Oscillator Configuration', fontsize=14)
    plt.tight_layout()
    plt.savefig('final_configuration.png', dpi=300)
    print("Saved final_configuration.png")
    return plt.gcf()

def visualize_all_data():
    """Load all data files and create visualizations"""
    print("Loading hamiltonian data...")
    ham_data, ham_header = load_data_file('hamiltonian.dat')
    
    print("Loading Ks modulation data...")
    ks_data, ks_header = load_data_file('ks_modulation.dat')
    
    print("Loading phase evolution data...")
    phase_data, phase_header = load_data_file('phase_evolution.dat')
    
    if ham_data is None or ks_data is None or phase_data is None:
        print("Error: One or more data files could not be loaded.")
        return
    
    # Extract data
    ham_time = ham_data[:, 0]
    hamiltonian = ham_data[:, 1]
    
    ks_time = ks_data[:, 0]
    ks_values = ks_data[:, 1]
    
    phase_time = phase_data[:, 0]
    phase_values = phase_data[:, 1:]
    
    oscillator_labels = phase_header[1:] if phase_header else None
    
    # Generate visualizations
    print("\nGenerating visualizations...")
    plot_hamiltonian(ham_time, hamiltonian)
    plot_ks_modulation(ks_time, ks_values)
    plot_phase_evolution(phase_time, phase_values, oscillator_labels)
    #plot_phase_heatmap(phase_time, phase_values)
    #plot_final_configuration(phase_values)
    
    print("\nAll visualizations completed.")

if __name__ == "__main__":
    visualize_all_data()
    plt.show()  # Show all figures (optional)
