// SPDX-License-Identifier: MIT
// Nexys Video 100 MHz -> four SK6812 RGB pixels, GRB, MSB first.
module trackball_color_wheel #(
    parameter integer FRAME_CYCLES = 1666667
)(input wire clk, input wire cpu_resetn,
  (* IOB="TRUE" *) output reg trackball_led_data = 0);
    (* ASYNC_REG="TRUE" *) reg [1:0] reset_sync = 0;
    always @(posedge clk) reset_sync <= {reset_sync[0],cpu_resetn};
    reg [14:0] startup = 30000;
    reg [20:0] frame_timer = 0;
    reg [10:0] hue = 0;
    reg [95:0] pixels = 0;
    reg [6:0] bit_cycle = 0;
    reg [6:0] bits_left = 0;
    reg busy = 0;
    reg [7:0] red,green,blue;
    wire [7:0] ramp = hue[7:0];
    wire [23:0] grb = {2'b0,green[7:2],2'b0,red[7:2],2'b0,blue[7:2]};
    always @* begin
        red=0;green=0;blue=0;
        case(hue[10:8])
          0: begin red=255;green=ramp;end
          1: begin red=255-ramp;green=255;end
          2: begin green=255;blue=ramp;end
          3: begin green=255-ramp;blue=255;end
          4: begin red=ramp;blue=255;end
          5: begin red=255;blue=255-ramp;end
          default: red=255;
        endcase
    end
    always @(posedge clk) begin
        // Registered output avoids combinational glitches at counter transitions.
        trackball_led_data <= busy && (bit_cycle < (pixels[95] ? 60 : 30));
        if (!reset_sync[1]) begin
            trackball_led_data<=0;startup<=30000;frame_timer<=0;
            hue<=0;pixels<=0;bit_cycle<=0;bits_left<=0;busy<=0;
        end else if (startup!=0) begin
            startup<=startup-1'b1;
            trackball_led_data<=0;
        end else begin
            if(frame_timer!=0)frame_timer<=frame_timer-1'b1;
            if(!busy && frame_timer==0)begin
                pixels<={4{grb}};bits_left<=96;bit_cycle<=0;
                busy<=1;frame_timer<=FRAME_CYCLES-1;
            end else if(busy)begin
                if(bit_cycle==124)begin
                    bit_cycle<=0;pixels<={pixels[94:0],1'b0};
                    bits_left<=bits_left-1'b1;
                    if(bits_left==1)begin
                        busy<=0;hue<=hue==1535 ? 0 : hue+1'b1;
                    end
                end else bit_cycle<=bit_cycle+1'b1;
            end
        end
    end
endmodule
