`timescale 1ns/1ps
module tb_color_wheel;
reg clk=0;always #5 clk=~clk;
reg resetn=0;wire data;
trackball_color_wheel #(.FRAME_CYCLES(50000)) dut(clk,resetn,data);
initial begin repeat(5)@(negedge clk);resetn=1;end
reg [95:0] frame;
time rise,previous_rise=0,fall=0,first_rise=0,last_frame=0;
integer width;
initial begin
 for(integer f=0;f<=1536;f=f+1)begin
  frame=0;
  for(integer b=0;b<96;b=b+1)begin
   @(posedge data);rise=$time;
   if(b==0)begin
    if(rise-fall<300000)$fatal(1,"Reset gap too short");
    if(f>0 && rise-last_frame!=500000)$fatal(1,"Wrong frame period");
    last_frame=rise;
   end else if(rise-previous_rise!=1250)$fatal(1,"Wrong bit period");
   @(negedge data);fall=$time;width=fall-rise;
   if(width!=300 && width!=600)$fatal(1,"Invalid high pulse: %d",width);
   frame={frame[94:0],width==600};previous_rise=rise;
  end
  if(frame[95:72]!=frame[71:48] || frame[95:72]!=frame[47:24] || frame[95:72]!=frame[23:0])$fatal(1,"Pixels differ");
  if(frame[95:88]>63 || frame[87:80]>63 || frame[79:72]>63)$fatal(1,"Brightness exceeded");
  case(f)
   0,1536:if(frame[23:0]!=24'h003f00)$fatal(1,"Red/order/wrap");
   256:if(frame[23:0]!=24'h3f3f00)$fatal(1,"Yellow");
   512:if(frame[23:0]!=24'h3f0000)$fatal(1,"Green");
   768:if(frame[23:0]!=24'h3f003f)$fatal(1,"Cyan");
   1024:if(frame[23:0]!=24'h00003f)$fatal(1,"Blue");
   1280:if(frame[23:0]!=24'h003f3f)$fatal(1,"Magenta");
  endcase
 end
 // Interrupt a transmitted bit and require the startup latch gap again.
 @(posedge data);@(negedge clk);resetn=0;
 repeat(5)@(negedge clk);
 if(data!==0)$fatal(1,"Reset did not stop output");
 resetn=1;rise=$time;@(posedge data);
 if($time-rise<300000)$fatal(1,"Restart latch gap missing");
 $display("PASS: 1537 frames, four RGB pixels, GRB order, pulse widths, reset gap, color wheel wrap, reset recovery");$finish;
end
initial begin #800000000;$fatal(1,"Timeout");end
endmodule
