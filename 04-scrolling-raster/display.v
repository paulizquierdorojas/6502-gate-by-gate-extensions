// --------------------------------------------------------------------------------
// Adjusted for the Scrolling and Raster-Interrupt Extension
// --------------------------------------------------------------------------------
// Softscrolling is controlled with one 8-Bit register ($8040)
// - Bit 7:    Enable horizontal / X soft scrolling ( 1 =  Enable, 0 = disable)
//             If enabled only 38 (=312 px) instead of 40 columns (=320 px) are shown
//             The first column will be clipped at the left border and the column 39 at the left.
// - Bits 6-4: 3-bit value (0..7) of the soft scrolling horizontally
// - Bit 3:    Enable vertical / Y soft scrolling ( 1 =  Enable, 0 = disable)
//             If enabled only 24 (=192 px) instead of 25 rows (=200 px) are shown
//             The first row will be clipped at the top border and the row 25 at the bottom.
// - Bits 2-0: 3-bit value (0..7) of the soft scrolling vertically
//
// Sprite will keep their relative position and scrolled with the screen.
// To achieve a continues scrolling the software will still need to copy a new column
// [of 8x8 pixel cells] (left or right) or a new row [of 8x8 pixel cells](top or bottom)
// as well as repositioning sprites.
// --------------------------------------------------------------------------------
// Rollscrolling is controlled with three 8-Bit registers ($8041-$8043)
// The whole 320x200 picture is rolled over during the scrolling.
// - Register ROLLSCRL ($8041):
//   - Bit 7: Enable horizontal / X roll scrolling ( 1 =  Enable, 0 = disable)
//   - Bit 4: 9th bit (MSB) of the x value, to allow scrolling of 256 - 319 pixels
//   - Bit 3: Enable vertical / Y roll scrolling ( 1 =  Enable, 0 = disable)
// - Register ROLLSCRLX ($8042): x-value to scroll (0..255) - shifting right
// - Register ROLLSCRLY ($8043): y-value to scroll (0..199) - shifting down
//
// Values bigger than 319 or 199 will be clamped.
// Sprites are not affected by the rollscrolling.
// Rollscroll has priority over softscroll.
// --------------------------------------------------------------------------------
// Raster Interrupts are controlled by two registers - furthermore one read only register
//  can be used to detect the current raster line ($8050-$8052)
// The raster interrupt will always trigger at the beginning of the H-BLANK after drawing
//  pixel 360 of a line.
//
// - Register IRQ_CTRL ($8050):
//   - Bit 7: Acknowledge a raster interrupt.
//   - Bit 0: Request a raster interrupt at the given IRQ_REQ_LINE.
// - Register IRQ_REQ_LINE ($8051): the visible line (0..239) the raster interrupt
//                                  should trigger
// - Register IRQ_CUR_LINE ($8052): READ_ONLY the current visible line (0..239)
//
// In a raster interrupt service routine (ISR) frist the raster interrupt needs to be
//  acknowledged, by setting bit 7 of the IRQ_CTRL ($8050) register.
// Setting bit 0 of the IRQ_CTRL ($8050) register will request for a raster interrupt
//  at the given IRQ_REQ_LINE.
// When initially setting up the ISR, the I-Flag should be set (SEI) before and
//  cleared (CLI) afterwards. The kernel introduces a indirect jmp vector for the
//  Interrupt service routine at $0280/$0281.
// --------------------------------------------------------------------------------
// Including the Adjustment for the Sprite extension
// Including the Adjustment for the MS BASIC graphic extension
// Including the Adjustment for the HDMI 720x480p @ 60Hz extension
// --------------------------------------------------------------------------------
// Based on the display of Chapter 23 with above mentioned additions.
// Chapter 23 uses the display from chapter 17.
// Chapter 17: the display from chapter 6, without its two memories. They
// have moved into the computer, where the processor can write them. The
// display still works out the two addresses for the place where the raster
// is, as in chapter 6, but now it sends them out, and the two bytes come back
// in, one tick later, through the memories' second door.
module display (
    input  wire          clk,                       // the pixel clock
    input  wire          reset,                     // to be able to reset the line buffer
    input  wire [9:0]    x,                         // from the raster: where we are...
    input  wire [9:0]    y,                         
    input  wire          visible,                   // ...and its three signals
    input  wire          hsync,                     
    input  wire          vsync,                     
    input  wire [7:0]    softscroll,                // the softscroll register 
    input  wire [7:0]    rollscroll,                // the rollscroll register
    input  wire [7:0]    rollscroll_x,              // the rollscroll x value (shifting right)
    input  wire [7:0]    rollscroll_y,              // the rollscroll y value (shifting down)
    input  wire [7:0]    raster_irq_ctrl,           // the raster interrupt conroll register
    input  wire [7:0]    raster_irq_row,            // the raster interrupt requested line 
    output wire [7:0]    raster_irq_cur,            // the current raster line
    input  wire          raster_irq_ack,            // to acknowledge the raster interrupt 
    output reg           raster_irq_pending = 1'b0, // indicates if a raster interrupt is pending
    output wire          irq_out,                   // the actual interrupt wire passed to the CPU
    output reg  [11:0]   sprites_address,           // the byte of the sprite pattern data we need...
    input  wire [7:0]    sprites_byte,              // ...and that byte, one tick later 
    output wire [12:0]   bitmap_address,            // the byte of the picture we need...
    input  wire [7:0]    bitmap_byte,               // ...and that byte, one tick later
    output wire [9:0]    colors_address,            // the byte of the colors we need...
    input  wire [7:0]    colors_byte,               // ...and that byte, one tick later
    input  wire [3:0]    border_color,              
    input  wire [1:0]    palette_type,              
    input  wire [1023:0] sprite_data_bus,           // flattened bus of sprite control register
    output wire [7:0]    red,                       
    output wire [7:0]    green,                     
    output wire [7:0]    blue,                      
    output reg           visible_out        = 0,    // the same three signals, two ticks later:
    output reg           hsync_out          = 1,    // a memory takes one tick to answer, and
    output reg           vsync_out          = 1     // the pipeline require a second tick
);
    // =============================================================================
    // 0. INTERRUPT HANDLING
    // =============================================================================
    // Setting current raster line (dividing HDMI Y by 2) - but clipping to 255 as there are 
    //  actually 525 / 2 = 262.5 lines -  the remaining 7 lines being invisible in the V-BLANK
    //  aren't worth a 9th bit (which would make the whole implementation more complex).
    assign raster_irq_cur = (y[9:1] > 9'd255) ? 8'd255 : y[8:1]; 

    // Trigger raster IRQ at x == 680 on the EVEN HDMI line (y[0] == 0) - when the last visible
    //  pixel of this line was drawn.
    wire raster_irq_enable  = raster_irq_ctrl[0];
    wire raster_irq_trigger = (x == 10'd680) && (y[0] == 1'b0) && (y[9:1] == {1'b0, raster_irq_row});

    always @(posedge clk) begin
        if (raster_irq_ack) begin
            raster_irq_pending <= 1'b0;
        end else if (raster_irq_trigger) begin
            raster_irq_pending <= 1'b1;
        end
    end
    // Set the actual interrupt wire pased to the CPU as long the interrupt was not acknowledged
    //  (=pending) yet and the interrupt is requested.
    assign irq_out = raster_irq_pending & raster_irq_enable;

    // =============================================================================
    // 1. ROLLSCROLL, SOFTSCROLL & BITMAP/COLOR ADDRESSING
    // =============================================================================
    // Frame latches: update window-size mode bits once per frame at V-blank start (x == 0, y == 480)
    // Prevents the outer 40/48 px border from jumping mid-frame during split-screen scrolling
    reg softscroll_x_en_frame = 1'b0;
    reg softscroll_y_en_frame = 1'b0;

    // Line latches: update scroll offsets at the start of each logical line (x == 0, even HDMI line)
    // Ensures both HDMI lines (y[0] == 0 and y[0] == 1) of a logical row use identical scroll values
    reg [2:0] softscroll_x_val_line = 3'd0;
    reg [2:0] softscroll_y_val_line = 3'd0;
    reg [7:0] rollscroll_line       = 8'd0;
    reg [7:0] rollscroll_x_line     = 8'd0;
    reg [7:0] rollscroll_y_line     = 8'd0;

    always @(posedge clk) begin
        if (x == 10'd0 && y == 10'd480) begin   // frame latching
            softscroll_x_en_frame <= softscroll[7];
            softscroll_y_en_frame <= softscroll[3];
        end

        if (x == 10'd0 && y[0] == 1'b0) begin   // line latching
            softscroll_x_val_line <= softscroll[6:4];
            softscroll_y_val_line <= softscroll[2:0];
            rollscroll_line       <= rollscroll;
            rollscroll_x_line     <= rollscroll_x;
            rollscroll_y_line     <= rollscroll_y;
        end
    end

    // Rollscroll control signals (has priority over softscroll)
    wire       roll_x_en        = rollscroll_line[7];
    wire       roll_y_en        = rollscroll_line[3];
    wire       roll_mode_active = roll_x_en | roll_y_en;

    // Clamp rollscroll X to [0..319] and Y to [0..199] (0 when disabled)
    wire [8:0] raw_roll_x     = {rollscroll_line[4], rollscroll_x_line};
    wire [8:0] clamped_roll_x = !roll_x_en                   ? 9'd0   :
                                (raw_roll_x        > 9'd319) ? 9'd319 : raw_roll_x;

    wire [7:0] clamped_roll_y = !roll_y_en                   ? 8'd0   :
                                (rollscroll_y_line > 8'd199) ? 8'd199 : rollscroll_y;

    // Effective softscroll signals (disabled whenever rollscroll is active)
    wire       softscroll_x_en  = softscroll_x_en_frame & ~roll_mode_active;
    wire [2:0] softscroll_x_val = softscroll_x_val_line;
    wire       softscroll_y_en  = softscroll_y_en_frame & ~roll_mode_active;
    wire [2:0] softscroll_y_val = softscroll_y_val_line;

    // Dynamic visible window size (40 or 48 HDMI-Pixel Border)
    wire [9:0] win_top    = softscroll_y_en ? 10'd48  : 10'd40;
    wire [9:0] win_bottom = softscroll_y_en ? 10'd432 : 10'd440;
    wire [9:0] win_left   = softscroll_x_en ? 10'd48  : 10'd40;
    wire [9:0] win_right  = softscroll_x_en ? 10'd672 : 10'd680;

    wire in_window;
    assign in_window = (y >= win_top)  & (y < win_bottom)
                     & (x >= win_left) & (x < win_right);
                     
    // The line number, counted from the top of the window.    
    wire [9:0] y_offset;
    assign y_offset = y - win_top;
    // The column number, counted from the left of the window.    
    wire [9:0] x_offset;
    assign x_offset = x - win_left;    

    // Each pixel of our picture is a square of 2 x 2 on the screen. Leaving
    // bit 0 out divides by two: this is the pixel of the picture we are on.
    wire [8:0] pixel_x;                     // 0 to 319
    wire [7:0] pixel_y;                     // 0 to 199
    assign pixel_x = x_offset[9:1];
    assign pixel_y = y_offset[8:1];

   // Rollscroll wrap-around sums
    wire [9:0] roll_sum_x  = {1'b0, pixel_x} + {1'b0, clamped_roll_x};
    wire [8:0] roll_wrap_x = (roll_sum_x >= 10'd320) ? (roll_sum_x - 10'd320) : roll_sum_x[8:0];

    wire [8:0] roll_sum_y  = {1'b0, pixel_y} + {1'b0, clamped_roll_y};
    wire [7:0] roll_wrap_y = (roll_sum_y >= 9'd200)  ? (roll_sum_y - 9'd200)  : roll_sum_y[7:0];
    
    // Select final bitmap coordinates: Rollscroll -> Softscroll -> Normal
    wire [8:0] scrolled_x = roll_x_en       ? roll_wrap_x :
                            softscroll_x_en ? (pixel_x + {6'd0, softscroll_x_val}) :
                                              pixel_x;

    wire [7:0] scrolled_y = roll_y_en       ? roll_wrap_y :
                            softscroll_y_en ? (pixel_y + {5'd0, softscroll_y_val}) :
                                              pixel_y;

    // A cell is 8 pixels wide and 8 pixels high. Leaving three more bits out
    // divides by eight.
    wire [5:0] column;                      // which cell across: 0 to 39
    wire [4:0] row;                         // which row of cells: 0 to 24
    assign column = scrolled_x[8:3];
    assign row    = scrolled_y[7:3];

    // The picture: 40 bytes for each line of pixels, 8,000 bytes in all.
    assign bitmap_address = scrolled_y * 40 + column;

    // The colors: one byte for each cell, 40 for each row, 1,000 bytes in all.
    assign colors_address = row * 40 + column;

    // =============================================================================
    // 2. BUS DECODING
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
    // 3. H-BLANK SCANNER & LINE BUFFER (SEQUENTIAL FETCHING FOR 32 SPRITES)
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

    // Adjust scanline Y once for softscroll
    wire signed [9:0] next_sprite_scan_y = softscroll_y_en ?
        ($signed({1'b0, next_sprite_y_line}) - 10'sd4 + $signed({7'd0, softscroll_y_val})) :
        $signed({1'b0, next_sprite_y_line});
        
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
                        next_sprite_scan_y >= $signed({1'b0, target_y[sprite_index]}) &&
                        next_sprite_scan_y < ($signed({1'b0, target_y[sprite_index]}) + 10'sd16)) begin

                        sprites_address <= {sprite_reg_ptr[sprite_index], 5'd0} + ((next_sprite_scan_y - $signed({1'b0, target_y[sprite_index]})) << 1);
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
    // 4. FINAL PRIORITY RESOLUTION (RENDER PIPELINE)
    // =============================================================================

    wire [8:0] hdmi_x_logic = x[9:1] + 9'd16;  // logical x = HDMI x divided by 2 | + 16 offset
    wire [8:0] hdmi_y_logic = y[9:1] + 9'd16;  // logical y = HDMI y divided by 2 | + 16 offset

    // Global beam coordinates adjusted for softscroll
    wire signed [9:0] sprite_beam_x = softscroll_x_en ?
        ($signed({1'b0, hdmi_x_logic}) - 10'sd4 + $signed({7'd0, softscroll_x_val})) :
        $signed({1'b0, hdmi_x_logic});

    wire signed [9:0] sprite_beam_y = softscroll_y_en ?
        ($signed({1'b0, hdmi_y_logic}) - 10'sd4 + $signed({7'd0, softscroll_y_val})) :
        $signed({1'b0, hdmi_y_logic});
        

    // Find if for the current logical position a sprite pixel is active.
    // Considering the sprite to sprite priority, where the sprite with the lowest number wins (downward loop)
    // and if the sprite is enabled and its position is within the current logical position
    // taking the pixel as of the sprite pattern data (as of the line buffer).
    wire [31:0] sprite_pixel_active;
    wire [8:0]  calc_diff_x [0:31];

    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin: sprite_render_logic
            assign calc_diff_x[i] = sprite_beam_x - $signed({1'b0, target_x[i]});

            assign sprite_pixel_active[i] = sprite_enable[i] &
                (sprite_beam_x >= $signed({1'b0, target_x[i]})) & (sprite_beam_x < ($signed({1'b0, target_x[i]}) + 10'sd16)) &
                (sprite_beam_y >= $signed({1'b0, target_y[i]})) & (sprite_beam_y < ($signed({1'b0, target_y[i]}) + 10'sd16)) ?
                sprite_line_buffer[i][15 - calc_diff_x[i][3:0]] : 1'b0;
        end
    endgenerate
    
    
    // The two bytes arrive one tick after we asked for them. By then x has
    // moved on. So we keep, for one tick, what we will still need: which bit
    // of the byte, whether we were in the window, and the three signals.
    // We also need to delay the logical x and y position of the HDMI signal
    // to be able to calculate the sprite priority accordingly.
    reg  [2:0]  bit_delayed                 = 0;
    reg         in_window_delayed           = 0;
    reg         visible_delayed             = 0;
    reg         hsync_delayed               = 0;
    reg         vsync_delayed               = 0;    
    reg  [31:0] sprite_pixel_active_delayed = 0;    

    always @(posedge clk) begin
        bit_delayed                 <= scrolled_x[2:0];
        in_window_delayed           <= in_window;
        visible_delayed             <= visible;
        hsync_delayed               <= hsync;
        vsync_delayed               <= vsync;        
        sprite_pixel_active_delayed <= sprite_pixel_active;
    end

    // For decoupling the 32-Sprite multiplexing from the final color decision a second wait tick is introduced
    
    // A byte of the picture holds eight pixels. Bit 7 is the one on the left.
    wire pixel_comb;
    assign pixel_comb = bitmap_byte[7 - bit_delayed];

    // The two colors of the cell: the ink in the four low bits, for the pixels
    // at 1, and the paper in the four high bits, for the pixels at 0.
    wire [3:0] ink_comb;
    wire [3:0] paper_comb;
    assign ink_comb   = colors_byte[3:0];
    assign paper_comb = colors_byte[7:4];


    reg       fg_sprite_found_comb;
    reg       bg_sprite_found_comb;
    reg [3:0] fg_sprite_color_comb;
    reg [3:0] bg_sprite_color_comb;

    // Find the sprite color to be display - in front of the foreground and behind the forground, but before the background.
    // Considering the sprite priority against the foreground and the sprite border priority.  
    integer m;
    always @(*) begin
        fg_sprite_found_comb = 1'b0;  // flag if a color for a foreground sprite was found
        bg_sprite_found_comb = 1'b0;  // flag if a color for a background sprite was found
        fg_sprite_color_comb = 4'd0;
        bg_sprite_color_comb = 4'd0;

        // Loop downwards from 31 to 0. Since a match at a lower index (e.g., Sprite 0)
        // overwrites the variables, the lowest index automatically wins (highest priority).
        for (m = 31; m >= 0; m = m - 1) begin
            if (sprite_pixel_active_delayed[m]) begin
                if (in_window_delayed) begin
                    if (sprite_priority[m] == 1'b0) begin
                        fg_sprite_found_comb = 1'b1;
                        fg_sprite_color_comb = sprite_color[m];
                    end else begin
                        bg_sprite_found_comb = 1'b1;
                        bg_sprite_color_comb = sprite_color[m];
                    end
                end else begin
                    // Outside the main window (e.g., border area) check for sprite_border
                    if (sprite_border[m]) begin
                        fg_sprite_found_comb = 1'b1;
                        fg_sprite_color_comb = sprite_color[m];
                    end
                end
            end
        end
    end

    // Stage 2 Pipeline Registers (decouples 32-sprite priority mux from final color/RGB output)
    reg       pixel_delayed2;
    reg [3:0] ink_delayed2;
    reg [3:0] paper_delayed2;
    reg       in_window_delayed2;
    reg       visible_delayed2;
    reg       hsync_delayed2;
    reg       vsync_delayed2;
    reg       fg_sprite_found;
    reg       bg_sprite_found;
    reg [3:0] fg_sprite_color;
    reg [3:0] bg_sprite_color;

    always @(posedge clk) begin
        pixel_delayed2     <= pixel_comb;
        ink_delayed2       <= ink_comb;
        paper_delayed2     <= paper_comb;
        in_window_delayed2 <= in_window_delayed;
        visible_out        <= visible_delayed;
        hsync_out          <= hsync_delayed;
        vsync_out          <= vsync_delayed;
        fg_sprite_found    <= fg_sprite_found_comb;
        bg_sprite_found    <= bg_sprite_found_comb;
        fg_sprite_color    <= fg_sprite_color_comb;
        bg_sprite_color    <= bg_sprite_color_comb;
    end
    
    // =============================================================================
    // 5. LAYER DECISION
    // =============================================================================

    reg [3:0] final_pixel_color;

    always @(*) begin
        if (in_window_delayed2) begin
            if (fg_sprite_found) begin
                final_pixel_color = fg_sprite_color;
            end else if (pixel_delayed2) begin
                final_pixel_color = ink_delayed2;
            end else if (bg_sprite_found) begin
                final_pixel_color = bg_sprite_color;
            end else begin
                final_pixel_color = paper_delayed2;
            end
        end else begin
            // Border area
            if (fg_sprite_found) begin
                final_pixel_color = fg_sprite_color;
            end else begin
                final_pixel_color = border_color;
            end
        end
    end

    // =============================================================================
    // 6. COLOR PALETTE LOOKUP
    // =============================================================================

    wire [23:0] palette_color;
    palette sixteen_colors (
        .palette_type (palette_type),
        .number       (final_pixel_color),
        .color        (palette_color)
    );

    // Outside the picture everything is black.
    wire [23:0] color;
    assign color = visible_out ? palette_color : 24'h000000;

    assign red   = color[23:16];
    assign green = color[15:8];
    assign blue  = color[7:0];
endmodule
