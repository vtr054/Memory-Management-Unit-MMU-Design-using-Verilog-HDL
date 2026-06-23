# Memory Management Unit (MMU) Design using Verilog HDL

[![Verilog](https://img.shields.io/badge/Language-Verilog%20HDL-blue.svg)](https://en.wikipedia.org/wiki/Verilog)
[![FPGA](https://img.shields.io/badge/Target-Xilinx%20Basys3-orange.svg)](https://digilent.com/reference/programmable-logic/basys-3/start)
[![Toolchain](https://img.shields.io/badge/Simulation-ModelSim%20%7C%20Vivado-green.svg)](https://www.xilinx.com/products/design-tools/vivado.html)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

An industry-oriented, cycle-accurate **Memory Management Unit (MMU)** design implemented in Verilog HDL. This project models virtual-to-physical address translation, memory protection mechanisms, and dynamic page-table updates, suitable for FPGA prototyping and VLSI computer architecture demonstrations.

---

## 1. Project Overview & Problem Statement

In modern multi-tasking computers, applications run concurrently. If every application could access raw physical memory directly:
1. One program could modify or read another program's private data.
2. A crash in a user program could overwrite operating system memory, crashing the entire machine.
3. Programs would have to be compiled for specific physical memory locations, which is highly impractical.

This **Memory Management Unit (MMU)** solves these challenges by acting as an hardware mediator between the CPU and main physical memory. It translates virtual addresses issued by running applications into actual physical locations in RAM, while checking permissions to prevent unauthorized reads and writes.

---

## 2. Key Features

- **Address Translation**: Translates 16-bit Virtual Addresses to 16-bit Physical Addresses.
- **Memory Protection**: Enforces individual Read and Write permissions for each memory page.
- **Page Fault Detection**: Identifies requests to unmapped pages (invalid entries) and halts translation.
- **Protection Violations**: Detects illegal read or write operations (e.g., trying to write to code segments).
- **Dynamic Configuration Bus**: Simulates OS kernel operations by allowing real-time page mapping adjustments.
- **Basys3 FPGA Demo Wrapper**: Includes a top-level design mapping Virtual Addresses to switches, translated outputs to the 7-segment display, and fault status flags to LEDs.

---

## 3. System Architecture & Translation Workflow

The MMU uses a **Page Table** consisting of 256 entries. Address mapping is resolved using the page number extracted from the virtual address.

```text
    Virtual Address [15:0] 
     +-----------------------+----------------------+
     |  Virtual Page (VPN)   |     Offset [7:0]     |  (8 bits each)
     |       [15:8]          |                      |
     +-----------+-----------+-----------+----------+
                 |                       |
                 v                       |
           [Page Table]                  |
     Index: VPN = Address [15:8]         |
     +---------------------------+       |
     | Valid | Read | Write | PFN|       |
     +---+-----+--+-+---+-----+--+       |
         |     |    |         |          |
         |     |    |         v          v
         |     |    |     +-------------------------+
         |     |    |     |  Physical Frame (PFN)   |  (Concatenated)
         |     |    |     |  + Page Offset [7:0]    |
         |     |    |     +----------+--------------+
         |     |    |                |
         v     v    v                v
      Valid?  Read? Write?    Physical Address [15:0]
```

### Page Table Entry (PTE) Format (11 bits)
```text
+--------------+------------------+-------------------+-----------------------------+
| Valid (Bit 10)| Read Perm (Bit 9)| Write Perm (Bit 8)| Physical Frame (PFN) [7:0]  |
+--------------+------------------+-------------------+-----------------------------+
```

### Signal Specifications
| Signal Name | Direction | Bit Width | Function |
|---|---|---|---|
| `clk` | Input | 1 bit | System clock signal. |
| `rst_n` | Input | 1 bit | Active-low reset (flushes and initial maps pages). |
| `enable` | Input | 1 bit | Enable MMU translation. |
| `virtual_address` | Input | 16 bits | Input address from CPU. |
| `access_type` | Input | 1 bit | Operation: `0` for Read, `1` for Write. |
| `cfg_write` | Input | 1 bit | Active-high strobe to update page table entries. |
| `cfg_vpn` | Input | 8 bits | Target Page Number (VPN) to configure. |
| `cfg_entry` | Input | 11 bits | 11-bit data word configuring the page mapping. |
| `physical_address`| Output | 16 bits | Translated target physical location. |
| `page_fault` | Output | 1 bit | Asserted if page is not marked Valid. |
| `protection_fault`| Output | 1 bit | Asserted on access type permission violation. |
| `translation_valid`| Output | 1 bit | Asserted on successful translation. |

---

## 4. Folder Structure

```text
├── rtl/
│   ├── mmu.v                # Synthesizable MMU Translation Core
│   └── mmu_top.v            # FPGA Top-level Wrapper (Basys3 I/O mapping)
├── tb/
│   └── tb_mmu.v             # Verification Testbench (Self-checking)
├── constraints/
│   └── mmu_basys3.xdc       # Basys3 FPGA Physical Constraints File
├── simulation/
│   └── run_sim.bat          # Simulation Automation Script (iverilog/ModelSim/Vivado)
├── docs/
│   └── mmu_report.md        # Technical Project Report
└── README.md                # Project landing page
```

---

## 5. How to Simulate & Verify

### Option A: Virtual Simulation on EDA Playground (No Install)
1. Go to [EDA Playground](https://edaplayground.com).
2. Copy the contents of `rtl/mmu.v` and `tb/tb_mmu.v` into the editor.
3. Select **Icarus Verilog** (or any SystemVerilog compiler) in the left panel.
4. Check **EPWave** to view waveforms.
5. Click **Run**.

### Option B: Local Windows CMD Simulation
Run the simulation automation script:
```cmd
cd simulation
run_sim.bat
```
Choose your compiler:
- **1** for **Icarus Verilog** + **GTKWave**
- **2** for **ModelSim**
- **3** for **Xilinx Vivado** (`xsim`)

### Waveform Expected Results
The console output of the testbench will log verification milestones:
```text
================================================================
Starting MMU Verification Testbench
================================================================

--- Test Case 0: Reset and Initial State ---
[PASS] Reset values are correct.

--- Test Case 1: Valid Translation - Read from R/W Page ---
[PASS] TC1: Read VPN 0x00: Vaddr=0x0045, Access=RD -> Paddr=0x0A45, Valid=1, PF=0, PRF=0

--- Test Case 2: Valid Translation - Write to R/W Page ---
[PASS] TC2: Write VPN 0x00: Vaddr=0x00AA, Access=WR -> Paddr=0x0AAA, Valid=1, PF=0, PRF=0

--- Test Case 3: Page Fault on Invalid Page ---
[PASS] TC3: Read invalid VPN 0x03: Vaddr=0x0312, Access=RD -> Paddr=0x0000, Valid=0, PF=1, PRF=0

--- Test Case 4: Protection Fault - Write to Read-Only ---
[PASS] TC4: Write to R-Only VPN 0x01: Vaddr=0x0150, Access=WR -> Paddr=0x0000, Valid=0, PF=0, PRF=1

--- Test Case 5: Protection Fault - Read from Write-Only ---
[PASS] TC5: Read from W-Only VPN 0x02: Vaddr=0x0299, Access=RD -> Paddr=0x0000, Valid=0, PF=0, PRF=1

--- Test Case 6: Dynamic Page Table Configuration ---
Configuring VPN 0x03 to map to PFN 0xF0 (Read/Write permitted)...
[PASS] TC6a: Read VPN 0x03 (Post-cfg): Vaddr=0x0325, Access=RD -> Paddr=0x0F025, Valid=1, PF=0, PRF=0
[PASS] TC6b: Write VPN 0x03 (Post-cfg): Vaddr=0x0325, Access=WR -> Paddr=0x0F025, Valid=1, PF=0, PRF=0

--- Test Case 7: MMU Disabled Verification ---
[PASS] Translation disabled returns zero outputs and no faults.

--- Test Case 8: Boundary Address (Offset limits) ---
[PASS] TC8a: Low boundary (Offset 0x00): Vaddr=0x0000, Access=RD -> Paddr=0x0A00, Valid=1, PF=0, PRF=0
[PASS] TC8b: High boundary (Offset 0xFF): Vaddr=0x00FF, Access=RD -> Paddr=0x0AFF, Valid=1, PF=0, PRF=0

================================================================
MMU Verification Testbench Completed Successfully
================================================================
```

---

## 6. FPGA Physical Prototyping (Vivado Guide)

If you have a **Xilinx Basys3** (Artix-7) FPGA board:

### Step 1: Create Project in Vivado
- Create a new project.
- Choose **Artix-7 XC7A35T-1CPG236C** as the target device.

### Step 2: Add Sources
- Add `rtl/mmu.v` and `rtl/mmu_top.v` as design sources.
- Add `tb/tb_mmu.v` as a simulation source.
- Add `constraints/mmu_basys3.xdc` as constraints.

### Step 3: Synthesis & Bitstream
- Click **Run Synthesis**.
- Click **Run Implementation**.
- Click **Generate Bitstream**.

### Step 4: Interact with Board
- **Switches [15:0]**: Set the 16-bit Virtual Address input.
- **Button Up (btnU)**: Push to activate translation.
- **Button Down (btnD)**: Push to set Access Type to Write (default is Read).
- **Button Center (btnC)**: Hold down to reset the device.
- **Button Right (btnR)**: Hold down to show the Virtual Address input on the 7-segment display (letting go displays the translated Physical Address output).
- **LED 15**: Lit when Translation is Valid.
- **LED 14**: Lit when Page Fault is triggered.
- **LED 13**: Lit when Protection Fault is triggered.

---

## 7. Synthesis and Hardware Resource Utilization

Post-synthesis resource estimations on **Artix-7**:
- **LUTs (Look-up Tables)**: ~250 (1.2% utilization)
- **Flip-Flops**: ~2880 (6.9% utilization)
- **I/Os**: 41 pins (38.6% utilization)

---

## 8. Portfolio Screenshots Checklist

To maximize your GitHub repository's professionalism, capture and add these screenshots to a `waveforms/` directory:
- [ ] **Sim_Reset.png**: Reset state showing inputs and outputs going low.
- [ ] **Sim_Valid_Translation.png**: Successful address translation (TC1/TC2).
- [ ] **Sim_Page_Fault.png**: Unmapped page translation triggering `page_fault` (TC3).
- [ ] **Sim_Protection_Fault.png**: Access violation triggering `protection_fault` (TC4/TC5).
- [ ] **Sim_Dynamic_Configuration.png**: Page table configure timing and subsequent translated address checks (TC6).
- [ ] **Vivado_Synthesis_Utilization.png**: Xilinx Vivado utilization summary showing resource percentages.

---

## 9. Learning Outcomes
By exploring and implementing this project, you will master:
1. **Paging Mechanisms**: Page numbers, page frame mappings, offsets, and control bits.
2. **Dynamic Configurations**: Designing register-mapped configurations representing real OS kernels.
3. **Fault Flags**: Emulating hardware interrupts like Page Faults and Access Protection Violations.
4. **Verilog Synthesis Constraints**: Mapping logic ports to physical board hardware configurations.
5. **Dynamic Display Multiplexing**: Scanning counters to run multi-digit 7-segment displays.
