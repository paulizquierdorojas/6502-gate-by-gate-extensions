# Scrolling and Raster-Interrupts

This extension adds hardware softscroll and rollscroll capabilities to our computer.  
Further raster interrupts are added.

## Concept

### Softscroll

Softscrolling provides smooth pixel-level horizontal and vertical scrolling (`0..7` pixels) of the bitmap and color screen without copying the entire framebuffer every frame. It is controlled via a single 8-bit register at **`$8040`**:
* **Bit 7:** Horizontal / X softscroll enable (`0` = Disabled, `1` = Enabled)
* **Bits 6–4:** Horizontal / X softscroll fine offset (`0..7` pixels)
* **Bit 3:** Vertical / Y softscroll enable (`0` = Disabled, `1` = Enabled)
* **Bits 2–0:** Vertical / Y softscroll fine offset (`0..7` pixels)

#### Hardware vs. Software Responsibilities

* **What the hardware does:** `display.v` shifts the pixel/cell addressing and sprite coordinates smoothly by the fine scroll offset (`0..7` pixels). When horizontal softscroll is enabled, the visible active window is narrowed (`312` pixels / `38` columns instead of `320` pixels / `40` columns) so edge shifts clip cleanly into the border; when vertical softscroll is enabled, the active height is narrowed (`192` pixels / `24` rows instead of `200` pixels / `25` rows) to clip top/bottom edge transitions. Sprites follow softscrolling so their relative position to the scrolled playfield stays consistent.
* **What the software must do:** Scrolling beyond the 7-pixel fine range requires software to shift screen/color cells and insert newly exposed columns or rows (as well as adjust sprite positions where needed):
  * **Left soft scrolling (X softscroll enabled):** Shift screen data 1 column left and add a new column at column `39` on the X scroll transition from `7 -> 0`.
  * **Right soft scrolling (X softscroll enabled):** Shift screen data 1 column right and add a new column at column `0` on the X scroll transition from `0 -> 7`.
  * **Up soft scrolling (Y softscroll enabled):** Shift screen data 1 row up and add a new row at row `24` on the Y scroll transition from `7 -> 0`.
  * **Down soft scrolling (Y softscroll enabled):** Shift screen data 1 row down and add a new row at row `0` on the Y scroll transition from `0 -> 7`.

### Rollscroll

Rollscrolling wraps/rolls the entire `320 x 200` bitmap and color display across screen boundaries in hardware. It is controlled via three 8-bit registers at **`$8041..$8043`**:
* **`$8041` (`ROLSCRL`):**
  * **Bit 7:** Horizontal / X rollscroll enable (`0` = Disabled, `1` = Enabled)
  * **Bit 4:** 9<sup>th</sup> bit (MSB) of the X roll offset (enabling values `256..319`)
  * **Bit 3:** Vertical / Y rollscroll enable (`0` = Disabled, `1` = Enabled)
* **`$8042` (`ROLSCRLX`):** Horizontal X scroll offset low byte (`0..255`, shifting right with wrap-around modulo `320`)
* **`$8043` (`ROLSCRLY`):** Vertical Y scroll offset (`0..199`, shifting down with wrap-around modulo `200`)

Values above `319` (X) or `199` (Y) are clamped to their respective maximums. Unlike softscroll, rollscroll does **not** shift sprites, and when rollscroll is active on an axis, it takes priority over softscroll.

Because rollscroll wraps pixel data across all four directions in hardware, it is primarily intended for graphic effects rather than standard game scrolling.

### Raster Interrupts

Raster interrupts allow 6502 code to synchronize actions (such as raster bars, split-screen effects, or register updates) with a specific horizontal scanline. They are controlled and inspected via registers at **`$8050..$8052`**:
* **`$8050` (`IRQ_CTRL`):**
  * **Bit 0:** Enable / request raster interrupt at the configured line (`1` = Enabled, `0` = Disabled)
  * **Bit 7 (write-only strobe):** Acknowledge / clear a pending raster interrupt (`raster_irq_ack`)
  * **Bit 7 (read):** Reflects `raster_irq_pending` (while bits `6..1` read as `0` and bit `0` reflects `raster_irq_ctrl[0]`)
* **`$8051` (`IRQ_REQ_LINE`):** Target logical scanline (`0..239`) where the raster interrupt triggers
* **`$8052` (`IRQ_CUR_LINE`):** Read-only register returning the current logical scanline (`y >> 1`, clamped to `255`)

For simplicity, the raster line registers use a single byte (`0..255`) rather than representing the full `262.5` logical scanlines of the underlying timing signal. The raster interrupt triggers on even HDMI lines (`y[0] == 0`) at `x == 680` (the end of the visible line / start of H-Blank) when `y[9:1]` matches `IRQ_REQ_LINE`. It remains asserted on `irq_out` while pending and enabled until acknowledged via bit 7 of `$8050`.

## Hardware Changes

