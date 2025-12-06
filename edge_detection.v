`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/26/2025 01:15:33 PM
// Design Name: 
// Module Name: edge_detection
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


module edge_detection(
    input system_clock,     // 125M Hz
    input reset_n,          // active low sync reset
    input sync_in,         // here the input would be coming from freq_generator o/p :- baud_freq
    output rise,            // to detect the rise and fall edge
    output fall
    );
    
    reg D1;   // current
    reg D2;   // previous
    
    
    always @(posedge system_clock )begin
      if (!reset_n) begin
        D1<=1'b0;
        D2<=1'b0;
        
      end else begin 
        D1 <= sync_in;
        D2 <= D1;
        
        
      end
    end
    
  assign rise = D1 & ~D2;
  assign fall = ~D1 & D2;
endmodule
