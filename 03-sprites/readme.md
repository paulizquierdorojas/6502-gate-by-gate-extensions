# Sprites

This extension adds 32 monochrome hardware sprites to our computer.

## Concept

A sprite is a freely placeable `16 x 16` pixel area with its own color index into our 16-color palette.

Our screen size is `320 x 200` pixels and has a 20-pixel border around it.  
The sprites can either hide behind the border or be drawn on top of the border.  
Accordingly, the sprites can be positioned horizontally in the range `0..375` and vertically in the range `0..255`. This allows sprites to smoothly enter into the border (_when shown above the border_). They can even be "parked" invisibly at `x = 0` or `y = 0`. When hidden behind the border, they become visible inside the active screen as well (_`x > 20` and `x < 360`, `y > 20` and `y < 240`_).  
Because the X position exceeds 255, a 9<sup>th</sup> bit is required.

<br>Sprites have a well-defined sprite-to-sprite priority: lower sprite numbers are drawn on top of higher numbers. Thus, sprites can overlap and be stacked on top of each other, allowing for multi-color appearances.

<br>Furthermore, a priority relative to foreground bitmap pixels can be defined for each sprite, allowing sprites to hide behind bitmap pixels.

<br>Each of the 32 sprites is controlled by 4 bytes held in corresponding hardware registers.  
For sprite `i` (`0..31`), the registers are located at **`$8D00 + i × 4`**:
* **`+0` (`SPR_PTR`):** Sprite pattern index **`0..95`** (_pointing to address `$9000 + SPR_PTR × 32`_)
* **`+1` (`SPR_ATTR`):**
  * **Bit 7:** `Enable` (`0` = Disabled, `1` = Enabled)
  * **Bit 6:** `Priority` (`0` = Sprite in front of foreground, `1` = Sprite behind foreground)
  * **Bit 5:** `In Border` (`0` = Clipped at active screen border, `1` = Visible in border area)
  * **Bit 4:** `MSB X` (9<sup>th</sup> bit of X position)
  * **Bits 3–0:** `Color Index` (`0..15` in palette)
* **`+2` (`SPR_X`):** X position low byte - combined with `MSB X` -> `0..375`
* **`+3` (`SPR_Y`):** Y position (`0..255`)

<br>Sprite pattern data is stored in the memory area `$9000..$9BFF`, which allows for 96 sprites in total. Each sprite takes 32 bytes: two bytes per row (_16 pixels with MSB left and LSB right_) across 16 rows from top to bottom.  
For this memory area, a dedicated RAM is used. An additional instance of our dual-port `picture_ram.v`, which allows the computer to write and read while the display reads independently.

## Hardware Changes

The main change is implemented within the `display.v` module, which contains the entire sprite processing logic.  
The computer defines the hardware registers and holds the new RAM instance.

Since the sprite control registers as well as the address and data byte of the sprite RAM are needed by the `display.v` module, their wires are are routed through `board.v`.  
Because the sprite hardware registers make up a total of `32 x 4 = 128` bytes, they are passed from `computer.v` through `board.v` to `display.v` as a flattened `1024`-bit bus.

### `board.v`

Extended only to pass the flattened `1024`-bit bus holding the sprite control registers as well as the sprite pattern RAM address and data byte from `computer.v` to `display.v`.

### `computer.v`

128 hardware registers (_`$8D00..$8D7F`_) are added: 4 registers for each of the 32 sprites. They are flattened into a `1024`-bit bus.

An additional instance of `picture_ram.v` is added for the sprite pattern data. Analogous to the bitmap and color RAM, dedicated address and data byte wires are also defined.

Writing to and reading from the registers or sprite RAM is implemented as usual.

### `display.v`

This module contains the main changes of this extension.

First, the flattened bus is decoded into individual wires to implement the sprite processing logic.

The sprite pattern data is not fetched on the fly - like the bitmap and color RAM data - but during the HBlank of the HDMI signal (_lasting 138 ticks_) into a dedicated line buffer.  
For this, a Finite State Machine (FSM) is used, which fetches the sprite pattern data for the next line to be drawn during the HBlank of the preceding line.  
The FSM takes 4 ticks to read the two sprite pattern bytes of a sprite visible on the next line. If all 32 sprites are visible on a line, the FSM takes a total of `128 + 1 = 129` ticks, which fits within the 138-tick HBlank period.  
Because the HDMI signal is halved for our `320 x 200`screen, the FSM runs only on every odd HDMI line and starts with HBlank (_HDMI `x = 720`_). On HDMI line `y = 524` (_at the end of VBlank_), the FSM fetches the sprite pattern data for the first line (_HDMI lines `y = 0`and `y = 1`_).  
This line buffer is then used during the active line to access the sprite pattern data. It is initialized to `0` on `reset`.

During the processing of each HDMI pixel in `display.v`, a render pipeline runs to prioritize the sprites and determine the sprite color to be shown.  
As before, this processing runs one tick delayed, since the bitmap and color RAM require one tick to provide their corresponding data bytes. Therefore, we also delay the HDMI as well as the logical `x` and `y` coordinates by one tick to use them in the prioritization render pipeline calculation.  
The sprites are processed in a downward loop to satisfy the sprite-to-sprite priority definition, where the sprite with the lowest number wins.  
After detecting whether a sprite pixel should be shown at the current position, the sprite-to-foreground priority setting is used to determine the sprite color (_both in front of and behind the foreground_), alongside the sprite's `In Border` setting.  
Finally, in the layer decision part of the code, this information is combined with the bitmap pixel information to determine the final pixel color to be displayed.

## Conclusion

This implementation adds substantial logic to be processed in parallel within a single hardware pixel clock tick at 27 MHz, yet it still runs reliably on the Tang Nano 20K FPGA board.  
During synthesis, Yosys / Place & Route reports a maximum frequency of 32.36 MHz on the critical path, leaving comfortable timing headroom for future extensions.

### Tests

In the [examples](../examples/readme.md#03-sprites) folder, you can find a manual position test that places 8 sprites in the corners of the border and active screen.  
This is done in the Monitor by entering data into the sprite pattern RAM and sprite hardware registers directly.

Furthermore, a small 6502 assembly program is included that demonstrates all 32 sprites rotating in an ellipse across the screen.

