#!/usr/bin/env python3
"""
Create experimental workflow diagram as PDF
"""

import matplotlib.pyplot as plt
import matplotlib.patches as patches
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch
import matplotlib.lines as mlines

# Create figure with specific size for LaTeX document
fig, ax = plt.subplots(1, 1, figsize=(12, 8))
ax.set_xlim(0, 12)
ax.set_ylim(0, 8)
ax.axis('off')

# Define colors
colors = {
    'step1': '#11998e',
    'step2': '#4facfe',
    'step3': '#fa709a',
    'step4': '#667eea',
    'step5': '#f093fb',
    'step6': '#ffc371',
    'step7': '#43e97b',
    'step8': '#4facfe'
}

def create_step_box(ax, x, y, width, height, title, content, color):
    """Create a fancy step box"""
    box = FancyBboxPatch((x, y), width, height,
                         boxstyle="round,pad=0.1",
                         facecolor=color, edgecolor='black',
                         linewidth=2, alpha=0.85, zorder=10)
    ax.add_patch(box)
    
    # Title
    ax.text(x + width/2, y + height - 0.2, title,
           ha='center', va='top', fontsize=11, fontweight='bold',
           color='white', zorder=11)
    
    # Content
    content_y = y + height/2 - 0.1
    for i, line in enumerate(content):
        ax.text(x + width/2, content_y - i*0.25, line,
               ha='center', va='center', fontsize=9,
               color='white', zorder=11)

# Top row (left to right)
# Step 1: BENCH Circuit
create_step_box(ax, 0.5, 6, 2, 1.5, '1. BENCH Circuit',
                ['Logic circuit', 'description', 'INPUT/OUTPUT/GATES'],
                colors['step1'])

# Step 2: Graph Conversion
create_step_box(ax, 3, 6, 2, 1.5, '2. Graph Conversion',
                ['Convert to', 'coupling graph', '(nodes + edges)'],
                colors['step2'])

# Step 3: Ising Mapping
create_step_box(ax, 5.5, 6, 2, 1.5, '3. Ising Mapping',
                ['Map to coupled', 'Kuramoto oscillators', 'with weights'],
                colors['step3'])

# Step 4: ODE Setup
create_step_box(ax, 8, 6, 2, 1.5, '4. ODE Setup',
                ['Initialize random', 'phases θᵢ(0)', 'Set coupling Kᵢⱼ'],
                colors['step4'])

# Bottom row (right to left)
# Step 5: Simulation
create_step_box(ax, 8, 3, 2, 1.5, '5. Simulation',
                ['Numerical ODE', 'integration', '(Forward Euler)'],
                colors['step5'])

# Step 6: Equilibrium
create_step_box(ax, 5.5, 3, 2, 1.5, '6. Equilibrium',
                ['Oscillators converge', 'to synchronized', 'phase clusters'],
                colors['step6'])

# Step 7: Phase to Spin
create_step_box(ax, 3, 3, 2, 1.5, '7. Phase → Spin',
                ['Map phases to', 'Ising spins:', '90°→1, 270°→0'],
                colors['step7'])

# Step 8: Evaluation
create_step_box(ax, 0.5, 3, 2, 1.5, '8. Evaluation',
                ['Evaluate as', 'logic solution', '(legal/illegal)'],
                colors['step8'])

# Create arrows
arrow_props = dict(arrowstyle='->', lw=2.5, color='black')

# Top row arrows
ax.annotate('', xy=(3, 6.75), xytext=(2.5, 6.75), arrowprops=arrow_props)
ax.annotate('', xy=(5.5, 6.75), xytext=(5, 6.75), arrowprops=arrow_props)
ax.annotate('', xy=(8, 6.75), xytext=(7.5, 6.75), arrowprops=arrow_props)

# Down arrow (step 4 to step 5)
ax.annotate('', xy=(9, 4.5), xytext=(9, 6), arrowprops=arrow_props)

# Bottom row arrows (right to left)
ax.annotate('', xy=(7.5, 3.75), xytext=(8, 3.75), arrowprops=arrow_props)
ax.annotate('', xy=(5, 3.75), xytext=(5.5, 3.75), arrowprops=arrow_props)
ax.annotate('', xy=(2.5, 3.75), xytext=(3, 3.75), arrowprops=arrow_props)

# Feedback arrow (step 8 back to step 4)
feedback_arrow = FancyArrowPatch((1.5, 3), (9, 6),
                                connectionstyle="arc3,rad=.3",
                                arrowstyle='->', lw=2, ls='--',
                                color='gray', zorder=5)
ax.add_patch(feedback_arrow)

# Iteration box at bottom
iteration_box = FancyBboxPatch((2, 0.5), 7, 1.2,
                              boxstyle="round,pad=0.1",
                              facecolor='#f8f9fa', edgecolor='#6c757d',
                              linewidth=2, linestyle='--', alpha=0.9, zorder=10)
ax.add_patch(iteration_box)

ax.text(5.5, 1.4, '⟲ Repeat 100 times with random initial conditions',
       ha='center', va='center', fontsize=11, fontweight='bold',
       color='#495057', zorder=11)
ax.text(5.5, 0.85, 'to build statistical distribution of results',
       ha='center', va='center', fontsize=10,
       color='#495057', zorder=11)

# Title
ax.text(6, 7.7, 'Experimental Workflow',
       ha='center', va='center', fontsize=16, fontweight='bold',
       color='#2c3e50')

# Add Kuramoto equation
ax.text(9, 2.3, r'$\frac{d\theta_i}{dt} = \omega_i + \sum_j K_{ij}\sin(\theta_j - \theta_i)$',
       ha='center', va='center', fontsize=10,
       bbox=dict(boxstyle='round', facecolor='#fff3cd', alpha=0.8),
       zorder=11)

plt.tight_layout()
plt.savefig('experimental_setup.pdf', format='pdf', bbox_inches='tight', dpi=150)
print("Workflow diagram saved as experimental_setup.pdf")
plt.close()



