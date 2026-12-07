# Contributing to Ethernet MAC IP

Hi. To keep our RTL, testbenches, and future physical design (PD) files clean and conflict free, follow these guidelines for every assignment and feature pls.

---

## 1. Keep the Repo Clean

This repository tracks **source files and scripts only**, never tool-generated artifacts.

**Do NOT commit:**
- **Vivado / IDE files:** `.xpr`, `.cache/`, `.runs/`, `.hw/`, `.ip_user_files/`, `.sim/`, `.Xil/`, `.jou`, `.log`, `.str`
- **Simulation outputs:** `*.vcd`, `*.fsdb`, `*.shm/`, `xcelium.d/`, `simv*`, `csrc/`, `obj_dir/`, `*.vvp`
- **OS / Editor junk:** `.DS_Store`, `Thumbs.db`, `.vscode/`

If your `git status` shows generated build or simulation folders, do not run `git add .` blindly. Add them to `.gitignore` or delete them before committing.

---

## 2. Git & Branching Workflow

Direct pushes to `main` are not allowed. Every submission must go through a **Pull Request (PR)**.

1. **Sync with `main` before starting:**
   ```bash
   git checkout main
   git pull origin main
   ```
2. **Create a dedicated branch:**
   - For assignments: `git checkout -b assign/01-fsm-<your-name>`
   - For MAC RTL modules: `git checkout -b feat/<module-name>` (e.g., `feat/crc32`, `feat/tx-framer`)
   - For bug fixes: `git checkout -b fix/<short-description>`
3. **Commit small, clear changes:**
   ```bash
   git add <specific-files>
   git commit -m "feat(tx): implement preamble and SFD states"
   ```
4. **Push and open a PR:**
   ```bash
   git push -u origin <your-branch-name>
   ```
   Open a Pull Request into `main` on GitHub and request a review.

---

## 3. Submitting Assignments

Place all assignment work inside your own subfolder under `assignments/` so nobody runs into merge conflicts:

```text
assignments/
└── 01_fsm/
    └── <your_name>/
        ├── fsm.sv
        ├── tb_fsm.sv
        └── waveform.png   # Screenshot of passing simulation
```

Do not place assignment files inside `rtl/` or `tb/`.

---

## 4. Hardware Developer Workflow (RTL & EDA Tools)

Whether you are simulating with open-source tools (Icarus/Verilator), Cadence Xcelium, or Vivado, **source files must always live in `rtl/` and `tb/`**.

### Adding New Hardware Files
Do **not** use an IDE's "Create File" wizard (such as Vivado's), as it often buries files inside ignored project directories.

1. Create your new `.sv` / `.v` file directly in the appropriate folder (`rtl/tx/`, `rtl/rx/`, `rtl/common/`, `rtl/axi/`, or `tb/`) using VS Code or your text editor.
2. **If using a filelist / Makefile:** Add your new file's relative path to the corresponding `.f` filelist.
3. **If using Vivado:**
   - Click **Add Sources -> Add Files** and select your file from `rtl/` or `tb/`.
   - **CRITICAL:** Uncheck *"Copy sources into project"* before clicking Finish.
   - Before committing, update the build script in the Vivado Tcl Console so teammates can rebuild the project cleanly:
     ```tcl
     write_project_tcl -force scripts/build_project.tcl
     ```

### Rebuilding Local Projects After `git pull`
Whenever you pull new RTL changes from `main`:
- Delete any local tool cache/build directory (e.g., local Vivado project folder or `sim_build/`).
- Regenerate your local workspace cleanly using the repo's script (e.g., `source scripts/build_project.tcl` in Vivado or `make clean && make`).

---

## 5. RTL & Verification Standards

<!--- **Respect the Interface Contract:** Match the exact module names, port names, bit widths, and reset polarity (`rst_n`, active-low) defined in `docs/interfaces.md` and `docs/register_map.md`. Do not change a shared port without discussing it first.-->
- **No Untested RTL:** Every module PR must include a standalone unit testbench in `tb/` that compiles cleanly with zero latches/errors and passes self-checking assertions.
- **Keep Paths Relative:** Never hardcode absolute paths (e.g., `/home/user/...` or `C:\Users\...`) in scripts, filelists, or testbenches.

---

## 6. Pull Request Checklist

Before requesting a review, confirm:
- [ ] Code is in the right directory (`assignments/` vs. `rtl/` + `tb/`).
- [ ] No generated simulation/Vivado artifacts are included in the commit.
- [ ] Unit testbench runs and passes.
- [ ] Filelists or build scripts are updated if new `.sv`/`.v` files were added.