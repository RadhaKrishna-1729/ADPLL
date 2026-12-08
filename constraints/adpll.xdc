###############################################################################
# ADPLL Timing Constraints (SDC / XDC)
# Top module: top_module
#
# TARGET SPECIFICATIONS:
#   - clk_ref   = 10 MHz  (100.000 ns period) -> External reference clock
#   - clk_adpll = 200 MHz (5.000 ns period)   -> Internal DCO clock output
###############################################################################

set REF_PERIOD       100.000   ;# clk_ref period, ns  (10 MHz)
set DCO_PERIOD         5.000   ;# clk_adpll nominal period, ns (200 MHz)

###############################################################################
# 1. Primary / Autonomous Clocks
###############################################################################

create_clock -name clk_ref -period $REF_PERIOD [get_ports clk_ref]

# Matches ring_osc/f_dco exactly
create_clock -name clk_adpll -period $DCO_PERIOD \
    [get_pins -hierarchical -filter {NAME =~ *ring_osc/f_dco}]

###############################################################################
# 3. Generated Clocks (Feedback Divider Domain)
###############################################################################

create_generated_clock -name clk_fdbck \
    -source [get_pins -hierarchical -filter {NAME =~ *ring_osc/f_dco}] \
    -divide_by 20 \
    [get_pins my_part1_and_part2/my_part_1/pfd/clk_fdbck]

###############################################################################
# 2. Break Combinational Loop inside Ring Oscillator for STA
###############################################################################

set_disable_timing [get_cells -hierarchical -filter {NAME =~ */ring_osc/buff*}]
set_disable_timing [get_cells -hierarchical -filter {NAME =~ */ring_osc/chain*/inv*}]

###############################################################################
# 4. Clock Groups & Asynchronous Domains
###############################################################################

# clk_ref and clk_adpll are phase-unaligned at startup / asynchronous
set_clock_groups -name async_pll_domains -asynchronous \
    -group {clk_ref} \
    -group {clk_adpll clk_fdbck}

###############################################################################
# 5. Domain-Crossing & Delay Models
###############################################################################

set_false_path -from [get_clocks clk_ref] -to [get_pins */tdc/*]
set_false_path -from [get_clocks clk_fdbck] -to [get_pins */tdc/*]

if {[llength [get_cells -quiet delayed_adpll_delay_model]] > 0} {
    set_disable_timing [get_cells delayed_adpll_delay_model]
}

###############################################################################
# 6. Clock Uncertainty / Jitter
###############################################################################

set_clock_uncertainty -setup 0.200 [get_clocks clk_ref]
set_clock_uncertainty -hold  0.050 [get_clocks clk_ref]

set_clock_uncertainty -setup 0.150 [get_clocks clk_adpll]
set_clock_uncertainty -hold  0.050 [get_clocks clk_adpll]

set_clock_uncertainty -setup 0.150 [get_clocks clk_fdbck]
set_clock_uncertainty -hold  0.050 [get_clocks clk_fdbck]

###############################################################################
# 7. Multicycle Paths
###############################################################################

set_multicycle_path -setup 2 -from [get_pins */fracacc/*] -to [get_pins */freq_div/N_un*]
set_multicycle_path -hold  1 -from [get_pins */fracacc/*] -to [get_pins */freq_div/N_un*]

###############################################################################
# 8. I/O Constraints
###############################################################################

# Output port constraints (if clk_adpll is routed to an external FPGA pin)
set_false_path -to [get_ports clk_adpll]

###############################################################################
# End of Constraints
###############################################################################