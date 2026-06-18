# Timing constraint: tell the tools the clock is 27 MHz (period 37.037 ns).
# Not strictly required for this slow design, but it's good practice and lets
# Place & Route report real timing margins.
create_clock -name clk -period 37.037 [get_ports {clk}]
