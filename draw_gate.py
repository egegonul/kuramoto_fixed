#!/usr/bin/env python3
"""
Draw logic gate schematics (NAND, AND, OR, NOR, XOR, NOT, etc.)
"""

import sys
import matplotlib.pyplot as plt
import matplotlib.patches as patches
from matplotlib.patches import Arc, FancyBboxPatch, Circle, Wedge
import numpy as np

def draw_nand_gate(ax, x, y, width=2.0, height=1.5, inputs=['A', 'B'], output='G1'):
    """Draw a NAND gate at position (x, y)"""
    
    # AND gate body (D-shape)
    # Left rectangle part
    rect_width = width * 0.6
    rect = patches.Rectangle((x, y - height/2), rect_width, height, 
                             linewidth=3, edgecolor='black', 
                             facecolor='white', zorder=2)
    ax.add_patch(rect)
    
    # Right arc part
    arc_center_x = x + rect_width
    arc_center_y = y
    theta1 = -90
    theta2 = 90
    arc_radius = height / 2
    arc = Arc((arc_center_x, arc_center_y), arc_radius*2, height, 
             angle=0, theta1=theta1, theta2=theta2, 
             linewidth=3, edgecolor='black', zorder=2)
    ax.add_patch(arc)
    
    # Close the arc with lines (top and bottom)
    ax.plot([x + rect_width, arc_center_x + arc_radius], 
           [y + height/2, y + height/2], 'k-', linewidth=3, zorder=2)
    ax.plot([x + rect_width, arc_center_x + arc_radius], 
           [y - height/2, y - height/2], 'k-', linewidth=3, zorder=2)
    
    # NOT bubble (small circle at output)
    bubble_x = arc_center_x + arc_radius
    bubble_radius = 0.15
    bubble = Circle((bubble_x, y), bubble_radius, 
                   linewidth=3, edgecolor='black', 
                   facecolor='white', zorder=3)
    ax.add_patch(bubble)
    
    # Input lines
    input_spacing = height / (len(inputs) + 1)
    input_positions = []
    for i, inp in enumerate(inputs):
        inp_y = y - height/2 + (i + 1) * input_spacing
        input_positions.append((x, inp_y))
        # Draw input line
        ax.plot([x - 1.0, x], [inp_y, inp_y], 'k-', linewidth=3, zorder=1)
        # Input label
        ax.text(x - 1.3, inp_y, inp, fontsize=20, fontweight='bold', 
               ha='center', va='center',
               bbox=dict(boxstyle='round,pad=0.4', facecolor='lightgreen', 
                        edgecolor='black', linewidth=2))
    
    # Output line
    output_x = bubble_x + bubble_radius
    ax.plot([output_x, output_x + 1.0], [y, y], 'k-', linewidth=3, zorder=1)
    # Output label
    ax.text(output_x + 1.3, y, output, fontsize=20, fontweight='bold', 
           ha='center', va='center',
           bbox=dict(boxstyle='round,pad=0.4', facecolor='lightblue', 
                    edgecolor='black', linewidth=2))
    
    # Gate label
    ax.text(x + width/2, y, 'NAND', fontsize=18, fontweight='bold', 
           ha='center', va='center', color='black', zorder=4)

def draw_and_gate(ax, x, y, width=2.0, height=1.5, inputs=['A', 'B'], output='Y'):
    """Draw an AND gate at position (x, y)"""
    
    # AND gate body (D-shape)
    rect_width = width * 0.6
    rect = patches.Rectangle((x, y - height/2), rect_width, height, 
                             linewidth=3, edgecolor='black', 
                             facecolor='white', zorder=2)
    ax.add_patch(rect)
    
    # Right arc part
    arc_center_x = x + rect_width
    arc_center_y = y
    arc_radius = height / 2
    arc = Arc((arc_center_x, arc_center_y), arc_radius*2, height, 
             angle=0, theta1=-90, theta2=90, 
             linewidth=3, edgecolor='black', zorder=2)
    ax.add_patch(arc)
    
    # Close the arc
    ax.plot([x + rect_width, arc_center_x + arc_radius], 
           [y + height/2, y + height/2], 'k-', linewidth=3, zorder=2)
    ax.plot([x + rect_width, arc_center_x + arc_radius], 
           [y - height/2, y - height/2], 'k-', linewidth=3, zorder=2)
    
    # Input lines
    input_spacing = height / (len(inputs) + 1)
    for i, inp in enumerate(inputs):
        inp_y = y - height/2 + (i + 1) * input_spacing
        ax.plot([x - 1.0, x], [inp_y, inp_y], 'k-', linewidth=3, zorder=1)
        ax.text(x - 1.3, inp_y, inp, fontsize=20, fontweight='bold', 
               ha='center', va='center',
               bbox=dict(boxstyle='round,pad=0.4', facecolor='lightgreen', 
                        edgecolor='black', linewidth=2))
    
    # Output line
    output_x = arc_center_x + arc_radius
    ax.plot([output_x, output_x + 1.0], [y, y], 'k-', linewidth=3, zorder=1)
    ax.text(output_x + 1.3, y, output, fontsize=20, fontweight='bold', 
           ha='center', va='center',
           bbox=dict(boxstyle='round,pad=0.4', facecolor='lightblue', 
                    edgecolor='black', linewidth=2))
    
    # Gate label
    ax.text(x + width/2, y, 'AND', fontsize=18, fontweight='bold', 
           ha='center', va='center', color='black', zorder=4)

