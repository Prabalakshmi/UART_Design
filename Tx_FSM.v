`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/26/2025 06:32:35 PM
// Design Name: 
// Module Name: Tx_FSM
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


module Tx_FSM(
input system_clock,
input reset_n,
input enable,      // single cycle pulse from Baud generator
input tx_valid,   // valid signal from controller
input [1:0]tx_baud_rate,
input tx_data_bits,    // 0 -> 7 bits, 1 -> 8 bits
input [7:0]tx_data,    // data to be transimitted
input tx_stop_bits,   // 0 means 1 stop bit, 1 means 2 stop bits
input [1:0] tx_parity,   // 00-> none, 01 = odd, 10 =even, 11 =reserved
output tx_ready,        // ready signal to controller
output reg tx);       // UART TX output


// state encoding
localparam [4:0] 
       idle =      5'b00001,
       start_bit = 5'b00010,
       data_bit =  5'b00100,
       parity_bit= 5'b01000,
       stop_bit =  5'b10000;

reg [4:0] state, next_state ;

// --- Internal Data/Config Registers (Capture inputs on handshake) ---
    reg [7:0] r_tx_data;      // Data being transmitted (shifted out)
    reg r_data_bits;          // Data length (7 or 8)
    reg r_stop_bits;          // Stop bits (1 or 2)
    reg [1:0] r_tx_parity;    // Parity setting
    reg r_parity_bit;         // Calculated parity bit (0 or 1)

    // --- Counters ---
    reg [3:0] bit_count;      // Counts data bits sent (max 8)
    reg [1:0] stop_count;     // Counts stop bits sent (max 2)
    wire DATA_LENGTH = r_data_bits ? 4'd8 : 4'd7; // Max data length (7 or 8)
    
    // Check if parity is enabled
    wire  PARITY_EN = (r_tx_parity == 2'b01) || (r_tx_parity == 2'b10);

// state register

always @(posedge system_clock) begin
    if(!reset_n) begin       // if reset then reset the state to idle
       state <= idle;
       bit_count <= 4'h0;
       stop_count <= 2'h0;
       r_tx_data <= 8'h00;
       
    end else begin
       if(state == idle && tx_valid && tx_ready ) begin    //// IDLE -> START_BIT transition occurs instantly on handshake
         state <= start_bit;
         bit_count <= 4'h0;      // Reset bit counter
         stop_count <= 2'h0;
       end else if (enable) begin         // if there is enable high then go to next state for all other transistion
           state <= next_state;
           if (state ==data_bit) begin
            bit_count <= bit_count + 1'b1;
            r_tx_data <= {1'b0, r_tx_data[7:1]};   // data is shifted for next bit to transmit
         end else if (state==stop_bit) begin
               stop_count <= stop_count + 1'b1;
         end
         end
       end
end

// capture data based on handshake
always @(posedge system_clock) begin
   if(!reset_n) begin
      // reset all internal registers
      r_data_bits <=1'b0;          
      r_stop_bits <=1'b0;          
      r_tx_parity <= 2'b0;    
      r_parity_bit <= 1'b0; 
     
   end
   else if (state ==idle && tx_valid && tx_ready ) begin
   //// Capture all inputs into local registers upon handshake
       r_tx_data <= tx_data; 
       r_data_bits <= tx_data_bits;
       r_stop_bits <= tx_stop_bits;
       r_tx_parity <= tx_parity;
       //// Calculate Parity for the captured data
       r_parity_bit <= (tx_parity ==2'b01) ? (~(^tx_data)) : (^tx_data); // Odd Parity: Parity bit is 1 if odd number of ones
                                 
   end
end

// next state logic

always @(*) begin
next_state = state ;
case (state) 
     idle :  next_state = (tx_valid & tx_ready)?    start_bit :  idle ;
     start_bit : next_state = data_bit;
     data_bit  : begin
         if(bit_count ==DATA_LENGTH -4'd1) begin 
            if(PARITY_EN) 
               next_state <= parity_bit;
            else 
               next_state <= stop_bit;
         end
         else begin
            next_state <= data_bit;
         
         end
        end
     parity_bit: next_state = stop_bit;
     stop_bit : begin
        if(stop_count == r_stop_bits + 1'b1) begin
           next_state <= idle;
        end else begin
             next_state <= stop_bit;
         end
     
     end
     default : next_state =idle;
     
endcase 

end

// output 

always @(*) begin
    tx=1'b1;
    case(state) 
       idle : tx=1'b1;
       start_bit : tx =1'b0;
       data_bit : tx =r_tx_data[0];  // start with LSB
       parity_bit: tx = r_parity_bit;               
       stop_bit : tx=1'b1;
       default : tx = 1'b1;
       
    endcase
end
assign tx_ready = (state == idle);
endmodule