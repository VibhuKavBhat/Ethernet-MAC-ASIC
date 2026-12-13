# Ethernet-MAC-ASIC

## 1. Project Overview
Design and verify a modular, synthesizable **1 Gbps Ethernet MAC IP** (IEEE 802.3) for an SoC, targeting both **FPGA bring-up** and **low-power ASIC physical design (PD)**.

The Ethernet MAC sits between the SoC System bus and the external Ethernet PHY.

- **PHY-Side Boundary (8-bit, 125 MHz GMII):** The MAC talks to the Ethernet PHY over a standard 8-bit, 125 MHz bus called GMII with separate TX and RX paths. On an actual FPGA board, an external wrapper uses ODDR/IDDR primitives (simple I/O blocks that convert between 4-bit double-data-rate board pins and our 8-bit single-data-rate bus). Keeping that outside our core keeps the MAC RTL clean and portable across both FPGA and ASIC flows.
- **System-Side Boundary (`axi_clk`):**
  - **32-bit AXI4-Stream** for high-speed packet data (TX into the MAC, RX out of the MAC).
  - **32-bit AXI4-Lite** for reading and writing control and status registers.
- **TX & RX FIFOs:** Ready-to-use Verilog FIFO black-boxes are provided in `rtl/common/` to safely bridge the system clock and the 125 MHz PHY clocks. We will build the internals of these multi-clock FIFOs together later once we cover CDC in person.


---

## 2. Clock & Reset Domains
The MAC runs across three separate clock domains, with an active-low reset (`rst_n`) synchronized into each domain using a basic 2-FF reset synchronizer:

| Clock | Frequency | Modules/Blocks |
| :--- | :--- | :--- |
| `axi_clk` | System clock (50-200 MHz) | AXI4-Stream TX & RX blocks, AXI4-Lite Register Bank, TX FIFO write side, RX FIFO read side |
| `tx_clk` | 125 MHz (local clock) | TX FIFO read side, TX FSM, TX CRC-32, TX GMII outputs |
| `rx_clk` | 125 MHz (from PHY) | RX GMII inputs, RX FSM, Address Filter, RX CRC-32, RX FIFO write side |

---

## 3. Register Map
Once our MAC is running on an FPGA or chip, software (C code running on a processor) still needs a way to configure it and check how it is doing without changing the hardware.

We do this using **memory-mapped registers** (a Register Map). Each register sits at a fixed address offset (like `0x00`, `0x04`, `0x08`), just like variables in memory. When software writes to an address over AXI4-Lite, it flips control bits inside our hardware (for example, turning TX on/off or setting the MAC address). When software reads an address, it gets live status or packet/error counts back.  **This is also called MMIO.**

---

