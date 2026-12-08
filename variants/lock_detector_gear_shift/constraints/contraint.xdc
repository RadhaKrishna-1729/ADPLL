###############################################################################
# ADPLL Timing Constraints (SDC)
# Top module: top_module
#
# ASSUMPTIONS (edit to match your actual silicon/testbench targets):
#   - clk_ref  = 100 MHz  (10.000 ns period)      -> derived from N_int=20 (5'b10100)
#   - clk_adpll ~ 2.025 GHz (0.4938 ns period)     -> N.frac = 20.25 (N=20, frac=0.25)
#     (ring_osc comment marks CENTER_IDX as "2GHz" center; frac accumulator
#      dithers N between 20 and 21 to average 20.25)
#   - Update REF_PERIOD / DCO_PERIOD below once real target frequencies are known.
###############################################################################

set REF_PERIOD   10.000    ;# clk_ref period, ns  (100 MHz)
set DCO_PERIOD    0.494    ;# clk_adpll nominal period, ns (~2.025 GHz)
set DCO_PERIOD_MIN 0.450   ;# fastest expected DCO period across DWC range, ns
set DCO_PERIOD_MAX 0.550   ;# slowest expected DCO period across DWC range, ns

###############################################################################
# 1. Primary / autonomous clocks
###############################################################################

# Reference clock - real external clock into the top level
create_clock -name clk_ref -period $REF_PERIOD [get_ports clk_ref]

# clk_adpll is NOT a generated clock in the normal sense: it's the output of a
# free-running ring oscillator built from a combinational NOT-gate loop
# (ring_osc.RO / feedback_tap / buff). STA tools cannot derive its frequency
# from combinational delay analysis of a cyclic net, so it must be declared
# directly as a clock at its source pin, with min/max period corners to model
# DCO gain (dwc) variation.
create_clock -name clk_adpll -period $DCO_PERIOD [get_ports clk_adpll]

# If your tool supports it, also constrain the internal oscillator node
# directly (some flows require the clock defined at the actual free-running
# net rather than only at the top-level output port):
# create_clock -name ring_osc_int -period $DCO_PERIOD \
#     [get_pins my_part1_and_part2/ring_osc/f_dco] -add

###############################################################################
# 2. Break the combinational feedback loop inside ring_osc for STA
#    (RO is a 511-bit chain of inverters, tap fed back into RO[0] via `buff`)
###############################################################################

# Disable timing through the feedback buffer so the tool does not attempt to
# trace a combinational cycle through the inverter ring.
set_disable_timing [get_cells */ring_osc/buff]

# Also disable timing arcs through the inverter chain itself, since it is a
# self-oscillating structure, not a synthesizable/timeable logic path.
set_disable_timing [get_cells */ring_osc/chain*/inv]

###############################################################################
# 3. Generated / divided clocks
###############################################################################

# clk_fdbck is produced by freqDivIntN dividing clk_adpll by a
# dithered integer (~20.25 average). Because the divide ratio is
# fractionally dithered (not a fixed integer), most tools cannot express it
# as a clean create_generated_clock -divide_by. Two options:
#
# Option A (simple / conservative): declare clk_fdbck as an independent
# clock at ~REF_PERIOD and treat it as asynchronous to clk_adpll (see below).
create_clock -name clk_fdbck -period $REF_PERIOD \
    [get_pins my_part1_and_part2/my_part_1/pfd/clk_fdbck] -add

# Option B (if your tool supports edge lists / multiplier syntax for
# fractional-N dividers), model as a generated clock instead of Option A:
# create_generated_clock -name clk_fdbck_gen \
#     -source [get_ports clk_adpll] \
#     -divide_by 20 \
#     [get_pins .../freq_div/divCLK] -add \
#     -master_clock clk_adpll

###############################################################################
# 4. Clock groups - the PLL reference domain and the DCO/feedback domain are
#    fundamentally asynchronous to each other (that's the whole point of a
#    PLL: clk_ref and clk_adpll free-run independently until locked). The
#    PFD/TDC (Part_1) is specifically designed to safely compare async
#    edges; do not let STA report false setup/hold violations across this
#    boundary.
###############################################################################

set_clock_groups -name async_pll_domains -asynchronous \
    -group {clk_ref} \
    -group {clk_adpll clk_fdbck}

###############################################################################
# 5. Domain-crossing paths that must be treated as false paths / max-delay
#    (metastability handled architecturally by PFD/TDC, not by a sync FF pair)
###############################################################################

# TDC (Time-to-Digital Converter) samples the raw phase difference between
# clk_ref and clk_fdbck edges - inherently asynchronous by design.
set_false_path -from [get_clocks clk_ref] -to [get_pins */tdc/*]
set_false_path -from [get_clocks clk_fdbck] -to [get_pins */tdc/*]

# customreg captures the DCW (digital control word) on a delayed version of
# clk_adpll, sourced from the PIC output which is itself clocked by clk_ref.
# This is an intentional async crossing into the DCO tuning path.
set_false_path -from [get_clocks clk_ref] -to [get_pins assdf/CLK]

# The #10 delay buffer used to generate delayed_adpll is a simulation-only
# timing model, not synthesizable logic - exclude it from static timing.
set_disable_timing [get_cells delayed_adpll_delay_model] 2>/dev/null || true

###############################################################################
# 6. Clock uncertainty / jitter
###############################################################################

# Reference clock: assume a clean external oscillator
set_clock_uncertainty -setup 0.050 [get_clocks clk_ref]
set_clock_uncertainty -hold  0.020 [get_clocks clk_ref]

# DCO output: ring oscillators have significant period jitter - model
# generously until real silicon jitter data (from the ring_osc's 511-stage
# chain sensitivity) is available.
set_clock_uncertainty -setup 0.030 [get_clocks clk_adpll]
set_clock_uncertainty -hold  0.015 [get_clocks clk_adpll]

set_clock_uncertainty -setup 0.030 [get_clocks clk_fdbck]
set_clock_uncertainty -hold  0.015 [get_clocks clk_fdbck]

###############################################################################
# 7. Multicycle / max-delay for the fractional accumulator + fine-tuning path
#    (fracaccgated -> fracOUT -> finalN -> freqDivIntN.N_un): this only needs
#    to settle before N updates at feedback-clock rate, not every FASTCLK edge.
###############################################################################

set_multicycle_path -setup 2 -from [get_pins */fracacc/*] \
    -to [get_pins */freq_div/N_un*]
set_multicycle_path -hold  1 -from [get_pins */fracacc/*] \
    -to [get_pins */freq_div/N_un*]

###############################################################################
# 8. I/O delays
###############################################################################

# clk_ref is used purely as a clock; no data I/O delay needed on it.
# clk_adpll is an output-only oscillator port, driven internally.
set_output_delay -clock clk_adpll 0.0 [get_ports clk_adpll]

###############################################################################
# 9. Case analysis / don't-care (adjust to your reset/init scheme)
###############################################################################

# customreg, register, and accumulator instances initialize via `initial`
# blocks (simulation-only). If your target is an ASIC/FPGA flow, add
# explicit reset constraints or set_case_analysis on any POR/init signals
# here once a real reset net exists in the netlist.

###############################################################################
# End of constraints
###############################################################################
