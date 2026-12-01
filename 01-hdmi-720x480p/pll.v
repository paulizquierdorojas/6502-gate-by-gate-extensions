// --------------------------------------------------------------------------------
// Adjusted for the Extension to HDMI 720x480p @ 60Hz
// --------------------------------------------------------------------------------
// The pll is used to generate a synchronized clock @ 27MHz and 135 MHz 
// --------------------------------------------------------------------------------
//
// Chapter 23 uses the pll from chapter 5.
// Chapter 5: the two clocks of the picture. This is the pll from chapter 4 with
// two more outputs: the fast clock, which chapter 4 kept to itself, and locked.

module pll (
    input  wire clk,            // the board's 27 MHz clock
    output wire pixel_clk,      // also 27 MHz (from the PLL) for HDMI Mode 720 x 480p @ 60 Hz
    output wire fast_clk,       // 135 MHz: five ticks for each pixel
    output wire locked          // 1 once the PLL has settled on its frequency
);
    // First step: 27 MHz, do not devide and multiplied by 5, gives 135 MHz.
    rPLL #(
        .FCLKIN    ("27"),      // the frequency that comes in, in MHz
        .IDIV_SEL  (0),         // don't divide
        .FBDIV_SEL (4),         // multiply by 5
        .ODIV_SEL  (4)          // keeps the PLL's own oscillator in its range
    ) multiply (
        .CLKIN    (clk),
        .CLKOUT   (fast_clk),
        .LOCK     (locked),
        // The inputs we do not use are tied to 0...
        .RESET    (1'b0),
        .RESET_P  (1'b0),
        .CLKFB    (1'b0),
        .FBDSEL   (6'b000000),
        .IDSEL    (6'b000000),
        .ODSEL    (6'b000000),
        .PSDA     (4'b0000),
        .DUTYDA   (4'b0000),
        .FDLY     (4'b0000),
        // ...and the outputs we do not use are left unconnected.
        .CLKOUTP  (),
        .CLKOUTD  (),
        .CLKOUTD3 ()
    );

    // Second step: 135 MHz divided by 5 gives again 27 MHz (but synchronized).
    CLKDIV #(
        .DIV_MODE ("5")
    ) divide (
        .HCLKIN (fast_clk),
        .RESETN (locked),       // held at rest until the PLL has settled
        .CALIB  (1'b0),
        .CLKOUT (pixel_clk)
    );
endmodule
