# Extension to HDMI Mode 720 x 480p @ 60 Hz

Yves Robert's original design uses the 640 x 480 @ 60 Hz HDMI / DVI mode. With the computer's 320 x 200 pixel screen, this creates a top and bottom border.  

This extension enhances the computer to the **720 x 480p @ 60 Hz HDMI / DVI mode**. This will then also display a left and right border. All borders have a width/height of 40 HDMI pixels and 20 logical computer pixels.  
(_This mimics the look of the Commodore 64 back in the day._)

As this HDMI mode requires a 27 MHz instead of a 25.2 MHz pixel clock and the computer/CPU runs with the stepped-down pixel clock, the resulting computer / **6502 CPU** will run faster — **@ 13.5 MHz** instead of 12.6 MHz. Subsequently, some timing adjustments need to be applied.

## Apply extension

Simply copy these Verilog files to your Chapter 23-based source code from [Yves Robert's repository](https://github.com), overwriting the existing ones.  
Synthesize and flash the board, and enjoy the 720x480p HDMI mode (_with left and right borders_).

You can also apply the changes yourself by following the changelog.

## Changelog

5 Verilog files need to be adjusted to apply the change.

### The PLL - `pll.v`

Instead of requiring a 25.2 MHz pixel clock, the 720 x 480p @ 60 Hz HDMI mode runs with a 27 MHz pixel clock.  
This is the exact frequency of the board's clock. We still require an additional 5x faster clock for the HDMI signal serialization.  
To produce two synchronized clocks, we need to use the board's PLL.

Instead of dividing the board's clock by 3, multiplying it by 14, and finally dividing it with the board's clock divider (`CLKDIV`) by 5 (_27 MHz -> 25.2 MHz & 126 MHz_), we simply multiply with the PLL by 5 and divide with the clock divider by 5 again, resulting in a synchronized `pixel_clock` of 27 MHz and a fast clock of 135 MHz.

### The Raster - `raster.v`

As the raster creates (_from the pixel clock_) the `x` and `y` signals as well as the synchronization signals `hsync`, `vsync`, and `visible` for the HDMI / DVI picture, it requires the biggest change.  
The numbers for all the porches and the overall width need to be adjusted.

### The Display - `display.v`

In the display module, we only need to consider that the raster will create `x` values between `0..858` (or `0..720` in the visible window), and similar to the `y` value, we need to account for the (_left_) border.  
Furthermore, the definition of `in_window` needs to consider the actual `x` value as well, as we now have left and right borders.

The rest of the file remains unchanged.

### The Receiver - `receiver.v`

The receiver uses the pixel clock (_counting the ticks_) to approximate the required 115,200 baud serial transfer rate.  
As the pixel clock is now running @ 27 MHz instead of 25.2 MHz, the number of ticks to count needs to be adjusted from `219` to `234` ticks.

### The Transmitter - `transmitter.v`

The transmitter uses the pixel clock (_counting the ticks_) to approximate the required 115,200 baud serial transfer rate.  
As the pixel clock is now running @ 27 MHz instead of 25.2 MHz, the number of ticks to count needs to be adjusted from `219` to `234` ticks.

## Test-related changes

5 test related Verilog files need to be adjusted to accommodate for the change.

### The Mac - `mac.v`

This file is for the test benches only, simulating the host computer connecting to our 6502 FPGA computer over serial.  
It needs to be adjusted to account for the changed timing.  
Only one number needs to be changed: `BIT = 9375;` instead of `8746` — because the pixel clock on the board now runs @ 27 MHz.

### The CH9350 - `ch9350.v`

This file is for the test benches only, simulating the keyboard connected to our 6502 FPGA computer sending the USB key frames over serial.  
It needs to be adjusted to account for the changed timing.  
Only one number needs to be changed: `BIT = 9375;` instead of `8746` — because the pixel clock on the board now runs @ 27 MHz.

### The Frame Test Bench - `frame_tb.v`

This test bench verifies the generated HDMI frame pixel by pixel and writes it to `frame.bmp`.  
It needs to be updated to account for the new 720 x 480 resolution (`720` instead of `640` in the BMP header and pixel checks), the 40-pixel left and right borders (`x_before < 40 || x_before >= 680`), and the new line width of `858` ticks (`858 * 525 + 1` per frame).

### The Keyboard Test Bench - `keyboard_tb.v`

This test bench simulates keyboard input and verifies the serial output of the computer.  
Its internal UART receiver bit duration needs to be updated from `8746` to `9375` ns (_plus updating the displayed clock frequency from `12.6e6` to `13.5e6` in the log output_).

### The Serial Test Bench - `serial_tb.v`

This test bench directly tests `transmitter.v` and `receiver.v` at the tick level.  
The expected transmitter bit duration needs to be updated from `219` to `234` ticks (`2340` ticks per 10-bit frame), and the simulated receiver bit duration needs to be updated from `8750` to `9375` ns.