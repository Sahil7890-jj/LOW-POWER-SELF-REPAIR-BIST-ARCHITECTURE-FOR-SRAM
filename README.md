# Low-power self-test and repair for SRAM

The design tests four 64-byte banks at startup, maps faulty words to healthy spare words and checks the repaired memory before allowing host traffic. This is a simulation-tested RTL prototype. FPGA implementation and power measurements remain open.

## Run the regression

From a PowerShell session with Vivado Simulator on PATH, run `./scripts/run_xsim.ps1`. The script builds in build/ and checks the final PASS marker. The SystemVerilog testbench injects physical faults by hierarchical simulation access. Exclude test/ from synthesis.

Use the six source files in sim/rtl.f, include directory src/include and top module **lp_bisr_top**. The bare Verilog top needs a board wrapper and pin constraints for hardware. Leave LP_XILINX undefined for portable synchronous enables. The optional 7-series clock buffer path has not been tested here.

## Interface

1. Assert synchronous active-high rst across a rising clock edge. Deassert it and pulse start for one clock. Testing destroys memory contents. Reset or a new run clears the volatile repair map.
2. Wait for done. Check ready before issuing a transaction. Overflow indicates spare exhaustion. A failure during the final check asserts verify_failed. Either failure blocks host access.
3. Present user_en, user_addr and user_we for a rising edge. For writes supply user_wdata. For reads sample user_rdata with user_rvalid after that edge. Requests to reserved addresses 254 and 255 raise user_error.
4. At the default width, addresses 0 through 253 each store one byte. The fixed two spare words replace whole addresses. This does not implement column repair, permanent fuse programming or data recovery.

## Architecture

- src/mbist/bist_controller.v implements March C- with 00 and FF backgrounds. It holds the address for a registered read and compare cycle.
- src/bisr/repair_controller.v records two distinct failing addresses and skips faulty spares. The top bypasses remapping during discovery and enables it for verification and host requests.
- src/memory contains the synchronous banks and physical bank decoder. src/power/power_ctrl.v tracks 20 idle and 50 sleep cycles with a saturating counter. Sleep is a logical indication. It does not disconnect the supply.
- src/top.v arbitrates access, sequences spare test, raw scan and post-repair verification, then reports status.

Adapted from the project source LP_SRAM_BISR.v. The earlier 32-word repair example and separate autoMBIST simulation models are references with different interfaces. Do not compile them alongside this source list.

See [test plan](docs/test_plan.md) and [observed results](reports/simulation/xsim.txt).
