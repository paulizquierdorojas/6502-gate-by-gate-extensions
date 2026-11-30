# Usage for the `asm.bat` Windows batch compile script

The `asm.bat` script is used to compile and link the 6502 assembly source code with the `ca65` compiler.

**Precondition:** It uses `ca65` and `ld65`, so they need to be accessible in the console running the assemble script or reachable via the windows system or local `PATH` variable.

The script needs to be executed in the folder containing the 6502 source code files.  
It will create a `/build` sub-folder to store temporary files.

Included source files do not need to be specified, but must be present in or reachable from the current folder.

The main output is a binary file with the extension `.bin` in the current folder, which can be further processed with other tools (_like `hex.py`, `rom.py` or `dump.py`_).<br><br>

> #### `asm {name of the source file} {linker configuration file} {optional parameters for ca65}`

<br>**Example:**  
`asm monitor.s memory.cfg `  
`asm basic.s basic.cfg -I msbasic`  