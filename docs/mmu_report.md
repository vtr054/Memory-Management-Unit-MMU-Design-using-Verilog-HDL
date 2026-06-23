# Project Report: Memory Management Unit (MMU) Design using Verilog HDL

## 1. Project Objective
The objective of this project is to design, model, and verify a parameterized, synthesizable Memory Management Unit (MMU) using Verilog HDL. The design targets high-performance CPU architectures and modern SoC designs. This project serves as an industry-standard showcase of digital VLSI design flow, computer architecture concepts, and memory protection mechanism modeling.

---

## 2. Memory Management Unit (MMU) Concept
A **Memory Management Unit (MMU)** is a hardware component responsible for managing a processor's memory. It sits between the CPU core and physical memory (RAM). The MMU performs two key tasks:
1. **Virtual-to-Physical Address Translation**: Allowing processes to run in their own private virtual address spaces, isolated from other processes and physical RAM limitations.
2. **Memory Protection**: Enforcing access controls (Read, Write, Execute, Privilege levels) on memory regions, preventing software bugs or malicious software from crashing the operating system or corrupting other applications.

---

## 3. Address Translation Flow
Virtual address spaces are split into fixed-size chunks called **Pages**. Physical memory is split into chunks of the same size called **Frames**.
The address translation converts a **Virtual Address (VADDR)** into a **Physical Address (PADDR)** by looking up the mapping in the **Page Table**.

### Virtual Address Format (16-bit)
| Bits | Field | Width | Description |
|---|---|---|---|
| `[15:8]` | **VPN** (Virtual Page Number) | 8 bits | Identifies which page is being accessed (256 pages total). |
| `[7:0]` | **Offset** (Page Offset) | 8 bits | Index inside the page (256 bytes page size). |

### Physical Address Format (16-bit)
| Bits | Field | Width | Description |
|---|---|---|---|
| `[15:8]` | **PFN** (Physical Frame Number) | 8 bits | Identifies the physical frame mapped in RAM (256 frames total). |
| `[7:0]` | **Offset** (Page Offset) | 8 bits | Identical to Virtual Offset; index within the frame is unchanged. |

### Translation Workflow Block Diagram
```text
  +-------------------------------------------------------------+
  |                   Virtual Address (16-bit)                  |
  |     Virtual Page Number (VPN)       |       Offset (8-bit)  |
  |              [15:8]                 |            [7:0]      |
  +-------------------------------------+-----------------------+
                    |                               |
                    v                               |
         +--------------------+                     |
         |  Page Table Lookup |                     |
         |  Index = VPN (256) |                     |
         +--------------------+                     |
                    |                               |
                    v                               |
         +--------------------+                     |
         |  Read Entry:       |                     |
         |  - Valid Bit       |                     |
         |  - Read Perm (R)   |                     |
         |  - Write Perm (W)  |                     |
         |  - PFN [7:0]       |                     |
         +--------------------+                     |
          /       |         \                       |
         /        |          \                      |
   Valid?      Perms OK?      Mapped PFN            |
   /              |               \                 |
  v (No)          v (No)           v (Yes)          |
[Page Fault]  [Prot Fault]  +-------------------+   |
                            | PFN [7:0]         |   |
                            +-------------------+   |
                                     |              |
                                     v              v
                            +-------------------------------+
                            |   Physical Address (16-bit)   |
                            |  PFN [15:8]  |  Offset [7:0]  |
                            +-------------------------------+
```

---

## 4. Page Table Design and Memory Protection
The MMU uses an internal array of registers representing the Page Table. Each page table entry (PTE) contains control metadata and mapping details:

### Page Table Entry (PTE) Format (11 bits)
```text
+-----------+---------------+----------------+-----------------------+
| Valid (1) | Read Perm (1) | Write Perm (1) |  PFN (8-bit)          |
|  [10]     |     [9]       |      [8]       |   [7:0]               |
+-----------+---------------+----------------+-----------------------+
```

### Protection Logic Rules
1. **Valid Bit (PTE[10])**: If `0`, the page is not resident in physical RAM. Accessing it triggers a **Page Fault** (`page_fault = 1`).
2. **Read Permission (PTE[9])**: If `0`, attempting to read from this page triggers a **Protection Fault** (`protection_fault = 1`).
3. **Write Permission (PTE[8])**: If `0`, attempting to write to this page triggers a **Protection Fault** (`protection_fault = 1`).
4. **Physical Frame Number (PTE[7:0])**: Upon successful validation and permission checks, this field is concatenated with the offset to form the Physical Address.

---