The scrolling and raster-interrupt logic spans `board.v`, `computer.v`, and `display.v`.  
`computer.v` decodes the new I/O registers (`$8040..$8043` and `$8050..$8052`) and routes interrupt/scroll signals, `board.v` connects `computer` and `display` (including wiring `raster_irq` into the CPU's `irq` input), and `display.v` implements interrupt generation, frame/line latching, coordinate/address transformation, and a two-stage output pipeline.

### `board.v`

Extended to wire the new scrolling and raster-interrupt signals between `our_computer` and `picture` (`display`):
* Adds wires for `softscroll`, `rollscroll`, `rollscroll_x`, `rollscroll_y`, `raster_irq_ctrl`, `raster_irq_row`, `raster_irq_cur`, `raster_irq_ack`, `raster_irq_pending`, and `raster_irq`.
* Connects `.irq(raster_irq)` to `our_computer` (previously tied to `1'b0`).
* Updates the `display` port connections to pass the scrolling and raster-interrupt signals and uses `visible_out`, `hsync_out`, and `vsync_out` for the TMDS encoders.

### `computer.v`

Adds address decoding and register logic for scrolling and raster interrupts:
* **Scrolling registers (`$8040..$8043`):** `softscroll`, `rollscroll`, `rollscroll_x`, and `rollscroll_y` (`8`-bit registers initialized to `0` and readable/writable on the bus).
* **Raster interrupt registers (`$8050..$8052`):**
  * `$8050`: writes bit 0 into `raster_irq_ctrl[0]` (upper bits cleared to `0`), generates `raster_irq_ack` when bit 7 is written, and returns `{raster_irq_pending, 6'd0, raster_irq_ctrl[0]}` on read.
  * `$8051`: stores `raster_irq_row` (`8` bits) and returns it on read.
  * `$8052`: reads `raster_irq_cur` from `display`.
* Receives `raster_irq_cur` and `raster_irq_pending` from `display`, and sends the scroll and raster IRQ control/ack signals to `display`.

### `display.v`

This module contains the core scrolling, interrupt, and pipeline changes:
* **Interrupt handling:** Computes `raster_irq_cur` from `y[9:1]` (clamped at `255`), latches `raster_irq_pending` at `x == 10'd680` on even HDMI lines when `y[9:1]` matches `raster_irq_row`, clears it on `raster_irq_ack`, and drives `irq_out = raster_irq_pending & raster_irq_enable`.
* **Frame & line latching for scrolling:** Latches `softscroll[7]` and `softscroll[3]` at the start of V-Blank (`x == 0, y == 480`) so window border dimensions do not jump mid-frame, and latches the fine scroll offsets and rollscroll registers at the start of each logical line (`x == 0, y[0] == 0`) so both HDMI lines of a logical row stay consistent.
* **Coordinate & memory addressing:** Applies rollscroll (with priority over softscroll and wrap-around modulo `320` / `200`) or softscroll offset to `scrolled_x` and `scrolled_y`, updates `bitmap_address` and `colors_address`, and shifts bit selection by `scrolled_x[2:0]`.
* **Sprite coordinate alignment:** Adjusts vertical sprite line prefetching (`next_sprite_scan_y`) and horizontal/vertical beam coordinates (`sprite_beam_x`, `sprite_beam_y`) when vertical or horizontal softscroll is active.
* **Two-stage output pipeline:** Introduces a second pipeline stage (`_delayed2` registers) before final layer/color selection and `visible_out` / `hsync_out` / `vsync_out` generation to ease timing closure.

## Kernel Changes

### `monitor.s`

Extends the ROM monitor/kernel to support scrolling initialization and indirect interrupt vectors in RAM:
* Adds address definitions for `SFTSCRL` (`$8040`) and `ROLSCRL` (`$8041`), clearing both to `0` during `reset`.
* Adds indirect jump vectors in upper page 2: `IRQVEC` (`$0280..$0281`) and `NMIVEC` (`$0282..$0283`).
* Initializes `IRQVEC` to `reset` and `NMIVEC` to `nmi` on `reset`, and routes the 6502 hardware vectors (`$FFFA` NMI and `$FFFE` IRQ/BRK) through `nmi_jmp` (`jmp (NMIVEC)`) and `irq_jmp` (`jmp (IRQVEC)`) so user programs can install custom handlers at runtime.

## Conclusion
This implementation adds again substantial logic to be processed in parallel within a single hardware pixel clock tick at 27 MHz.  
Therefore to allow to still run reliably on the Tang Nano 20K FPGA board a second wait cycle was introduced to the `display.v` to decouple the 32-Sprite pixel priority pipeline from the final color decision.  
During synthesis, Yosys / Place & Route reports a maximum frequency of 56.08 MHz on the critical path (_compared to the previous 32.36 MHz_), leaving even more comfortable timing headroom for future extensions.

### Tests

In the examples folder, you can find the 6502 assembly demo `04-sine_rollscrolling_raster.s`, which combines horizontal **rollscrolling** with **raster interrupts** to create an animated sine-wave distortion across a horizontal screen band and a split screen.

![Sine rollscrolling with raster interrupts](../examples/04-scrolling-raster.gif)

#### How the Demo Works
* **Setup (`$0300`):** Initializes `SOFTSCROLL` and `ROLLSCROLL` to `0`, installs the `raster_isr` handler into the indirect vector `IRQVEC` (`$0280/$0281`), configures the first raster interrupt at line `19` (`RASTER_ROW = $13`), enables raster interrupts via `RASTER_CTRL` (`$8050`), and returns cleanly to the monitor prompt.
* **Per-Scanline Raster ISR:** On each triggered raster interrupt, the routine acknowledges the interrupt while keeping it enabled (`lda #$81; sta RASTER_CTRL`), reads `RASTER_CUR` (`$8052`), and steps `RASTER_ROW` (`$8051`) to the next line. Using `LINE_IDX` (masked to `0..127`), it loads the X scroll low byte (`SIN_LOW` at `$0400`) and the 9<sup>th</sup> bit / enable mask (`SIN_HIGH` at `$0480` combined with `$80`) into `ROLLSCROLL_X` (`$8042`) and `ROLLSCROLL` (`$8041`).
* **Band End & Frame Animation:** Once `RASTER_CUR` reaches line `159` (`$9F`), `end_wave` disables rollscrolling (`ROLLSCROLL = $00`) for line `160` onward, advances `PHASE_IDX` to animate the wave from frame to frame, initializes `LINE_IDX` from `PHASE_IDX`, and resets `RASTER_ROW` back to line `19`.