def draw_or_gate(ax, x, y, width=2.0, height=1.5, inputs=['A', 'B'], output='Y'):
    """Draw an OR gate at position (x, y)"""
    
    # OR gate has a curved back and pointed front
    # Back curve
    back_x = x
    back_y = y
    back_curve_width = 0.3
    
    # Draw back arc
    theta = np.linspace(-60, 60, 50)
    back_r = height * 0.4
    back_curve_x = back_x + back_curve_width - back_r * np.cos(np.radians(theta))
    back_curve_y = back_y + back_r * np.sin(np.radians(theta))
    ax.plot(back_curve_x, back_curve_y, 'k-', linewidth=3, zorder=2)
    
    # Top and bottom curves going to point
    front_x = x + width
    front_y = y
    
    # Top curve
    top_start = (back_curve_x[0], back_curve_y[0])
    top_end = (front_x, front_y)
    control_x = x + width * 0.5
    control_y_top = y + height * 0.7
    
    t = np.linspace(0, 1, 50)
    top_x = (1-t)**2 * top_start[0] + 2*(1-t)*t * control_x + t**2 * top_end[0]
    top_y = (1-t)**2 * top_start[1] + 2*(1-t)*t * control_y_top + t**2 * top_end[1]
    ax.plot(top_x, top_y, 'k-', linewidth=3, zorder=2)
    
    # Bottom curve
    bottom_start = (back_curve_x[-1], back_curve_y[-1])
    control_y_bottom = y - height * 0.7
    
    bottom_x = (1-t)**2 * bottom_start[0] + 2*(1-t)*t * control_x + t**2 * top_end[0]
    bottom_y = (1-t)**2 * bottom_start[1] + 2*(1-t)*t * control_y_bottom + t**2 * top_end[1]
    ax.plot(bottom_x, bottom_y, 'k-', linewidth=3, zorder=2)
    
    # Fill with white
    all_x = np.concatenate([back_curve_x, top_x, bottom_x[::-1]])
    all_y = np.concatenate([back_curve_y, top_y, bottom_y[::-1]])
    ax.fill(all_x, all_y, color='white', zorder=1)
    
    # Input lines
    input_spacing = height / (len(inputs) + 1)
    for i, inp in enumerate(inputs):
        inp_y = y - height/2 + (i + 1) * input_spacing
        ax.plot([x - 1.0, x + back_curve_width * 0.3], [inp_y, inp_y], 'k-', linewidth=3, zorder=1)
        ax.text(x - 1.3, inp_y, inp, fontsize=20, fontweight='bold', 
               ha='center', va='center',
               bbox=dict(boxstyle='round,pad=0.4', facecolor='lightgreen', 
                        edgecolor='black', linewidth=2))
    
    # Output line
    ax.plot([front_x, front_x + 1.0], [y, y], 'k-', linewidth=3, zorder=1)
    ax.text(front_x + 1.3, y, output, fontsize=20, fontweight='bold', 
           ha='center', va='center',
           bbox=dict(boxstyle='round,pad=0.4', facecolor='lightblue', 
                    edgecolor='black', linewidth=2))
    
    # Gate label
    ax.text(x + width/2, y, 'OR', fontsize=18, fontweight='bold', 
           ha='center', va='center', color='black', zorder=4)

