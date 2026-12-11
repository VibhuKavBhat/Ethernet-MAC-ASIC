# Ethernet-MAC-ASIC

## 1. Project Overview
Design and verify a modular, synthesizable **1 Gbps Ethernet MAC IP** (IEEE 802.3) for an SoC, targeting both **FPGA bring-up** and **low-power ASIC physical design (PD)**.

- **PHY-Side Boundary:** Abstracted at the synchronous **8-bit, 125 MHz** MAC/RGMII boundary (ODDR/IDDR primitives are treated as an external wrapper so core RTL remains portable across FPGA and ASIC flows).
- **System-Side Boundary:** High-speed **32-bit AXI4-Stream** data path + **32-bit AXI4-Lite** control/status register (CSR) bus + **interrupt** output.
- **Async FIFOs (TX & RX):** Black-box boilerplate is provided in [`rtl/common/`](rtl/common/) . Full CDC FIFO RTL implementation is deferred until CDC is taught in person.
- **Out of Scope for v1 (Deferred to v2):** MDIO master bridge for external PHY register access.

---

## 2. Clock & Reset Domains
The MAC spans **three asynchronous clock domains**, each requiring a 2-FF reset synchronizer for active-low `rst_n`:

| Domain | Frequency | Responsibility |
| :--- | :--- | :--- |
| `axi_clk` | System clock (e.g., 50–200 MHz) | AXI4-Stream interfaces, AXI4-Lite CSRs, TX FIFO write side, RX FIFO read side |
| `tx_clk` (`Clk_int`) | 125 MHz (local PLL/crystal) | TX FIFO read side, TX data path / Framer FSM, TX CRC-32, RGMII TX wrapper |
| `rx_clk` (`Clk_ext`) | 125 MHz (recovered by PHY) | RGMII RX wrapper, RX data path / Deframer FSM, Address Filter, RX CRC-32, RX FIFO write side |

---

## 3. Architecture & Interfaces to Define
Before writing RTL, the team must collaboratively define and freeze the exact module boundaries, register map, and protocol behavior in:
- [`docs/INTERFACES.md`](docs/INTERFACES.md) — Top-level and inter-module port tables, timing diagrams, and handshake rules.
- [`docs/REG_MAP.md`](docs/REG_MAP.md) — AXI4-Lite CSR address map, bitfields, reset values, and access types.

### Key Areas Each Subteam Must Specify
1. **PHY / RGMII Wrapper Boundary (8-bit, 125 MHz):** TX and RX data, control/valid, clock, and error signaling (including `tx_er` / `rx_er`).
2. **System Boundary (`axi_clk`):** 32-bit AXI4-Stream TX slave & RX master interfaces, 32-bit AXI4-Lite CSR slave, and interrupt behavior.
3. **Core CSRs:** MAC address configuration, enable/reset/test controls, interrupt enable/status, and debug/MIB counters.
4. **Data Path & Design Tradeoffs:**
   - IEEE 802.3 framing, preamble/SFD, padding, FCS (CRC-32), and Inter-Packet Gap (IPG).
   - Where and how **32-bit ↔ 8-bit width conversion** and byte ordering are handled across the `axi_clk` and 125 MHz domains.
   - Frame buffering, error handling, and flow-control behavior on both TX and RX paths.

---

## 4. Team Split & Ownership
- **Shriram:** PHY (theory only), System Architect (finalizes [`docs/INTERFACES.md`](docs/INTERFACES.md)), Top-level integration (`mac_top.sv`), Reset Synchronizers.
- **Ira:** AXI4-Stream wrappers (interfacing with the mentor-defined FIFO black-boxes).
- **Mihir:** AXI4-Lite slave + CSR register bank ([`docs/REG_MAP.md`](docs/REG_MAP.md)) + interrupt logic + config/counter CDC synchronizers.
- **Shobhit:** Parallel 8-bit CRC-32 engine, Microarchitecture diagram.
- **Faaiz:** TX & RX Packet FSMs, 48-bit RX Address Filter.
- **Mentors (Vibhu & Shamit):** Provides TX/RX Async FIFO black-box interfaces now; guides FIFO CDC RTL implementation and low-power ASIC PD tradeoffs later.

---

## 5. Repository Layout & Workflow
See [`docs/CONTRIBUTING.md`](docs/CONTRIBUTING.md) for full Git, Vivado/simulator, and PR rules.

- **Layout:** `docs/`, `assignments/01_fsm/<name>/`, `rtl/{tx,rx,common,axi}/`, `verif/`, `pd/`.
- **Branching:** One working branch per assignment/module (`assign/...`, `feat/...`); push freely during development, open a PR into `main` at milestones.
- **Verification:** Every RTL module requires a standalone, self-checking unit testbench (using procedural `if (actual !== expected) $error(...)` checks and a clear `PASS`/`FAIL` summary so it runs cleanly across any simulator).
- **Cleanliness:** Never commit tool-generated build, simulation, or waveform artifacts.

---

## 6. Immediate Next Steps
1. Review the **TX/RX Async FIFO black-box interfaces** in [`rtl/common/`](rtl/common/).
2. Hold the **initial black-box review meeting**, where each member presents their block's clock domain, port table, key design choices, and edge cases.
3. Lock [`docs/INTERFACES.md`](docs/INTERFACES.md) and [`docs/REG_MAP.md`](docs/REG_MAP.md) before RTL coding begins.
