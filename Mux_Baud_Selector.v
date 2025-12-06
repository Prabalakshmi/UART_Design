`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/26/2025 01:18:50 PM
// Design Name: 
// Module Name: Mux_Baud_Selector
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


module Mux_Baud_Selector(
    input [3:0] freq,               // 4 freq inputs
    input [1:0]baud_sel,        
    output baud_output
    );
    
    reg freq_out;
    assign baud_output = freq_out;
    always @(*) begin
      case(baud_sel)
         2'b00 : freq_out = freq[0];   // 9.6k baud
         2'b01 : freq_out =freq[1];    // 19.2k baud
         2'b10 : freq_out = freq[2];   // 57.6k baud
         2'b11 : freq_out = freq[3];   // 115.2k baud
         default: freq_out = 1'b0;
         
      endcase
    end   
  
endmodule
