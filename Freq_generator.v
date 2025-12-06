`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/26/2025 11:59:22 AM
// Design Name: 
// Module Name: Freq_generator
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module Freq_generator #(parameter SYSTEM_CLK_FREQ = 125_000_000,
parameter baud_rate = 9600,
parameter sampling_rate= 1) (

input system_clock,    // 125M Hz
input reset_n,  // synchoronous active-low reset
output reg baud_freq);

localparam f_target = baud_rate * sampling_rate;
localparam toggle_count = SYSTEM_CLK_FREQ / (2* f_target) ;        

localparam integer width = (toggle_count <=1) ? 1 : $clog2(toggle_count);   // width of the counter

reg [width-1 : 0] counter;   // creating a counter with width

always @(posedge system_clock) begin   
   if(!reset_n) begin                   // checking for reset, if reset, then reset counter and output
      counter <= {width{1'b0}};
      baud_freq <=1'b0;
      
   end else begin 
      if(counter == toggle_count -1) begin    // if counter reaches its max val then make counter to 0 and toggle the output
        counter <= {width{1'b0}};
        baud_freq <= ~baud_freq;
      end else begin
        counter = counter +1'b1;             // else increment the counter
      end
   end
   
end
     
endmodule