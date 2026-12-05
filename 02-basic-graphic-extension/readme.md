# MS BASIC graphic extension

This extension adds 7 additional MS BASIC commands for some graphical output.

Here an overview:
| Command | Parameters | Desciption |
| :--- | :--- | :--- |
| **`CLS`** | `color` (_optional_)         | Clears the screen and sets optional the foregound and background color for all 40x25 color ram cells.<br>The high nibble the parameter `color` defines the background and the low nibble the foreground color. |
| **`COL`** | `type`,`color`             | Only the low nibble of the parameter `color` will be used as index to the 16 color palette.<br><br>• `type`=**`0`**: Sets the current foreground color.<br>• `type`=**`1`**: Sets the current background color.<br>• `type`=**`2`**: Sets the foreground color for all 40x25 cells.<br>• `type`=**`3`**: Sets the background color for all 40x25 cells.<br>• `type`=**`4`**: Sets the border color. |
| **`PLOT`**  | `x`,`y`                    | Draws a bitmap pixel at position `x`,`y`. |
| **`LINE`**  | `x0`,`y0`,`x1`,`y1`        | Draws a bitmap line from `x0`,`y0` to `x1`,`y1`. |
| **`RECT`**  | `x0`,`y0`,`x1`,`y1`,`fill` | Draws a bitmap rectangle from corner `x0`,`y0` to opposite corner `x1`,`y1`. |
| **`OVAL`**  | `x0`,`y0`,`rx`,`ry`,`fill` | Draws a bitmap oval on center point `x0`,`y0` an with radius `rx` and `ry`. |
| **`ERASE`** | `x0`,`y0`,`x1`,`y1`        | Erases a bitmap rectangular area from corner `x0`,`y0` to opposite corner `x1`,`y1`. |

The numerical parameter `type` needs to be in the range `0..4`.  
The numerical paramater `color` needs to be in the range `0..255`.  
The numerical parameters `x`,`x0`,`x1`  and `rx` needs to be in the range `0..319`.  
The numerical parameters `y`,`y0`,`y1`  and `ry` needs to be in the range `0..199`.  
The numerical parameter `fill` needs either to be `0`or `1`, where `0`only draws an outline and `1` a filled object.
 
Non mumerical parameters leeds to a `SYNTAX ERROR`.  
And values outside their ranges to a `ILLEGAL QUANTITY ERROR`.

<br>Additionally the command `POKE 32819,{palette}` sets the palette to be used:  
• `palette`=**`0`**: Commodore 64 sytle palette  
• `palette`=**`1`**: ZX Sectrum sytle palette  
• `palette`=**`2`**: Apple //e sytle palette  
• `palette`=**`3`**: Modern sytle palette

<br>

---

# Hardware

In hardware we add four new hardware registers from `$8030..$8033` for the border color, foreground color, background color and palette type to out `computer.v`.  
As the border color and palette type needs to be processed by our `display.v` module, their wires go over the `board.v`.

The `palette.v` is extended to hold 64 instead of 16 `24-bit` color values and recieves and additional `2-bit` input wire `palette_type` in its ports, which is used as top bits bit in the index into the `entries` table.  
The `palette.hex`ia accordingly enhanced to define those 64 `24-bit` color values.

> The order of the foreground and background color in the color ram bytes is changed.  
Now the background color is the high nibble and the foreground color the low nibble.

<br>

---

# Kernel / Monitor

## `console.s`

Our `console.s` needs to be enhanced to not only write the letter (_in the same named soubroutine_) to the bitmap, but also set the current background and foreground color to the corresponding cell of the color ram.

> It does so by reusing the zeropage `CELL` vairable to store the pointer to the color ram base adress and adding the column (_as of variable `COL`_) as well as adding 40 for each row in a loop (_as of variable `ROW`_) and finiall using this pointer to the corresponding cell to store there the current backgound color (_as of register `BGCOL`=`$8032`_) in the high nibble and the current foregound color (_as of register `FGCOL`=`$8031`_) in the low nibble.

Additionally, to be able to see the current color set as a preview, we add the same functionality to the cursor (_in the same named subroutine_ as a final jmp to the above described implementation).

## `monitor.s`

In `monitor.s` we define the ca65 variable `BOCOL`, `FGCOL` and `BGCOL` for our hardware registers and set the them with their default values in the `reset` routine.

---

# Basic
Analogue to Yves Robert's original project you need to get the [sources of MS BASIC](https://codeload.github.com/mist64/msbasic/tar.gz/2a0bc2fe0db13f8cf1b5c40b1d5617263cdb9cb4) separately for the [mist64 MS BASIC GitHub Repository](https://github.com/mist64/msbasic).  
However as we need to apply a change to one of it's original files, this change is described here as a patch.

## MS Basic Patch

Only one file on MS BASIC needs to be enhanced to allow for the Basic extension.

You need to add following code to the `token.s` file:

```ca65
;extension start
        keyword_rts "CLS",   CLEARSCR
        keyword_rts "COL",   COLOR
        keyword_rts "PLOT",  DO_PLOT
        keyword_rts "LINE",  DO_LINE
        keyword_rts "RECT",  DO_RECT        
        keyword_rts "OVAL",  DO_ELLIPSE
        keyword_rts "ERASE", DO_ERASE
;extension end
```
Add this directly between `keyword_rts "NEW", NEW` and `count_tokens`.


## Basic Extension

The actual extension is implemented in `basext.s`.  
See the comments in the source code to get more into how it is implemented.

It reuses the implementation of `plot` and `line` from [Yves Robert's Chapter 17](https://github.com/yvesrob/6502-gate-by-gate/tree/main/17-the-processor-draws).

The rectangle and its filling as well as the filling of the ellipse / oval are done using the `plot` subroutine, as only vertical and horizontal lines are drawn and the `line`subroutine would be an overhead.  
The `erase` uses the only internally available `unplot` routine.

The ellipse / oval is drawn using the Midpoint Ellipse Algorithm, which has the benefit of needing expensive multiplications only in the initialization.  
The drawing in down in two parts - for the flat and the steep part of the ellipse curve.

### Compiling

The basic extension needs to be embedded into our `basic.s` file, containing the definitions for Basic and our implementation of `MONRDKEY` and `ISCNTC`.

The basic needs to be compiled separately from our kernel to `$D000` and then be included into the `rom.hex` together with the kernel / monitor starting at `$C000`.

<br>You can use Yves Robert's `Makefile` from his [Chapter23](https://github.com/yvesrob/6502-gate-by-gate/tree/main/23-running-the-basic-bill-gates-wrote) with `Makefile make program` (_which will also fetch the mist64/msbasic the first time executed_), which will compile both (_Monitor and Basic_) and combine them into the `rom.hex` with the python tool `rom.py`.  
(_You could: Build once; patch 'token.s' from MS BASIC; build again_)
 
<br>Or you can use the [Windows tools](../00-tools/readme.md). There you need to fetch the mist64/msbasic yourself and store / unpack it in a subfolder (_`/msbasic`_).
And execute at command line:
```cmd
asm monitor.s memory.cfg
asm basic.s basic.cfg -I msbasic
py rom.py monitor.bin basic.bin D000 rom.hex
```` 

---

## Comment

If you want to apply this extension without the previous extension to HDMI 720x480p @ 60Hz, only the `display.v`would need to be treated differently.  
Apply the changes to the `display.v` of adding the two new input wires for the border color and the palette type and using them in the implementation to the original `display.v` (_without the changes for the HDMI mode_).