`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/04/2025 10:44:45 AM
// Design Name: 
// Module Name: Sync_Start_Edge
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


// Use this module (renamed) for the Start Bit Detection in Rx_Module
module Sync_Start_Edge (
    input  wire clk,
    input  wire reset_n,     
    input  wire async_in,    // Rx Line (asynchronous to clk)
    output wire rise,
    output wire fall
);
    // Use 3 FFs for metastability protection on the asynchronous input
    reg SYNC, C1;            // Synchronization stages
    reg C2;                  // Edge detection (Previous level)

    // Synchronous Logic, clocked by Clk, reset by synchronous reset_n
    always @(posedge clk) begin
        if (!reset_n) begin
            SYNC <= 1'b0;
            C1   <= 1'b0;
            C2   <= 1'b0;
        end else begin
            SYNC <= async_in;    // Takes the asynchronous hit
            C1   <= SYNC;        // Stable, synchronized level
            C2   <= C1;          // Previous synchronized level (delayed by 1 cycle)
        end
    end

    // Combinational Edge Detection
    assign rise =  C1 & ~C2;     // Rising edge pulse (0->1)
    assign fall = ~C1 &  C2;     // Falling edge pulse (1->0)
endmodule