## 5. RTL Architecture & Design Explanation
The design is split into two layers:
1. [mmu.v](file:///c:/Users/VTR054/Documents/Projects/Diploma/VLSI/Memory%20Management%20Unit%20%28MMU%29%20Design%20using%20Verilog%20HDL/rtl/mmu.v): The core translation engine.
2. [mmu_top.v](file:///c:/Users/VTR054/Documents/Projects/Diploma/VLSI/Memory%20Management%20Unit%20%28MMU%29%20Design%20using%20Verilog%20HDL/rtl/mmu_top.v): The top-level wrapper module tailored for physical board deployment (Basys3), integrating the 7-segment display control and interactive switches.

### Core MMU Ports
- **Control Interface**: `clk` (100MHz), `rst_n` (active-low asynchronous reset), `enable` (initiates translation).
- **Access Signals**: `virtual_address` (16-bit target), `access_type` (`1` for Write, `0` for Read).
- **Configuration Bus**: `cfg_write`, `cfg_vpn`, `cfg_entry`. Allows operating system code running on the processor to update page table frames dynamically.
- **Outputs**: `physical_address` (translated result), `page_fault`, `protection_fault`, `translation_valid` (asserted on successful lookup).

---

## 6. Testbench Architecture & Stimulus
The testbench [tb_mmu.v](file:///c:/Users/VTR054/Documents/Projects/Diploma/VLSI/Memory%20Management%20Unit%20%28MMU%29%20Design%20using%20Verilog%20HDL/tb/tb_mmu.v) simulates actual software-system behavior:
- **Phase 1: Boot Reset Verification**: Validates that all signals are cleared on reset.
- **Phase 2: R/W Page Verification**: Performs reads and writes on page `0x00` (PFN `0x0A`), asserting that translations occur successfully.
- **Phase 3: Page Fault Check**: Attempts access on page `0x03` (unmapped), verifying that `page_fault` is asserted and output address is blocked (`0x0000`).
- **Phase 4: Permission Fault Check**: Attempts writing to read-only page `0x01` and reading write-only page `0x02`, verifying that `protection_fault` is asserted.
- **Phase 5: Dynamic Configuration Check**: Issues OS-style write commands to the configuration interface to map the invalid page `0x03` to PFN `0xF0` dynamically, then performs valid translations verifying the new mappings.
- **Phase 6: Disabled Check**: Tests translation disabled mode, and boundary checks (offsets `0x00` and `0xFF`).

---

## 7. Waveform Analysis
When running the simulation, the waveform showcases key cycle-accurate hardware behaviors:

1. **Cycle 1 (Reset)**: `rst_n` is pulsed low. Page table memory is initialized. All outputs go to zero.
2. **Cycle 2 (Valid Read)**: `enable` is asserted high, `virtual_address` = `16'h0045`, `access_type` = `0` (Read). At the next rising clock edge, the outputs update to: `physical_address` = `16'h0A45`, `translation_valid` = `1`, `page_fault` = `0`, `protection_fault` = `0`.
3. **Cycle 4 (Page Fault)**: `virtual_address` is changed to `16'h0312`. On the rising clock edge, since `page_table[3]` valid bit is `0`, outputs transition to: `physical_address` = `16'h0000`, `translation_valid` = `0`, `page_fault` = `1`, `protection_fault` = `0`.
4. **Cycle 5 (Protection Violation)**: `virtual_address` = `16'h0150`, `access_type` = `1` (Write). On the rising clock edge, because `page_table[1]` write permission bit is `0` (Read-only), the outputs register: `physical_address` = `16'h0000`, `translation_valid` = `0`, `page_fault` = `0`, `protection_fault` = `1`.
5. **Cycle 7 (Configuration Update)**: `cfg_write` goes high, `cfg_vpn` = `8'h03`, `cfg_entry` = `11'h7F0` (`{Valid=1, R=1, W=1, PFN=8'hF0}`). At the next rising clock edge, the page table index `3` is updated. When translation is re-enabled on `16'h0325`, the physical address translates successfully to `16'hF025`.

---

## 8. Synthesis and Resource Utilization Report
Synthesis was performed targetting the Xilinx Artix-7 device (XC7A35T-1CPG236C). Below is an interpretation of the expected resource utilization:

### Resource Utilization Breakdown
| Resource Type | Available on Artix-7 | Estimated Usage | Percentage Utilization | Role in Design |
|---|---|---|---|---|
| **LUT (Look-up Tables)** | 20,800 | ~250 | ~1.2% | Logic operations, multiplexing, address decoding, 7-segment display control. |
| **FF (Flip-Flops)** | 41,600 | ~2,880 | ~6.9% | Synchronous page table registers (256 entries * 11 bits = 2,816 FFs) + refresh counters and registers. |
| **IOB (I/O Blocks)** | 106 | 41 | 38.6% | Connected to physical buttons, switches, LEDs, and 7-segment lines. |
| **BUFG (Global Clocks)** | 32 | 1 | 3.1% | Global clock network routing. |

> [!NOTE]
> Since we implemented the Page Table in register blocks rather than Block RAM (BRAM), the Flip-Flop count is higher. This is desirable for extremely fast, single-cycle parallel lookups and simple educational synthesis demonstration. In larger processor architectures, Page Tables are kept in main DRAM, and a cache called the Translation Lookaside Buffer (TLB) is used inside the MMU to store active translations.

---

## 9. Conclusion
The Memory Management Unit design successfully translates 16-bit virtual addresses into physical frames and enforces memory protection policies using a cycle-accurate hardware implementation. Dynamic page table updates mimic operational interfaces between a CPU core and an operating system kernel. The design compiles cleanly and is ready for simulation and physical board testing on the Xilinx Basys3 FPGA platform.
