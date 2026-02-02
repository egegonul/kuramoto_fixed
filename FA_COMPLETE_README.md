# Full Adder Complete Analysis

## Overview

This script (`run_fa_complete.sh`) performs a comprehensive analysis of the full adder circuit by testing **all possible input and output combinations**.

## What It Does

The script runs two types of analyses:

### Part 1: Forward Computation (Fixed Inputs → Free Outputs)
Tests all 8 possible input combinations (2³ = 8):
- ABC = 000, 001, 010, 011, 100, 101, 110, 111

For each input combination, the system determines the output values (SUM, CO).

### Part 2: Reverse Computation (Fixed Outputs → Free Inputs)
Tests all 4 possible output combinations (2² = 4):
- SUM,CO = 00, 01, 10, 11

For each output combination, the system explores which input combinations are valid.

## Full Adder Truth Table

| A | B | CI | SUM | CO |
|---|---|----|----|-----|
| 0 | 0 | 0  | 0  | 0   |
| 0 | 0 | 1  | 1  | 0   |
| 0 | 1 | 0  | 1  | 0   |
| 0 | 1 | 1  | 0  | 1   |
| 1 | 0 | 0  | 1  | 0   |
| 1 | 0 | 1  | 0  | 1   |
| 1 | 1 | 0  | 0  | 1   |
| 1 | 1 | 1  | 1  | 1   |

## Expected Results

### Forward Computation (Inputs → Outputs)
Each input combination should produce a unique, deterministic output:
- The histograms should show high convergence to the correct output values
- Validates that the Kuramoto model correctly implements full adder logic

### Reverse Computation (Outputs → Inputs)
Each output combination maps to different numbers of valid inputs:

- **SUM=0, CO=0**: Only ABC=000 (1 unique solution)
- **SUM=0, CO=1**: ABC=011, 101, 110 (3 solutions - exactly 2 inputs are 1)
- **SUM=1, CO=0**: ABC=001, 010, 100 (3 solutions - exactly 1 input is 1)
- **SUM=1, CO=1**: Only ABC=111 (1 unique solution)

The histograms will show:
- Single peaks for unique solutions (00 and 11 outputs)
- Three-way distributions for multi-solution cases (01 and 10 outputs)

## Usage

Make the script executable and run it:

```bash
chmod +x run_fa_complete.sh
./run_fa_complete.sh
```

## Output Structure

After running, you'll get:

### Directory: `fa_complete_results/`
Contains 12 subdirectories with complete simulation data:
- `fa_in_000/` through `fa_in_111/` (8 directories for inputs)
- `fa_out_00/` through `fa_out_11/` (4 directories for outputs)

Each subdirectory contains:
- All simulation output files (100 iterations)
- Phase evolution data
- Hamiltonian data
- The histogram PDF

### Directory: `fa_complete_pdfs/`
Contains all 12 histogram PDFs in one location:
- `fa_in_000.pdf` through `fa_in_111.pdf` (8 PDFs)
- `fa_out_00.pdf` through `fa_out_11.pdf` (4 PDFs)

## Analysis Questions

This complete analysis allows you to investigate:

1. **Reliability**: Does the system consistently produce correct outputs for all inputs?
2. **Reversibility**: Can the system work backwards from outputs to find valid inputs?
3. **Solution space exploration**: How does the system distribute across multiple valid solutions?
4. **Symmetry**: Do symmetric cases (e.g., 001 vs 010 vs 100) show similar convergence behavior?
5. **Completeness**: Testing all 8 input and 4 output cases provides complete coverage of the full adder's behavior

## Runtime

- 12 configurations × 100 iterations each
- Estimated time: 5-20 minutes (depending on system performance)
- Progress messages printed for each configuration

## Comparison with Main Script

The main automation script (`automate_all.sh`) tests:
- Only 2 input combinations (000, 111)
- All 4 output combinations

This script provides:
- **Complete coverage**: All 8 inputs + all 4 outputs
- **Full truth table validation**: Every row of the truth table is tested
- **Comprehensive reverse analysis**: All output cases with their valid input distributions

## Interpreting Results

### Good Forward Computation:
- Each `fa_in_*.pdf` should show strong peaks at the correct output values
- Low variance across 100 runs indicates stable convergence

### Good Reverse Computation:
- `fa_out_00.pdf`: Should show strong peak at ABC=000
- `fa_out_01.pdf`: Should show roughly equal distribution across 011, 101, 110
- `fa_out_10.pdf`: Should show roughly equal distribution across 001, 010, 100
- `fa_out_11.pdf`: Should show strong peak at ABC=111

### Red Flags:
- Incorrect output values in forward computation
- Missing valid solutions in reverse computation
- Highly biased distributions (one solution dominates when multiple are valid)
- Low convergence rates (<80% to correct states)

## Files Generated

Total files created:
- 12 result directories with complete data
- 12 histogram PDF files
- Summary statistics in terminal output

All PDFs are vector format (scalable, publication-quality).

