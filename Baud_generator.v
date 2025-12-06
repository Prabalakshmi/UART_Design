`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/26/2025 01:35:08 PM
// Design Name: 
// Module Name: Baud_generator
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// freq geneartor + edge detection + mux
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module Baud_generator #(parameter SYSTEM_CLK_FREQ = 125_000_000,
parameter sampling_rate= 1)
( 
input system_clock,
input reset_n,
input [1:0] baud_sel,
output  baud_output

    );
    
wire freq_9k6_out, freq_19k2_out, freq_57k6_out, freq_115k2_out;
wire [3:0]edge_rise;     // input to mux

// instantiate Freq_generator

Freq_generator #(.SYSTEM_CLK_FREQ(SYSTEM_CLK_FREQ),
.baud_rate(9600),
.sampling_rate(sampling_rate))  u_baud_gen_9600 
(.system_clock(system_clock),
.reset_n(reset_n),
.baud_freq(freq_9k6_out)              // goes to edge detector
);    
    
// edge detector

edge_detection u_edge (
.system_clock(system_clock),
.reset_n(reset_n),
.sync_in(freq_9k6_out),
.rise(edge_rise[0]),           // this goes to mux
.fall()                    // no need falling edge
);


// 19.2k
Freq_generator #(.SYSTEM_CLK_FREQ(SYSTEM_CLK_FREQ),
.baud_rate(19200),
.sampling_rate(sampling_rate))  u_baud_gen_19_2k 
(.system_clock(system_clock),
.reset_n(reset_n),
.baud_freq(freq_19k2_out)              // goes to edge detector
);    
    
// edge detector

edge_detection u_edge_19_2k (
.system_clock(system_clock),
.reset_n(reset_n),
.sync_in(freq_19k2_out),
.rise(edge_rise[1]),           // this goes to mux
.fall()                    // no need falling edge
);
 
// 57.6 k Hz
Freq_generator #(.SYSTEM_CLK_FREQ(SYSTEM_CLK_FREQ),
.baud_rate(57600),
.sampling_rate(sampling_rate))  u_baud_gen_57_6k
(.system_clock(system_clock),
.reset_n(reset_n),
.baud_freq(freq_57k6_out)              // goes to edge detector
);    
    
// edge detector

edge_detection u_edge_57_6k (
.system_clock(system_clock),
.reset_n(reset_n),
.sync_in(freq_57k6_out),
.rise(edge_rise[2]),           // this goes to mux
.fall()                    // no need falling edge
);

// 115.2 k Hz
Freq_generator #(.SYSTEM_CLK_FREQ(SYSTEM_CLK_FREQ),
.baud_rate(115200),
.sampling_rate(sampling_rate))  u_baud_gen_115_2k
(.system_clock(system_clock),
.reset_n(reset_n),
.baud_freq(freq_115k2_out)              // goes to edge detector
);    
    
// edge detector

edge_detection u_edge_115_2k (
.system_clock(system_clock),
.reset_n(reset_n),
.sync_in(freq_115k2_out),
.rise(edge_rise[3]),           // this goes to mux
.fall()                    // no need falling edge
);

Mux_Baud_Selector u_mux (
.freq(edge_rise),
.baud_sel(baud_sel),
.baud_output(baud_output));

endmodule
