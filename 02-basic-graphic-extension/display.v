// --------------------------------------------------------------------------------
// Adjusted for the MS BASIC Extension
// --------------------------------------------------------------------------------
// Two new input wires for the border color and the palette type
// --------------------------------------------------------------------------------
// Including the Adjustment for the HDMI 720x480p @ 60Hz extension
// --------------------------------------------------------------------------------
// Chapter 23 uses the display from chapter 17.
// Chapter 17: the display from chapter 6, without its two memories. They
// have moved into the computer, where the processor can write them. The
// display still works out the two addresses for the place where the raster
// is, as in chapter 6, but now it sends them out, and the two bytes come back
// in, one tick later, through the memories' second door.
module display (
    input  wire        clk,                  // the pixel clock
    input  wire [9:0]  x,                    // from the raster: where we are...
    input  wire [9:0]  y,
    input  wire        visible,              // ...and its three signals
    input  wire        hsync,
    input  wire        vsync,
    output wire [12:0] bitmap_address,       // the byte of the picture we need...
    input  wire [7:0]  bitmap_byte,          // ...and that byte, one tick later
    output wire [9:0]  colors_address,       // the byte of the colors we need...
    input  wire [7:0]  colors_byte,          // ...and that byte, one tick later
    input  wire [3:0]  border_color,
    input  wire [1:0]  palette_type,
    output wire [7:0]  red,
    output wire [7:0]  green,
    output wire [7:0]  blue,
    output reg         visible_delayed = 0,  // the same three signals, one tick later:
    output reg         hsync_delayed   = 1,  // a memory takes one tick to answer, so
    output reg         vsync_delayed   = 1   // the colors come out one tick late too
);
    // The window is 400 lines high, in the middle of the 480: lines 40 to 439.
    localparam TOP    = 40;
    localparam BOTTOM = 440;                // the first line under the window

    // The window is 640 columns width, in the middle of the 720: columns 40 to 679.
    localparam LEFT   = 40;
    localparam RIGHT  = 680;                // the first column in the right border

    wire in_window;
    assign in_window = (y >= TOP)  & (y < BOTTOM)
                     & (x >= LEFT) & (x < RIGHT);

    // The line number, counted from the top of the window.    
    wire [9:0] y_offset;
    assign y_offset = y - TOP;
    // The column number, counted from the left of the window.    
    wire [9:0] x_offset;
    assign x_offset = x - LEFT;    

    // Each pixel of our picture is a square of 2 x 2 on the screen. Leaving
    // bit 0 out divides by two: this is the pixel of the picture we are on.
    wire [8:0] pixel_x;                     // 0 to 319
    wire [7:0] pixel_y;                     // 0 to 199
    assign pixel_x = x_offset[9:1];
    assign pixel_y = y_offset[8:1];

    // A cell is 8 pixels wide and 8 pixels high. Leaving three more bits out
    // divides by eight.
    wire [5:0] column;                      // which cell across: 0 to 39
    wire [4:0] row;                         // which row of cells: 0 to 24
    assign column = pixel_x[8:3];
    assign row    = pixel_y[7:3];

    // The picture: 40 bytes for each line of pixels, 8,000 bytes in all.
    assign bitmap_address = pixel_y * 40 + column;

    // The colors: one byte for each cell, 40 for each row, 1,000 bytes in all.
    assign colors_address = row * 40 + column;

    // The two bytes arrive one tick after we asked for them. By then x has
    // moved on. So we keep, for one tick, what we will still need: which bit
    // of the byte, whether we were in the window, and the three signals.
    reg [2:0] bit_delayed       = 0;
    reg       in_window_delayed = 0;

    always @(posedge clk) begin
        bit_delayed       <= pixel_x[2:0];
        in_window_delayed <= in_window;
        visible_delayed   <= visible;
        hsync_delayed     <= hsync;
        vsync_delayed     <= vsync;
    end

    // A byte of the picture holds eight pixels. Bit 7 is the one on the left.
    wire pixel;
    assign pixel = bitmap_byte[7 - bit_delayed];

    // The two colors of the cell: the ink in the four low bits, for the pixels
    // at 1, and the paper in the four high bits, for the pixels at 0.
    wire [3:0] ink;
    wire [3:0] paper;
    assign ink   = colors_byte[3:0];
    assign paper = colors_byte[7:4];

    // Which of the sixteen colors goes here? The first test that matches wins.
    wire [3:0] number;
    assign number = ~in_window_delayed ? border_color :
                    pixel              ? ink          : paper;

    wire [23:0] palette_color;
    palette sixteen_colors (
        .palette_type (palette_type),
        .number (number),
        .color  (palette_color)
    );

    // Outside the picture everything is black.
    wire [23:0] color;
    assign color = visible_delayed ? palette_color : 24'h000000;

    assign red   = color[23:16];
    assign green = color[15:8];
    assign blue  = color[7:0];
endmodule
