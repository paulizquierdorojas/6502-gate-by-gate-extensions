# Usage for the `build.bat` Windows batch build script

The `build.bat` script supports 6 different modes - here is how they are used.

**Precondition:** It uses `iverilog`, `vvp`, `yosys`, `nextpnr-himbaechel`, `gowin_pack` and `openFPGALoader`, so they need to be accessible in the console running the build script or reachable via the windows system or local path variable.

The script needs to be executed in the folder containing the Verilog files.  
It will create a `/build` sub-folder to store temporary files.

At the top of the batch file is a configuration section for the FPGA board specifics.

## Test (`-test`)

This mode compiles a test bench (_with `iverilog`_) and executes it (_with `vvp`_).  
It requires providing all embedded Verilog files (_without the `.v` ending_).  
If the name of the main Verilog file is the same as the test bench name without `_tb`, it only needs to be provided once.  
The `.vvp` file is created in the `/build` sub-folder.<br><br>

> #### `build -test {name of the test bench, without _tb.v} {name of the Verilog file} ...`

<br>**Example:**  
`build -test frame raster display palette`  
(_as of Chapter 06 of the book_)

## View (`-view`)

This mode compiles and executes a pure synthesis without performing the routing or packing.  
It requires providing all embedded Verilog files (_without the `.v` ending_).  
Further the top module needs to be specified with the `-top` parameter.  
(_Yves Robert calls it "What the chip makes of it" in the book_)<br><br>

> #### `build -view -top {name of the top module} {name of the Verilog file} ...`

<br>**Example:**  
`build -view -top top board timer computer cpu alu ram rom`  
(_as of Chapter 16 of the book_)

## Build (_default_)

This mode performs the synthesis, routing and packing.  
It requires providing all embedded Verilog files (_without the `.v` ending_).  
Further the top module needs to be specified with the `-top` parameter.  
Finally also the constraint file (`.cst`) having the same name as the main Verilog file needs to be present.  
The bitstream file (`.fs`) as well as the intermediate files will be created in the '/build' sub-folder.<br><br>

> #### `build -top {name of the top module} {name of the Verilog file} ...`

<br>**Example:**  
`build -top top board pll timer computer cpu alu ram rom picture_ram raster display palette tmds serializer`  
(_as of Chapter 17 of the book_)

## Flash (`-flash`)

This mode flashes the bitstream file (_from the sub-folder `build` with the ending `.fs`_) to the FPGA board using `openFPGALoader`.  
This is writing to the SRAM of the chip and therefore only temporary on the board.<br><br>

> #### `build -flash {name of the main Verilog file}`

<br>**Example:**  
`build -flash board`

## Burn (`-burn`)

This mode flashes the bitstream file (_from the sub-folder `build` with the ending `-.fs`_) to the FPGA board using `openFPGALoader`.  
This is writing to the Flash memory of the chip and therefore permanently on the board.<br><br>

> #### `build -burn {name of the main Verilog file}`

<br>**Example:**  
`build -burn board`

## Clean (`-clean`)

This mode cleans up - by deleting the `/build` sub-folder.<br><br>

> #### `build -clean`
