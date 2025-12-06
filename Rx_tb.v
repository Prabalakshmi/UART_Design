`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/04/2025 11:32:55 AM
// Design Name: 
// Module Name: Rx_tb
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



module Rx_tb;

    // --- 1. System Parameters ---
    localparam SYSTEM_CLK_FREQ = 125_000_000;
    localparam CLK_PERIOD      = 1000000000 / SYSTEM_CLK_FREQ; // 8 ns

    // --- 2. Testbench Signals (Inputs to DUT) ---
    reg Clk;
    reg reset_n;
    reg Rx;                       // UART RX input
    
    // Configuration Interface
    reg config_valid;
    reg [1:0] config_baud_rate;
    reg config_data_bits;
    reg config_stop_bits;
    reg [1:0] config_parity;
    
    // Read Interface
    reg rx_ready;                 // Controller is ready to read

    // --- 3. DUT Outputs (Outputs from DUT) ---
    wire config_ready;
    wire rx_valid;
    wire [7:0] rx_data;
    wire [1:0] rx_error;
    
    wire enable; // 16x Baud Pulse

    // --- 4. Instantiations ---

    // A. Baud Generator (16x Oversampling for Receiver)
    Baud_generator #(.sampling_rate(16), .SYSTEM_CLK_FREQ(SYSTEM_CLK_FREQ)) u_baud_gen (
        .system_clock(Clk),
        .reset_n(reset_n),
        .baud_sel(config_baud_rate), 
        .baud_output(enable) 
    );
    
    // B. Receiver Module (DUT)
    Rx_Module u_rx_module (
        .Clk(Clk),
        .reset_n(reset_n),
        .Rx(Rx),
        .config_valid(config_valid),
        .config_ready(config_ready),
        .config_baud_rate(config_baud_rate),
        .config_data_bits(config_data_bits),
        .config_stop_bits(config_stop_bits),
        .config_parity(config_parity),
        .rx_ready(rx_ready),
        .rx_valid(rx_valid),
        .rx_data(rx_data),
        .rx_error(rx_error)
    );

    // --- 5. Clock Generation ---
    initial begin
        Clk = 1'b0;
        forever #(CLK_PERIOD / 2) Clk = ~Clk;
    end

    // --- 6. Task: Baud Delay (Helper for accurate timing) ---
    // Calculates and waits for the precise time of one bit period (1/Baud Rate).
    task baud_delay;
        input [1:0] p_baud;
        reg [23:0] bit_time_ns; // Enough width for 104.16 us

        begin
            case (p_baud)
                2'b00: bit_time_ns = 24'd104167; // 9.6k Hz
                2'b01: bit_time_ns = 24'd52083;  // 19.2k Hz
                2'b10: bit_time_ns = 24'd17361;  // 57.6k Hz
                2'b11: bit_time_ns = 24'd8681;   // 115.2k Hz
                default: bit_time_ns = 24'd104167;
            endcase
            #bit_time_ns;
        end
    endtask

    // --- 7. Task: Configuration Update (Controller Write) ---
    task config_receiver;
        input [1:0] p_baud;
        input p_data_bits;
        input p_stop_bits;
        input [1:0] p_parity;
    begin
        $display("@%0t: Configuring: Baud=%b, Data=%b, Parity=%b", $time, p_baud, p_data_bits, p_parity);
        
        // 1. Set inputs
        config_baud_rate = p_baud;
        config_data_bits = p_data_bits;
        config_stop_bits = p_stop_bits;
        config_parity = p_parity;

        // 2. Wait for config_ready (Receiver is IDLE)
        @(posedge Clk) while (!config_ready) @(posedge Clk);

        // 3. Handshake (Capture cycle)
        config_valid = 1'b1;
        @(posedge Clk); 
        config_valid = 1'b0; // De-assert valid
        #10; // short delay to clear valid
    end
    endtask

    // --- 8. Task: UART Frame Generation (External Transmitter) ---
task generate_uart_frame;
    input [1:0] p_baud;
    input p_data_bits;
    input p_stop_bits;
    input [1:0] p_parity;
    input [7:0] p_data;
    input p_corrupt; // 1 to corrupt the stop bit for error check
    
    // DECLARE: Use 'automatic' for local scope, but DO NOT INITIALIZE HERE.
    automatic reg [7:0] shifted_data; 
    automatic reg parity_bit_calc;
    automatic integer i;
    
begin
    // --- INITIALIZE HERE (First procedural statement) ---
    shifted_data = p_data; 
    
    // 1. IDLE (Ensure high before start)
    Rx = 1'b1;
    #1000; 
    
    // 2. START BIT (LOW) - This triggers the edge detector
    Rx = 1'b0;
    baud_delay(p_baud);
    
    // 3. DATA BITS (LSB first)
    for (i = 0; i < (p_data_bits ? 8 : 7); i = i + 1) begin
        Rx = shifted_data[0];
        shifted_data = shifted_data >> 1; // Shifts the data out
        baud_delay(p_baud);
    end
    
    // 4. PARITY BIT
    if (p_parity != 2'b00) begin
        // Calculate parity bit based on project rules
        parity_bit_calc = (p_parity == 2'b01) ? (^p_data) : (~^p_data);
        
        // If corruption is requested, flip the parity bit
        if (p_corrupt == 2'b10) Rx = ~parity_bit_calc; 
        else Rx = parity_bit_calc;
        
        baud_delay(p_baud);
    end
    
    // 5. STOP BIT(s) (HIGH)
    for (i = 0; i < (p_stop_bits ? 2 : 1); i = i + 1) begin
        // Framing Error Injection: If p_corrupt is 1, set the stop bit low (Error 2'b10)
        if (p_corrupt == 2'b01) Rx = 1'b0; 
        else Rx = 1'b1;
        
        baud_delay(p_baud);
    end
    
    // 6. Return to IDLE
    Rx = 1'b1;
end
endtask

    // --- 9. Task: Controller Read Monitor (Runs Concurrently) ---
    // Continuously reads data from the receiver when valid.
    task monitor_rx_read;
        begin
            // Wait until receiver has valid data
            @(posedge Clk) while (!rx_valid) @(posedge Clk);

            // Handshake: Controller reads the data
            rx_ready = 1'b1;
            @(posedge Clk);
            rx_ready = 1'b0;

            // Log results
            $display("-> @%0t: RECEIVED: 0x%h, ERROR: %b (00=None, 01=Parity, 10=Framing)", 
                     $time, rx_data, rx_error);
        end
    endtask

    // --- 10. Test Sequence ---
    initial begin
        // Initialize Control Signals
        reset_n = 1'b0;
        config_valid = 1'b0;
        rx_ready = 1'b0;
        Rx = 1'b1; // RX line must be high during idle
        
        // Apply Reset
        #100;
        reset_n = 1'b1;
        $display("@%0t: Reset Released. Starting tests.", $time);
        
       // --- PART A: Sequential Test Execution ---
    // Start the sequential tests. The parallel monitor task will be nested inside.
    
    // NESTED PARALLEL BLOCK SETUP:
    fork // Start parallel block
        forever monitor_rx_read; // Thread 1: Monitor runs continuously

        begin // Thread 2: Sequential Test Runner
            
            // --- TEST 1: Standard 8N1 @ 9.6k (Success) ---
            $display("\n--- TEST 1: 8N1 @ 9.6k, Data 0xAA (No Parity) ---");
            config_receiver(2'b00, 1'b1, 1'b0, 2'b00); 
            generate_uart_frame(2'b00, 1'b1, 1'b0, 2'b00, 8'hAA, 2'b00); 
            #50000; 

            // --- TEST 2: 7E2 @ 19.2k (Success, Even Parity) ---
            $display("\n--- TEST 2: 7E2 @ 19.2k, Data 0x55 (4 ones - Even) ---");
            config_receiver(2'b01, 1'b0, 1'b1, 2'b10); 
            generate_uart_frame(2'b01, 1'b0, 1'b1, 2'b10, 8'h55, 2'b00); 
            #50000; 

            // --- TEST 3: 8O1 @ 115.2k (Success, Odd Parity) ---
            $display("\n--- TEST 3: 8O1 @ 115.2k, Data 0xA5 (4 ones - Even) ---");
            config_receiver(2'b11, 1'b1, 1'b0, 2'b01); 
            generate_uart_frame(2'b11, 1'b1, 1'b0, 2'b01, 8'hA5, 2'b00); 
            #10000; 

            // --- TEST 4: ERROR CHECK (Parity Corrupted) ---
            $display("\n--- TEST 4: ERROR - Parity Corrupted (2'b01) ---");
            generate_uart_frame(2'b11, 1'b1, 1'b0, 2'b01, 8'hA5, 2'b10); 
            #10000;

            // --- TEST 5: ERROR CHECK (Framing Error) ---
            $display("\n--- TEST 5: ERROR - Framing Error (2'b10) ---");
            generate_uart_frame(2'b11, 1'b1, 1'b0, 2'b01, 8'h5A, 2'b01); 
            #10000;
            
            // Final cleanup and simulation termination
            $display("\n--- Simulation Complete ---");
            #1000;

            $finish; // This command terminates the entire simulation (and this thread)
        end // End Thread 2: Sequential Test Runner
    join // <-- Waits for all threads (including 'forever monitor') to finish. 
         // Since $finish is called, this join is technically satisfied by the termination.

end // Closes the initial block
endmodule