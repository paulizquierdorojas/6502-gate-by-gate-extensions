# Examples

## `01-hdmi-720x480p`
Only a screenshot:  
![Startscreen in 720x480 resolution](./01-hdmi.png)

## `02-basic-graphic-extension`
Start MS BASIC with `D000R` on your computer. Then transfer the content of [`02-test.bas`](./02-test.bas) with the Phyton terminal `term.py` over serial to your computer.  
Start the basic program with `RUN`.
This is what it should look like:  
![Example with all 7 new commands](./02-graphic-ext.png)

## `03-sprites`

### Manual position test
Start your computer and transfer the content of [`03-manual-sprite-position-test.dump`](./03-manual-sprite-position-test.dump) with the Pyton terminal `term.py` over serial to your computer.  
You will see 8 sprites in the corners of the border and the active screen:  
![Sprites in the corners](./03-sprite-position-test.png)


### Rotating Sprites
Assemble the 6502 assembly program [`03-rotating_sprites.s`](./03-rotating_sprites.s) using the **`ca65`** assembler and link it with **`ld65`** using [`03-ram.cfg`](./03-ram.cfg).  
Convert the resulting `.bin` file into a `.dump` file using the Python tool [`dump.py`](../00-tools/dump.py):

```bash
ca65 -l build\03-rotating_sprites.lst -o build\03-rotating_sprites.o 03-rotating_sprites.s
ld65 -C 03-ram.cfg -o 03-rotating_sprites.bin build\03-rotating_sprites.o
py dump.py 03-rotating_sprites.bin 03-rotating_sprites.dump 0300
```

<br>Start your computer and transfer the contents of the generated `03-rotating_sprites.dump` file over serial to your computer using the Python terminal `term.py`.  
Then transfer the content of [`03-spritepattern.dump`](./03-spritepattern.dump) (_containing sprite patterns for all 32 sprites_) to your computer as well.  
Start the assembly program with `0300R`.

It should look like this:  
![Rotating Sprites](./03-rotating-sprites.gif)

## `04-scrolling-raster`

Assemble the 6502 assembly program [`04-sine_rollscrolling_raster.s`](./04-sine_rollscrolling_raster.s) using **`ca65`** and link it with **`ld65`** using [`04-ram.cfg`](./04-ram.cfg).  
Convert the resulting `.bin` file into a `.dump` file using [`dump.py`](../00-tools/dump.py):

```bash
ca65 -l build\04-sine_rollscrolling_raster.lst -o build\04-sine_rollscrolling_raster.o 04-sine_rollscrolling_raster.s
ld65 -C 04-ram.cfg -o 04-sine_rollscrolling_raster.bin build\04-sine_rollscrolling_raster.o
py dump.py 04-sine_rollscrolling_raster.bin 04-sine_rollscrolling_raster.dump 0300
```

<br>Transfer the generated `.dump` file over serial to your computer using the Python terminal `term.py` and start the demo with `0300R`.

The program combines horizontal rollscrolling with raster interrupts to animate a sine wave across lines 20..159 while keeping lines 160..199 unscrolled:  
![Sine rollscrolling with raster interrupts](../examples/04-scrolling-raster.gif)
