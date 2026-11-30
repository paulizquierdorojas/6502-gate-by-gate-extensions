# Tools for Windows

Since Yves Robert's original [6502-gate-by-gate project](https://github.com/yvesrob/6502-gate-by-gate) was developed for Mac and Linux platforms, the included tools and console scripts (_even though partially written in Python_) are not directly usable in Windows (_at least not relying on the Windows Subsystem for Linux_).

Here you can find some of those (_and additional_) tools adapted to run natively on Windows.
 
## Build Script

The Windows batch script `build.bat` is a generic build tool for the project, to perform the Verilog synthesis with [Yosys](https://yosyshq.net/yosys/) as well as flashing of the Tangnano 20k board.

Other than Yves Robert's  `Makefile` it is not specific to any of the book's chapters.  
It can be used for any of them.

See [build.md](./build.md) for more details

## 6502 Assembly and linking

The Windows batch script `asm.bat` is a small script to perform the compiling and linking of the 6502 assembly files with the `ca65` compiler and `ld65` linker.

Other than Yves Robert's project it is not part of the `Makefile` or build script - to have a clear segregation of duties.

See [asm.md](./asm.md) for more details

## Terminal tools

Yves Robert provides two small python scripts to act as a terminal to establish a serial (_115,200 baud_) connection to the FPGA computer hooked over the USB cable.  
However these original scripts use the `termios` library, which is not included in the default python distribution on Windows. (_As Yves Robert points out in his book and the comment of the original files._)  
That is why here you can find the **`send.py`** and **`term.py`** scripts ported to a cross-platform running version using the `pyserial` library instead.

The usage is identical to the tools from Yves Robert.

## Binary file post-processing

The 6502 assembly source code is compiled into binary files. To be able to use them, they might need to be post processed.  
Yves Robert provides two tools (_which you can find in his project_) to create a `*.hex` text file to be embedded into the Verilog by `$readmemh()`.

However, to be able to send compiled 6502 code over the terminal (_see python tool above_) to the FPGA computer, it needs to be transformed / formatted into a Wozmon-style hex dump text, so that our FPGA 6502 Computer monitor can read and store the data into the computer's memory.

This is where **`dump.py`** comes in handy - it does exactly that - transforming a binary `.bin` file to a Wozmon-style hex dump text file.