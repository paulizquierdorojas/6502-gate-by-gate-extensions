// --------------------------------------------------------------------------------
// Adjusted for the Sprite Extension
// --------------------------------------------------------------------------------
// The flattened sprite control data bus is decoded into specific indexed wires:
//   For sprite i (0..31), the control block consists of 4 Bytes:
//     +0 (sprite_reg_ptr): Sprite pattern index 0..95 (Address offset = sprite_reg_ptr × 32; base address = $9000).
//     +1 (sprite_reg_flags):
//         Bit 7:    sprite_enable      (0 = Disabled,                        1 = Enabled)
//         Bit 6:    sprite_priority    (0 = Sprite in front of foreground,   1 = Sprite behind foreground)
//         Bit 5:    sprite_border      (0 = Clipped at active screen border, 1 = Visible in border area)
//         Bit 4:    sprite_x_msb       (9th bit of X position)
//         Bits 3–0: sprite_color Index (0..15 in SPR_PAL[0..15])
//     +2 (sprite_reg_x): X position low-byte
//     +3 (sprite_reg_y): Y position
//   --> target_x (0..375) and target_y (0..255) hold the upper left corner position of the 16x16 sprite.
//       Examples:  0,  0 = outside the border
//                 16, 16 = top-left of border
//                 36, 36 = top-left of 320×200 active screen
//                340,220 = bottom-right of the 320×200 active screen
//                360,240 = bottom-right of the border
//                375,255 = almost outside the border - sprite pixel 0,0 is visible at the bottom-right corner of the border
//
// The sprite pattern data is fetched from the dedicated sprite RAM during the H-Blank and
//  stored in a line buffer (32 x 16 bits), which is used throughout the logical line.
//  The Fetching is performed with a Finite State Machine (FSM) at the start of the H-Blank in every odd HDMI line.
//  For the first visible row, the fetching is done in the HBlank of the last even HDMI line (y = 524) within the VBLANK.
//  The FSM takes 4 ticks to read the 2 Bytes of the sprite pattern data, if the current sprite
//  is active and its target y position is within the current line. Else it takes 1 tick.
//  Worst case (if all sprites are active and visible in the current line) the FSM takes 4 x 32 + 1 (start) = 129 ticks.
//  The HBLANK of the 720x480p HDMI signal @ 27MHz pixel clock lasts 138 ticks -> it fits!
//
// A render pipeline checks if a sprite has a pixel at the current position and gets the color index to be shown.
//  Considering the sprite to sprite as well as the sprite to foreground priority.
//  Further the border priority is also considered in the border area.
//
// Finally the layer decision (foreground sprite > border > foreground > background sprite > background) is taken.
//  And the palette lookup is performed.
//
// The port list now also contains the reset wire, to be able to initialize the sprite line buffer.
// --------------------------------------------------------------------------------
// Including the Adjustment for the MS BASIC graphic extension
// Including the Adjustment for the HDMI 720x480p @ 60Hz extension
// --------------------------------------------------------------------------------
// Chapter 23 uses the display from chapter 17.
// Chapter 17: the display from chapter 6, without its two memories. They
// have moved into the computer, where the processor can write them. The
// display still works out the two addresses for the place where the raster
// is, as in chapter 6, but now it sends them out, and the two bytes come back
// in, one tick later, through the memories' second door.
module display (
    input  wire          clk,                  // the pixel clock
    input  wire          reset,                // to be able to reset the line buffer
    input  wire [9:0]    x,                    // from the raster: where we are...
    input  wire [9:0]    y,
    input  wire          visible,              // ...and its three signals
    input  wire          hsync,
    input  wire          vsync,
    output reg  [11:0]   sprites_address,      // the byte of the sprite pattern data we need...
    input  wire [7:0]    sprites_byte,         // ...and that byte, one tick later 
    output wire [12:0]   bitmap_address,       // the byte of the picture we need...
    input  wire [7:0]    bitmap_byte,          // ...and that byte, one tick later
    output wire [9:0]    colors_address,       // the byte of the colors we need...
    input  wire [7:0]    colors_byte,          // ...and that byte, one tick later
    input  wire [3:0]    border_color,
    input  wire [1:0]    palette_type,
    input  wire [1023:0] sprite_data_bus,      // flattened bus of sprite control register
    output wire [7:0]    red,
    output wire [7:0]    green,
    output wire [7:0]    blue,
    output reg           visible_delayed = 0,  // the same three signals, one tick later:
    output reg           hsync_delayed   = 1,  // a memory takes one tick to answer, so
    output reg           vsync_delayed   = 1   // the colors come out one tick late too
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

    // =============================================================================
    // 1. BUS DECODING
    // =============================================================================

    wire [7:0] sprite_reg_ptr   [0:31];
    wire [7:0] sprite_reg_flags [0:31];
    wire [7:0] sprite_reg_x     [0:31];
    wire [7:0] sprite_reg_y     [0:31];

    wire       sprite_enable    [0:31];
    wire       sprite_priority  [0:31];
    wire       sprite_border    [0:31];
    wire       sprite_x_msb     [0:31];
    wire [3:0] sprite_color     [0:31];

    wire [8:0] target_x         [0:31];
    wire [8:0] target_y         [0:31];

    genvar s;
    generate
        for (s = 0; s < 32; s = s + 1) begin: decode_sprites
            assign sprite_reg_ptr[s]   = sprite_data_bus[s*32    +: 8];
            assign sprite_reg_flags[s] = sprite_data_bus[s*32+8  +: 8];
            assign sprite_reg_x[s]     = sprite_data_bus[s*32+16 +: 8];
            assign sprite_reg_y[s]     = sprite_data_bus[s*32+24 +: 8];

            assign sprite_enable[s]    = sprite_reg_flags[s][7];
            assign sprite_priority[s]  = sprite_reg_flags[s][6];
            assign sprite_border[s]    = sprite_reg_flags[s][5];
            assign sprite_x_msb[s]     = sprite_reg_flags[s][4];
            assign sprite_color[s]     = sprite_reg_flags[s][3:0];

            assign target_x[s]         = {sprite_x_msb[s], sprite_reg_x[s]};
            assign target_y[s]         = {1'b0, sprite_reg_y[s]};
        end
    endgenerate

    // =============================================================================
    // 2. H-BLANK SCANNER & LINE BUFFER (SEQUENTIAL FETCHING FOR 32 SPRITES)
    // =============================================================================

    localparam STATE_IDLE   = 3'd0;
    localparam STATE_ADDR_1 = 3'd1;
    localparam STATE_READ_0 = 3'd2;
    localparam STATE_READ_1 = 3'd3;
    localparam STATE_SAVE   = 3'd4;

    reg [2:0] load_state = STATE_IDLE;
    reg [7:0] first_byte = 8'h00;

    reg [4:0] sprite_index = 5'd0;

    // Line buffer for 32 sprites (2 bytes per sprite)
    reg [15:0] sprite_line_buffer [0:31];

    // Determine the upcoming line for prefetching
    wire [9:0] next_y             = (x >= 10'd720) ? ((y == 10'd524) ? 10'd0 : y + 1) : y;
    wire [8:0] next_sprite_y_line = next_y[9:1] + 9'd16;

    // Precise FSM start trigger inside H-Blank at pixel 720
    wire fsm_start_trigger = (x == 10'd720);

    integer k;
    always @(posedge clk) begin
        if (reset) begin
            for (k = 0; k < 32; k = k + 1) begin
                sprite_line_buffer[k] <= 16'h0000;
            end
            sprites_address <= 12'd0;
            load_state      <= STATE_IDLE;
            first_byte      <= 8'h00;
            sprite_index    <= 5'd0;
        end else begin
            case (load_state)
                STATE_IDLE: begin
                    if (fsm_start_trigger && (y[0] == 1'b1 || y == 10'd524)) begin
                        sprite_index <= 5'd0;
                        load_state   <= STATE_ADDR_1;
                    end
                end

                STATE_ADDR_1: begin
                    if (sprite_enable[sprite_index] &&
                        next_sprite_y_line >= target_y[sprite_index] &&
                        next_sprite_y_line < (target_y[sprite_index] + 9'd16)) begin

                        sprites_address <= (sprite_reg_ptr[sprite_index] * 12'd32) + ((next_sprite_y_line - target_y[sprite_index]) * 2);
                        load_state      <= STATE_READ_0;
                    end else begin
                        sprite_line_buffer[sprite_index] <= 16'h0000;

                        if (sprite_index == 5'd31) begin
                            load_state <= STATE_IDLE;
                        end else begin
                            sprite_index <= sprite_index + 5'd1;
                        end
                    end
                end

                STATE_READ_0: begin
                    sprites_address <= sprites_address + 12'd1;
                    load_state      <= STATE_READ_1;
                end

                STATE_READ_1: begin
                    first_byte <= sprites_byte;
                    load_state <= STATE_SAVE;
                end

                STATE_SAVE: begin
                    sprite_line_buffer[sprite_index] <= {first_byte, sprites_byte};

                    if (sprite_index == 5'd31) begin
                        load_state <= STATE_IDLE;
                    end else begin
                        sprite_index <= sprite_index + 5'd1;
                        load_state   <= STATE_ADDR_1;
                    end
                end

                default: load_state <= STATE_IDLE;
            endcase
        end
    end

    // =============================================================================
    // 3. FINAL PRIORITY RESOLUTION (RENDER PIPELINE)
    // =============================================================================

    wire [8:0] hdmi_x_logic = x[9:1] + 9'd16;  // logical x = HDMI x divided by 2 | + 16 offset
    wire [8:0] hdmi_y_logic = y[9:1] + 9'd16;  // logical y = HDMI y divided by 2 | + 16 offset

    // The two bytes arrive one tick after we asked for them. By then x has
    // moved on. So we keep, for one tick, what we will still need: which bit
    // of the byte, whether we were in the window, and the three signals.
    // We also need to delay the logical x and y position of the HDMI signal
    // to be able to calculate the sprite priority accordingly.
    reg  [2:0] bit_delayed          = 0;
    reg        in_window_delayed    = 0;
    reg  [8:0] hdmi_x_logic_delayed = 0;
    reg  [8:0] hdmi_y_logic_delayed = 0;    

    always @(posedge clk) begin
        bit_delayed       <= pixel_x[2:0];
        in_window_delayed <= in_window;
        visible_delayed   <= visible;
        hsync_delayed     <= hsync;
        vsync_delayed     <= vsync;
        hdmi_x_logic_delayed <= hdmi_x_logic;
        hdmi_y_logic_delayed <= hdmi_y_logic;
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

    // Find if for the current logical position a sprite pixel is active.
    // Considering the sprite to sprite priority, where the sprite with the lowest number wins (downward loop)
    // and if the sprite is enabled and its position is within the current logical position
    // taking the pixel as of the sprite pattern data (as of the line buffer).
    wire [31:0] sprite_pixel_active;
    wire [8:0]  calc_diff_x [0:31];

    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin: sprite_render_logic
            assign calc_diff_x[i] = hdmi_x_logic_delayed - target_x[i];

            assign sprite_pixel_active[i] = sprite_enable[i] &
                (hdmi_x_logic_delayed >= target_x[i]) & (hdmi_x_logic_delayed < (target_x[i] + 9'd16)) &
                (hdmi_y_logic_delayed >= target_y[i]) & (hdmi_y_logic_delayed < (target_y[i] + 9'd16)) ?
                sprite_line_buffer[i][15 - calc_diff_x[i][3:0]] : 1'b0;
        end
    endgenerate

    reg       fg_sprite_found;
    reg       bg_sprite_found;
    reg [3:0] fg_sprite_color;
    reg [3:0] bg_sprite_color;

    // Find the sprite color to be display - in front of the foreground and behind the forground, but before the background.
    // Considering the sprite priority against the forebround and the sprite border priority.  
    integer m;
    always @(*) begin
        fg_sprite_found = 1'b0;  // flag if a color for a foreground sprite was found
        bg_sprite_found = 1'b0;  // flag if a color for a background sprite was found
        fg_sprite_color = 4'd0;
        bg_sprite_color = 4'd0;

        // Loop downwards from 31 to 0. Since a match at a lower index (e.g., Sprite 0)
        // overwrites the variables, the lowest index automatically wins (highest priority).
        for (m = 31; m >= 0; m = m - 1) begin
            if (sprite_pixel_active[m]) begin
                if (in_window_delayed) begin
                    if (sprite_priority[m] == 1'b0) begin
                        fg_sprite_found = 1'b1;
                        fg_sprite_color = sprite_color[m];
                    end else begin
                        bg_sprite_found = 1'b1;
                        bg_sprite_color = sprite_color[m];
                    end
                end else begin
                    // Outside the main window (e.g., border area) check for sprite_border
                    if (sprite_border[m]) begin
                        fg_sprite_found = 1'b1;
                        fg_sprite_color = sprite_color[m];
                    end
                end
            end
        end
    end

    // =============================================================================
    // 4. LAYER DECISION
    // =============================================================================

    wire [3:0] final_pixel_color;

    assign final_pixel_color = fg_sprite_found      ? fg_sprite_color : // 1. Foreground sprite always wins -> Render foreground sprite
                               !in_window_delayed   ? border_color    : // 2. Outside the main window       -> Render border
                               pixel                ? ink             : // 3. Active bitmap pixel           -> Render Ink
                               bg_sprite_found      ? bg_sprite_color : // 4. No active bitmap pixel        -> Render background sprite
                                                      paper;            // 5. Final fallback                -> Render Bitmap Paper

    // =============================================================================
    // 5. COLOR PALETTE LOOKUP
    // =============================================================================

    wire [23:0] palette_color;
    palette sixteen_colors (
        .palette_type (palette_type),
        .number       (final_pixel_color),
        .color        (palette_color)
    );

    // Outside the picture everything is black.
    wire [23:0] color;
    assign color = visible_delayed ? palette_color : 24'h000000;

    assign red   = color[23:16];
    assign green = color[15:8];
    assign blue  = color[7:0];
endmodule
