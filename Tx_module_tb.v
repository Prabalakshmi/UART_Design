`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/27/2025 10:33:59 AM
// Design Name: 
// Module Name: Tx_module_tb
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


module Tx_module_tb;

    // Define System Parameters
    localparam SYSTEM_CLK_FREQ = 125_000_000;
    localparam CLK_PERIOD      = 1000000000 / SYSTEM_CLK_FREQ; // 8 ns
    
    // Testbench Control Signals
    reg clk;
    reg reset_n;
    //reg enable; // Single-cycle pulse from Baud Generator

    // Controller Interface Signals (Inputs to DUT)
    reg tx_valid;
    reg [1:0] tx_baud_rate;
    reg tx_data_bits;
    reg [7:0] tx_data;
    reg tx_stop_bits;
    reg [1:0] tx_parity;

    // Transmitter Interface Signals (Outputs from DUT)
    wire tx_ready;
    wire tx; // The UART TX line

    // Wires for Baud Generator Integration
    wire baud_output; 

    // --- Instantiations ---

    // 1. Baud Generator (1x Oversampling for Transmitter)
    Baud_generator #(.OVER_SAMPLE_RATE(1), .SYSTEM_CLK_FREQ(SYSTEM_CLK_FREQ)) u_baud_gen (
        .system_clock(clk),
        .reset_n(reset_n),
        .baud_sel(tx_baud_rate), // Use the transmission's selected baud rate
        .baud_output(baud_output) 
    );
    
    // 2. Transmitter FSM (DUT)
    Tx_FSM u_tx_fsm (
        .system_clock(clk),
        .reset_n(reset_n),
        .enable(baud_output), // Baud pulse clocks the FSM
        .tx_valid(tx_valid),
        .tx_baud_rate(tx_baud_rate),
        .tx_data_bits(tx_data_bits),
        .tx_data(tx_data),
        .tx_stop_bits(tx_stop_bits),
        .tx_parity(tx_parity),
        .tx_ready(tx_ready),
        .tx(tx)
    );

    // Clock Generation
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD / 2) clk = ~clk;
    end
    // Task to send one byte with all configuration settings
    task send_byte;
        input [1:0] p_baud_rate; // 00=9.6k, 11=115.2k
        input p_data_bits;
        input p_stop_bits;
        input [1:0] p_parity;
        input [7:0] p_data;
    begin
        // 1. Set configuration and data inputs
        tx_baud_rate = p_baud_rate;
        tx_data_bits = p_data_bits;
        tx_stop_bits = p_stop_bits;
        tx_parity    = p_parity;
        tx_data      = p_data;
        
        // 2. Wait for tx_ready (IDLE state)
        @(posedge clk) while (!tx_ready) @(posedge clk);
        
        // 3. Initiate Handshake (tx_valid asserted)
        tx_valid = 1'b1;
        @(posedge clk);
        
        // 4. Confirm Data Acceptance (tx_ready de-asserted)
        tx_valid = 1'b0; // De-assert valid after one cycle
        if (tx_ready === 1'b1) begin
             $display("ERROR: Handshake failed. tx_ready did not de-assert.");
        end
        
        // 5. Wait for Transmission Completion
        // The FSM returns to IDLE and asserts tx_ready when done.
        @(posedge clk) while (!tx_ready) @(posedge clk); 
        $display("@%0t: Transmission complete for data 0x%h", $time, p_data);
    end
    endtask
    // --- Test Stimulus ---
    initial begin
        // Initialize Control Signals
        reset_n = 1'b0;
        tx_valid = 1'b0;
        
        // Apply Reset
        #100;
        reset_n = 1'b1;
        $display("@%0t: Reset Released. Starting tests.", $time);
        
        // --- Test 1: Standard 8N1 (8 data bits, No parity, 1 stop bit) ---
        $display("\n--- TEST 1: 8N1 @ 9.6k, Data 0x55 (Alternating) ---");
        send_byte(2'b00, 1'b1, 1'b0, 2'b00, 8'h55);

        // --- Test 2: 7E2 (7 data bits, Even parity, 2 stop bits) ---
        // Data 0x7F (0111_1111) -> 7 ones (Odd count). Even parity requires Parity=1 (total even).
        $display("\n--- TEST 2: 7E2 @ 19.2k, Data 0x7F (Odd Parity Check) ---");
        send_byte(2'b01, 1'b0, 1'b1, 2'b10, 8'h7F);
        
        // --- Test 3: 8O1 (8 data bits, Odd parity, 1 stop bit) ---
        // Data 0xA5 (1010_0101) -> 4 ones (Even count). Odd parity requires Parity=1 (total odd).
        $display("\n--- TEST 3: 8O1 @ 115.2k, Data 0xA5 (High Speed Check) ---");
        send_byte(2'b11, 1'b1, 1'b0, 2'b01, 8'hA5);

        // --- Test 4: Parity Test (Even Parity, Even Count, 1 Stop Bit) ---
        // Data 0x33 (0011_0011) -> 4 ones (Even count). Even parity requires Parity=0.
        $display("\n--- TEST 4: 8E1 @ 57.6k, Data 0x33 (Even Parity Check) ---");
        send_byte(2'b10, 1'b1, 1'b0, 2'b10, 8'h33);
        
        // Final stop
        #1000;
        $finish; 
    end
    
    // Optional: Monitor the TX line for easier debugging of timing
    initial begin
        $monitor("@%0t | State: %s | TX: %b | Ready: %b", $time, u_tx_fsm.state, tx, tx_ready);
    end

endmodule