## 4. Architecture & Interfaces to Define
Before writing RTL, we must fill out a shared **Interface & Register Spec Worksheet** [linked here](https://docs.google.com/document/d/15zJJ0leEkO9TQmNVk0xqE9tBMYCH6i3WYBuvMOPmtw0/edit?usp=sharing) and freeze two files in the repo:

- `docs/INTERFACES.md`: Exact port tables (signal names, widths, directions, clocks, and handshake notes) for every block.
- `docs/REG_MAP.md`: The complete list of control and status registers (address offsets, bitfields, reset values, and read/write rules).

---

## 5. Team Split & Ownership
- **Shriram:** PHY interface (theory), Top-Level Integrator (`mac_top.v`), coordinating and maintaining `docs/INTERFACES.md`.
- **Ira:** AXI4-Stream TX & RX blocks (interfacing with the provided FIFOs) + general bus protocol theory.
- **Mihir:** AXI4-Lite slave + Control & Status Register bank (`docs/REG_MAP.md`).
- **Shobhit:** Parallel 8-bit CRC-32 engine + overall Microarchitecture Block Diagram.
- **Faaiz:** TX & RX Packet FSMs + 48-bit RX Address Filter.
- **Mentors (Vibhu & Shamit):** Provided TX/RX FIFO black-boxes in `rtl/common/`, design reviews, verification guidance, and ASIC physical design flow.

**There are a few problems listed in the linked document which we want y'all to think about and come with possible solutions before the meet on 15th. These will highly affect your design decisions.**

---

## 6. Curated Starter Resources
Instead of digging through extensive documentation or blindly trusting AI code, start with these references for your block. This is BY NO MEANS EXHAUSTIVE. You are highly encouraged to read beyond this to improve your understanding and make thoughtful design decisions:

### PHY & Top-Level Integration
- [TI DP83867IR/CR Gigabit Ethernet PHY Datasheet](https://www.ti.com/lit/ds/symlink/dp83867ir.pdf): Focus on the GMII and RGMII interface descriptions and timing diagrams to see how the 8-bit SDR boundary maps to board-level 4-bit DDR pins.

### AXI4-Stream & Bus Handshakes
- [AMD/Xilinx Vivado AXI Reference Guide (UG1037)](https://www.amd.com/content/dam/xilinx/support/documents/ip_documentation/axi_ref_guide/latest/ug1037-vivado-axi-reference-guide.pdf): Read Chapter 1 (overview of AXI4, AXI4-Lite, and AXI4-Stream) and the AXI4-Stream sections covering `TVALID`/`TREADY`, `TLAST`, and `TKEEP`.
- [ZipCPU: Building a Skid Buffer for AXI Processing](https://zipcpu.com/blog/2019/05/22/skidbuffer.html): Clear breakdown of the `VALID`/`READY` handshake rules and how to handle backpressure cleanly without losing data.

### AXI4-Lite & Control/Status Registers
- [Real Digital: AXI4-Lite Interface Guide](https://www.realdigital.org/doc/a9fee931f7a172423e1ba73f66ca4081): Start here for a walkthrough of all 5 AXI4-Lite channels (`AW`, `W`, `B`, `AR`, `R`) and read/write handshakes.
- [ZipCPU: Building an AXI-Lite Slave the Easy Way](https://zipcpu.com/blog/2020/03/08/easyaxil.html): Practical guide to writing an AXI4-Lite register slave in Verilog.
- [AMD/Xilinx AXI Ethernet Lite MAC Register Space (PG135)](https://docs.amd.com/r/en-US/pg135-axi-ethernetlite/Register-Space): Good reference for how an AXI4-Lite Ethernet IP structures address offsets, bitfields, and reset values.

### Parallel 8-bit CRC-32
- [Sunshine2k: Understanding and Implementing CRC](https://www.sunshine2k.de/articles/coding/crc/understanding_crc.html): A visual explanation of polynomial division, bit reflection, initial values, and final XOR for IEEE 802.3 CRC-32 (`0x04C11DB7`).
- [Sunshine2k Online CRC Calculator](https://www.sunshine2k.de/coding/javascript/crc/crc_js.html): Use this to generate test vectors and verify your CRC outputs.


### Ethernet Frames & TX/RX FSMs
- [FPGA4Fun: How Ethernet Works](https://www.fpga4fun.com/10BASE-T1.html): Quick primer on Ethernet frames, preamble/SFD, MAC addressing, and full-duplex operation.
- [Alex Forencich's `verilog-ethernet` Repo](https://github.com/alexforencich/verilog-ethernet): Production-grade open-source 1G Ethernet MAC reference (`axis_gmii_tx`, `axis_gmii_rx`, `eth_mac_1g`). Use this strictly to understand how designs structure framing, padding, FCS, and IPG states, not to copy-paste 🙏

---

## 7. Repository Layout & Workflow
Check `docs/CONTRIBUTING.md` for full Git and PR guidelines.

- **Folders:** `docs/`, `assignments/01_fsm/<name>/`, `rtl/{tx,rx,common,axi}/`, `verif/`, `pd/`.
- **Vivado Project Setup (`build_project.tcl`):** Never commit `.xpr` files or Vivado build folders. To set up or rebuild the Vivado project cleanly from the tracked RTL and testbench files, run `build_project.tcl` inside Vivado (or run `vivado -mode batch -source build_project.tcl` from your terminal).
- **Branching:** Use one branch per assignment or module (`assign/...`, `feat/...`) and open a PR into `main` at milestones.
- **Verification:** Every RTL module needs a standalone, self-checking testbench (automated `if (actual !== expected)` checks with a clear `PASS` / `FAIL` summary) so it runs cleanly on any simulator. We will also do a short verification walkthrough right after locking the interfaces.
- **Cleanliness:** Never commit build outputs, `.vcd` dumps, or simulation binaries.

---

## 8. Immediate Next Steps
1. Check the Verilog FIFO black-box ports in `rtl/common/`.
2. Read the starter resources for your block and fill in your empty port table in the shared Google Doc before **Dec 15** (coordinate with Shriram on connecting signals and with Mihir on any control/status bits your block needs).
3. Meet on **Dec 15** to walk one packet end-to-end, settle the open design questions, demo `build_project.tcl`, and freeze `docs/INTERFACES.md` and `docs/REG_MAP.md` before coding starts.