def draw_not_gate(ax, x, y, width=1.5, height=1.2, input_label='A', output='Y'):
    """Draw a NOT (inverter) gate at position (x, y)"""
    
    # Triangle
    triangle = np.array([
        [x, y + height/2],
        [x, y - height/2],
        [x + width, y]
    ])
    
    tri_patch = patches.Polygon(triangle, closed=True, 
                               linewidth=3, edgecolor='black', 
                               facecolor='white', zorder=2)
    ax.add_patch(tri_patch)
    
    # NOT bubble
    bubble_x = x + width
    bubble_radius = 0.15
    bubble = Circle((bubble_x, y), bubble_radius, 
                   linewidth=3, edgecolor='black', 
                   facecolor='white', zorder=3)
    ax.add_patch(bubble)
    
    # Input line
    ax.plot([x - 1.0, x], [y, y], 'k-', linewidth=3, zorder=1)
    ax.text(x - 1.3, y, input_label, fontsize=20, fontweight='bold', 
           ha='center', va='center',
           bbox=dict(boxstyle='round,pad=0.4', facecolor='lightgreen', 
                    edgecolor='black', linewidth=2))
    
    # Output line
    output_x = bubble_x + bubble_radius
    ax.plot([output_x, output_x + 1.0], [y, y], 'k-', linewidth=3, zorder=1)
    ax.text(output_x + 1.3, y, output, fontsize=20, fontweight='bold', 
           ha='center', va='center',
           bbox=dict(boxstyle='round,pad=0.4', facecolor='lightblue', 
                    edgecolor='black', linewidth=2))

def main():
    if len(sys.argv) < 2:
        print("Usage: python draw_gate.py <gate_type> [inputs] [output]")
        print("\nGate types: NAND, AND, OR, NOT")
        print("\nExamples:")
        print("  python draw_gate.py NAND A B G1")
        print("  python draw_gate.py AND X Y Z")
        print("  python draw_gate.py OR IN1 IN2 OUT")
        print("  python draw_gate.py NOT A Y")
        sys.exit(1)
    
    gate_type = sys.argv[1].upper()
    
    # Parse inputs and output
    if gate_type == "NOT":
        if len(sys.argv) >= 3:
            input_label = sys.argv[2]
        else:
            input_label = 'A'
        
        if len(sys.argv) >= 4:
            output = sys.argv[3]
        else:
            output = 'Y'
        
        inputs = [input_label]
    else:
        if len(sys.argv) >= 4:
            inputs = sys.argv[2:-1]
            output = sys.argv[-1]
        else:
            inputs = ['A', 'B']
            output = 'Y'
    
    # Create figure
    fig, ax = plt.subplots(figsize=(10, 8))
    
    # Center position
    x_center = 5
    y_center = 4
    
    # Draw the appropriate gate
    if gate_type == "NAND":
        draw_nand_gate(ax, x_center, y_center, inputs=inputs, output=output)
        title = f"NAND Gate: {output} = NOT({' AND '.join(inputs)})"
    elif gate_type == "AND":
        draw_and_gate(ax, x_center, y_center, inputs=inputs, output=output)
        title = f"AND Gate: {output} = {' AND '.join(inputs)}"
    elif gate_type == "OR":
        draw_or_gate(ax, x_center, y_center, inputs=inputs, output=output)
        title = f"OR Gate: {output} = {' OR '.join(inputs)}"
    elif gate_type == "NOT":
        draw_not_gate(ax, x_center, y_center, input_label=inputs[0], output=output)
        title = f"NOT Gate: {output} = NOT({inputs[0]})"
    else:
        print(f"Error: Unknown gate type '{gate_type}'")
        print("Supported types: NAND, AND, OR, NOT")
        sys.exit(1)
    
    # Set title
    ax.set_title(title, fontsize=22, fontweight='bold', pad=20)
    
    # Set axis properties
    ax.set_xlim(2, 9)
    ax.set_ylim(2, 6)
    ax.set_aspect('equal')
    ax.axis('off')
    
    # Save figure
    output_filename = f"{gate_type.lower()}_gate.png"
    plt.tight_layout()
    plt.savefig(output_filename, dpi=300, bbox_inches='tight', facecolor='white')
    print(f"\nGate schematic saved to {output_filename}")
    
    plt.close()

if __name__ == "__main__":
    main()

