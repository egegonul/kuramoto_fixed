# Automated Circuit Simulation Script

## Overview
This automation script (`automate_all.sh`) runs Kuramoto simulations for multiple circuits with different fixed I/O configurations and generates histogram images for each case.

## What It Does

The script automatically runs simulations for the following circuits:

### 1. NAND Gate (`nand.bench`)
- **Inputs**: A, B
- **Output**: G1
- **Tests**: 
  - Input combinations: AB = 00, 01, 10, 11 (4 images)
  - Output: G1 = 0, 1 (2 images)
- **Total images**: 6

### 2. Half Adder (`ha.bench`)
- **Inputs**: A, B
- **Outputs**: SUM, CARRY
- **Tests**: 
  - Input combinations: AB = 00, 11 (2 images)
  - Outputs: SUM = 0, 1 and CARRY = 0, 1 (4 images)
- **Total images**: 6

### 3. Full Adder (`fa.bench`)
- **Inputs**: A, B, CI
- **Outputs**: SUM, CO
- **Tests**: 
  - Input combinations: ABC = 000, 111 (2 images)
  - Outputs: SUM = 0, 1 and CO = 0, 1 (4 images)
- **Total images**: 6

### 4. 4-bit Adder (`adder4.bench`)
- **Inputs**: A0-A3, B0-B3
- **Outputs**: S0-S3, CO3
- **Tests**: Only outputs fixed to 0 and 1
- **Total images**: 10

**Grand Total**: 28 histogram images

## Usage

1. Make the script executable (if not already):
```bash
chmod +x automate_all.sh
```

2. Run the script:
```bash
./automate_all.sh
```

The script will run 100 iterations for each configuration by default.

## Output Structure

After running, you'll find:

### 1. Full Results Directory: `automated_results/`
Contains subdirectories for each test case with complete simulation data:
- NAND: `nand_AB_00/`, `nand_AB_01/`, `nand_AB_10/`, `nand_AB_11/`, `nand_G1_0/`, `nand_G1_1/`
- HA: `ha_AB_00/`, `ha_AB_11/`, `ha_SUM_0/`, `ha_SUM_1/`, `ha_CARRY_0/`, `ha_CARRY_1/`
- FA: `fa_ABC_000/`, `fa_ABC_111/`, `fa_SUM_0/`, `fa_SUM_1/`, `fa_CO_0/`, `fa_CO_1/`
- Adder4: `adder4_S0_0/`, `adder4_S0_1/`, ... `adder4_CO3_0/`, `adder4_CO3_1/`

Each subdirectory contains:
- Simulation output files
- Phase evolution data
- Hamiltonian data
- KS modulation data
- Node mapping
- The histogram image

### 2. Images Directory: `histogram_images/`
Contains all 28 histogram images in one convenient location:
- NAND: `nand_AB_00.png`, `nand_AB_01.png`, `nand_AB_10.png`, `nand_AB_11.png`, `nand_G1_0.png`, `nand_G1_1.png`
- HA: `ha_AB_00.png`, `ha_AB_11.png`, `ha_SUM_0.png`, `ha_SUM_1.png`, `ha_CARRY_0.png`, `ha_CARRY_1.png`
- FA: `fa_ABC_000.png`, `fa_ABC_111.png`, `fa_SUM_0.png`, `fa_SUM_1.png`, `fa_CO_0.png`, `fa_CO_1.png`
- Adder4: `adder4_S0_0.png`, `adder4_S0_1.png`, etc.

## Customization

You can modify the script to:
- Change the number of iterations (default: 100) by editing `NUM_ITERATIONS`
- Add more circuits
- Test different I/O configurations

## Requirements

- `run.sh` script must be present and executable
- `kuramoto` executable must be compiled
- Python scripts (`bench_to_rudy.py`, `hist.py`) must be available
- All `.bench` files must be present in the working directory

## Estimated Runtime

With 100 iterations per configuration and 28 configurations total, expect the script to run for a considerable time depending on your system performance. Each simulation typically takes a few seconds to minutes.

## Notes

- The script will create directories automatically
- Existing results will be overwritten
- All simulations use the same number of iterations for consistency
- Progress messages are printed to the console as each test runs

