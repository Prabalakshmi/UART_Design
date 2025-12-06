`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/04/2025 09:26:53 AM
// Design Name: 
// Module Name: Rx_Module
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
module Rx_Module (
    // System Signals
    input Clk,               // System clock (125 MHz)
    input reset_n,           // Synchronous active-low Reset
    
    // UART Interface
    input Rx,                // UART RX input
    
    // Controller Configuration Interface (Write)
    input config_valid,      // The current configuration is valid
    output config_ready,     // The receiver is ready for a new configuration
    input [1:0] config_baud_rate, // Baud rate select
    input config_data_bits,  // 0=7 bits; 1=8 bits
    input config_stop_bits,  // 0=1 stop bit; 1=2 stop bits
    input [1:0] config_parity, // 00=none, 01=odd, 10=even
    
    // Controller Read Interface (Read)
    input rx_ready,          // The controller is ready for UART data
    output rx_valid,         // The receiver has valid UART data for the controller
    output [7:0] rx_data,    // Data received over UART
    output [1:0] rx_error     // Error status (00=none, 01=parity error, 10=stop bit mismatch)
);

    // --- FSM State Encoding ---
    localparam [5:0]
        IDLE                = 6'h01,    // Waiting for config or Start Bit edge
        START_BIT_MIDPOINT  = 6'h02,    // Wait 8 cycles for midpoint
        SAMPLE_START_BIT    = 6'h04,    // Sample Start Bit and validate
        SAMPLE_DATA_WAIT    = 6'h08,    // Wait 16 cycles for data/parity sample
        SAMPLE_STOP         = 6'h10,    // Sample Stop Bit(s)
        OUTPUT_DATA         = 6'h20;    // Assert rx_valid and wait for Controller Read

    reg [5:0] state, next_state;

    // --- Internal Registers ---
    reg r_baud_rate;
    wire [1:0] baud_select_out = r_baud_rate;   
    reg r_data_bits;             // Latched Data Length (7 or 8)
    reg r_stop_bits;             // Latched Stop Bits (1 or 2)
    reg [1:0] r_parity;          // Latched Parity setting
    
    reg [7:0] data_shift_reg;    // Register to assemble received data (LSB first)
    reg r_sampled_parity_bit;    // Stores the sampled parity bit
    reg [7:0] r_received_data;   // Final output data latched at completion
    reg [1:0] r_rx_error;        // Latched error status
    reg calculated_data_parity;  // 1-bit reg to hold the calculated parity of the data
    
    // --- Counters & Flags ---
    wire enable;                     // The 16x oversampled baud pulse (from Baud Generator)
    reg [3:0] oversample_count;      // Counts up to 15 (16 cycles)
    reg [3:0] bit_count;             // Counts data bits (up to 8)
    reg [1:0] stop_bit_count;        // Counts sampled stop bits (up to 2)

    // --- Runtime Signals ---
    // data_length_val is 7 or 8. Needs to be wide enough (4 bits) for proper comparison.
    wire [3:0] data_length_val = r_data_bits ? 4'd8 : 4'd7; 
    
    // Parity is enabled if r_parity is Odd (2'b01) or Even (2'b10)
    wire PARITY_EN = (r_parity == 2'b01) || (r_parity == 2'b10);

    // --- Start Bit Falling Edge Detection ---
    wire start_bit_detected_pulse; 
    
    // Instantiation of the Edge Detector using the 'fall' output for the trigger.
    Sync_Start_Edge u_start_edge (
        .clk(Clk),
        .reset_n(reset_n),
        .async_in(Rx), 
        .rise(),
        .fall(start_bit_detected_pulse)
    );

    // --- Baud Generator Instantiation (Oversampling = 16) ---
    Baud_generator #(.sampling_rate(16)) u_baud_gen (
        .system_clock(Clk),
        .reset_n(reset_n),
        .baud_sel(baud_select_out), 
        .baud_output(enable) 
    );

    // --- 1. State Register, Counters, and Data Shift Logic (Synchronous Logic) ---
    always @(posedge Clk) begin
        if (!reset_n) begin
            state <= IDLE;
            oversample_count <= 4'h0;
            bit_count <= 4'h0;
            stop_bit_count <= 2'h0;
            data_shift_reg <= 8'h00;
            r_rx_error <= 2'b00;
        end else begin
            // --- IDLE -> START (Triggered by asynchronous edge pulse) ---
            if (state == IDLE && start_bit_detected_pulse) begin
                state <= START_BIT_MIDPOINT;
                oversample_count <= 4'h0;
                // Reset data/error registers for new frame
                bit_count <= 4'h0;
                stop_bit_count <= 2'h0;
                r_rx_error <= 2'b00; 
                data_shift_reg <= 8'h00; // Reset shift register
            end

            // --- All other synchronous updates (Clocked by 16x enable pulse) ---
            else if (enable) begin 
                state <= next_state;
                
                // Oversample counter increments in all sampling states
                oversample_count <= oversample_count + 1'b1;
                
                // --- Stop Bit Sampling Logic (Handles increment on correct sample cycle) ---
                if (state == SAMPLE_STOP && oversample_count == 4'd15) begin
                    if (stop_bit_count <= r_stop_bits) begin 
                        // If the sampling succeeded, increment the stop bit counter
                        stop_bit_count <= stop_bit_count + 1'b1;
                    end
                end
            end
        end
    end

    // --- 2. Configuration Capture (Synchronous Logic) ---
    always @(posedge Clk) begin
        if (!reset_n) begin
            r_baud_rate <= 2'b00;
            r_data_bits <= 1'b0;
            r_stop_bits <= 1'b0;
            r_parity <= 2'b00;
        end
        // Capture config when IDLE AND handshake occurs
        else if (state == IDLE && config_valid && config_ready) begin
            r_baud_rate <= config_baud_rate;
            r_data_bits <= config_data_bits;
            r_stop_bits <= config_stop_bits;
            r_parity <= config_parity;
        end
    end

    // --- 3. Next State Logic (Combinational) ---
    always @(*) begin
        next_state = state; 

        case (state)
            IDLE: begin
                // Transitions out of IDLE are handled in the synchronous block (config or start bit detection)
                next_state = IDLE; 
            end

            START_BIT_MIDPOINT: begin
                // Wait 8 cycles (oversample_count goes from 0 to 7)
                if (oversample_count == 4'd7) begin 
                    next_state = SAMPLE_START_BIT;
                end
            end

            SAMPLE_START_BIT: begin
                // Sample Rx line to validate Start Bit (0)
                if (Rx == 1'b0) begin
                    next_state = SAMPLE_DATA_WAIT; 
                end else begin
                    // Start Bit was high: Error (Latch error in sync block)
                    next_state = OUTPUT_DATA; 
                end
            end

            SAMPLE_DATA_WAIT: begin
                // Wait 16 cycles (oversample_count goes from 0 to 15) for mid-bit sample
                if (oversample_count == 4'd15) begin 
                    // Check if last data bit was just sampled (bit_count is now data_length_val)
                    if (bit_count == data_length_val) begin
                        if (PARITY_EN)
                            next_state = SAMPLE_STOP; // Move to Parity/Stop sampling
                        else
                            next_state = SAMPLE_STOP; // Move to Stop only sampling
                    end else begin
                         next_state = SAMPLE_DATA_WAIT; // Sample next data bit
                    end
                end
            end
            
            SAMPLE_STOP: begin
                // Wait 16 cycles for sampling (oversample_count goes from 0 to 15)
                if (oversample_count == 4'd15) begin 
                    // Check if we sampled the required number of stop bits (r_stop_bits=0 for 1, 1 for 2)
                    if (stop_bit_count == r_stop_bits) begin 
                        // Last stop bit sampled. Check final value.
                        if (Rx == 1'b1) begin // Final stop bit is valid
                            next_state = OUTPUT_DATA;
                        end else begin
                            // Latch stop bit error
                            next_state = OUTPUT_DATA;
                        end
                    end else begin
                        next_state = SAMPLE_STOP; // Sample next stop bit
                    end
                end
            end
            
            OUTPUT_DATA: begin
                // Wait for Controller read handshake
                if (rx_ready && rx_valid) begin 
                    next_state = IDLE;
                end else begin
                    next_state = OUTPUT_DATA; // Wait for controller to be ready
                end
            end
            
            default: next_state = IDLE;
        endcase
    end

    // --- 4. Output Logic (Combinational) ---

    // config_ready: Asserted when IDLE (ready for config updates)
    assign config_ready = (state == IDLE); 

    // rx_valid: Asserted when data is ready to be read by the Controller
    assign rx_valid = (state == OUTPUT_DATA); 
    
    // rx_data: Output the latched data
    assign rx_data = r_received_data; 
    
    // rx_error: Output the latched error status
    assign rx_error = r_rx_error; 

    // --- 5. Data Assembly and Error Latching (Synchronous Logic - Continuation) ---
    always @(posedge Clk) begin
        // --- Data Bit Capture (Sampled at the end of the 16th cycle wait) ---
        if (state == SAMPLE_DATA_WAIT && enable && oversample_count == 4'd15) begin
             // Assemble data (LSB first)
            data_shift_reg <= {Rx, data_shift_reg[7:1]}; 
            bit_count <= bit_count + 1'b1;
        end
        
        // --- Parity Sample (Sampled on the 16th cycle wait after the last data bit) ---
        if (state == SAMPLE_DATA_WAIT && enable && oversample_count == 4'd15 && bit_count == data_length_val) begin
             r_sampled_parity_bit <= Rx;
        end
        
        // --- Finalize Data and Latch Errors (When transitioning to OUTPUT_DATA) ---
        if (next_state == OUTPUT_DATA) begin 
            // 1. Latch the final data
            r_received_data <= data_shift_reg; 
            
            // Reset error state before evaluation
            r_rx_error <= 2'b00; 

            // 2. Check Stop Bit Mismatch (Framing Error)
            // If the final sample point was 0 (stop bits should be 1)
            if (state == SAMPLE_STOP && Rx == 1'b0) begin
                r_rx_error <= 2'b10; // Stop bit mismatch
            end

            // 3. Check Parity Error (Only if parity is enabled and no framing error)
            if (PARITY_EN && r_rx_error == 2'b00) begin 
                // Calculate Parity of the Received Data (1 if ODD ones)
                // Use the full 8-bit shift register for XOR reduction
                calculated_data_parity <= ^data_shift_reg; 

                // Check against the sampled parity bit (r_sampled_parity_bit)
                if (r_parity == 2'b10) begin // EVEN Parity check (Expected parity bit is ~data_parity)
                    if (r_sampled_parity_bit != ~calculated_data_parity) begin 
                         r_rx_error <= 2'b01; // Parity Error
                    end
                end else if (r_parity == 2'b01) begin // ODD Parity check (Expected parity bit is data_parity)
                    if (r_sampled_parity_bit != calculated_data_parity) begin 
                         r_rx_error <= 2'b01; // Parity Error
                    end
                end
            end
        end

        // Reset rx_error upon successful read by Controller (Handshake)
        if (state == OUTPUT_DATA && rx_ready && rx_valid) begin
            r_rx_error <= 2'b00;
        end
    end

endmodule