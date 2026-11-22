# 6502-gate-by-gate-extensions
Here you can find the code for some extenstions to the 6502-gate-by-gate project from [Yves Robert](https://yvesrobert.com/).  
See Yves Roberts github repository [6502-gate-by-gate](https://github.com/yvesrob/6502-gate-by-gate) and his extarordniary accompanying youtube video series [gatebygate](https://www.youtube.com/@gatebygate).

His project builts a 6502 computer in verilog from scratch on the FPGA board Sipeed Tang Nano 20.  
The 6502 computer has a HDMI output and connects an USB keyboard over a separate board with a CH9350 module.

This repository is based on the final version of Yves Roberts [book - volume 1](https://a.co/d/0bv1SMi9) and the code for it can be find [here](https://github.com/yvesrob/6502-gate-by-gate/tree/main/23-running-the-basic-bill-gates-wrote).  
The code in this repository only extends this original version and only contains changed or added files.  
Also it does not really follows Yves Roberts strong pattern of a test driven design having test benches for all the code.  
The single folders in this repository are subsequently adding more and more functionality to the 6502 computer and are based on each other.

## Extensions

| Folder | Short Name | Description |
| :--- | :--- | :---|
| `00-tools` | Windows tools | As Yves Roberts original build was based on a mac and runs on linux natively, here are some adapted tools to run on Windows |
| `01-hdmi-720x480p` | HDMI 720x480p Mode | This changes the HDMI output from the 640 x 480 @ 60Hz mode running at 25.2 MHz to HDMI 720 x 480p @ 60Hz mode running at the Tang Nano 20k native 27 MHz to show the 320 x 200 grafik display.<br>Adding therewith also a left and right border similar like the Commodore 64 looked in the days. |
