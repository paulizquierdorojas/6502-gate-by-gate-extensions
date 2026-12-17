# 6502-gate-by-gate-extensions

Here you can find the code for some extensions to the 6502-gate-by-gate project from [Yves Robert](https://yvesrobert.com/).  
See Yves Robert's GitHub repository [6502-gate-by-gate](https://github.com/yvesrob/6502-gate-by-gate) and his extraordinary accompanying YouTube video series [gatebygate](https://www.youtube.com/@gatebygate).

His project builds a 6502 computer in Verilog from scratch on the FPGA board Sipeed Tang Nano 20K.  
The 6502 computer has an HDMI output and connects a USB keyboard over a separate board with a CH9350 module.

This repository is based on the final version of Yves Robert's [book - volume 1](https://a.co/d/0bv1SMi9) and the code for it can be found in [his repository](https://github.com/yvesrob/6502-gate-by-gate/tree/main/23-running-the-basic-bill-gates-wrote).  
The code in this repository only extends this original version and only contains changed or added files.  
Also, it does not strictly follow Yves Robert's test-driven design approach with testbenches for all modules.

The individual folders in this repository incrementally add functionality to the 6502 computer and build upon each other.

## Extensions

| Folder | Short Name | Description | Example |
| :--- | :--- | :--- | :--- |
| [`00-tools`](./00-tools/readme.md) | Windows tools | As Yves Robert's original build was developed on a Mac and runs on Linux natively, here are some adapted tools to run on Windows. | |
| [`01-hdmi-720x480p`](./01-hdmi-720x480p/readme.md) | HDMI 720x480p Mode | This changes the HDMI output from the 640 x 480 @ 60Hz mode running at 25.2 MHz to HDMI 720 x 480p @ 60Hz mode running at the Tang Nano 20K native 27 MHz to show the 320 x 200 graphic display.<br>This also adds a left and right border, similar to the look of the Commodore 64 back in the days. | ![Startscreen in 720x480 resolution](./examples/01-hdmi.png) |
| [`02-basic-graphic-extension`](./02-basic-graphic-extension/readme.md) | MS BASIC Graphic Extension | This adds new commands to MS BASIC to perform some graphical output.<br>On the hardware side, registers were added to store the border, foreground, and background colors. Furthermore, the palette was expanded to support four 16-color palettes, one of which can be active at a time.| ![Example with all 7 new commands](./examples/02-graphic-ext.png) |
| [`03-sprites`](./03-sprites/readme.md) | Hardware Sprites | This adds 32 monochrome hardware sprites.<br>New registers (`$8D00-$8D7F`) are added to control the sprites as well as a new instance of the dual-port `picture_ram.v`, which holds the sprite pattern data in the address range `$9000-$9BFF`. | ![Rotating Sprites](./examples/03-rotating-sprites.gif) |
| [`04-scrolling-raster`](./04-scrolling-raster/readme.md) | Softscroll<br>Rollscroll<br>Rasterinterrupts | This adds softscroll and rollscroll capabilities as well as raster interrupts to the display hardware.<br>New registers (`$8040-$8043` & `$8050-$D052`) are added to control the soft- and roll-scroll as well as the raster interrupts. | ![Sine rollscrolling with raster interrupts](./examples/04-scrolling-raster.gif) |
