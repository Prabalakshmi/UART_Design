# Verilog UART Implementation

This project contains the Verilog source code for a Universal Asynchronous Receiver-Transmitter (UART). The design is based on the requirements specified in the `ECE4/530 Digital Hardware Design` course project.

## Project Overview

A UART is a serial communication protocol that allows for asynchronous data transfer between two devices. This implementation includes the core modules required for basic UART functionality, including a configurable baud rate generator, a transmitter, and a receiver.

## Implemented Modules

*   **Baud Rate Generator (`Baud_generator.v`)**: Generates the necessary clock ticks for the transmitter and receiver based on a selectable baud rate (9600, 19200, 57600, 115200). It supports oversampling for the receiver.
*   **Transmitter (`Tx_FSM.v`)**: Handles the parallel-to-serial conversion of data. It takes 8-bit data and transmits it serially, adding start, parity, and stop bits.
*   **Receiver (`Rx_Module.v`)**: Handles the serial-to-parallel conversion of data. It detects the start bit, samples the incoming data stream, and makes the 8-bit data available.
*   **Supporting Modules**:
    *   `Freq_generator.v`: Generates a specific frequency.
    *   `edge_detection.v`: Detects the rising edge of a signal.
    *   `Mux_Baud_Selector.v`: Selects the baud rate.
    *   `Sync_Start_Edge.v`: Synchronizes the start edge detection.

## Missing Components

This project is currently incomplete. The following modules still need to be implemented as per the project specification:

*   **UART Controller**: A top-level FSM that manages the registers and controls the interaction between the system and the UART's receiver/transmitter.
*   **Top-Level Module**: The final module that instantiates and connects the Controller, Receiver, and Transmitter.

## How to Use

The existing modules can be simulated using a Verilog simulator (e.g., ModelSim, Vivado Simulator).

*   **Receiver Simulation**: Use the `Rx_tb.v` testbench to test the `Rx_Module.v`.
*   **Transmitter Simulation**: Use the `Tx_module_tb.v` testbench to test the `Tx_FSM.v`.

## Future Work

1.  **Implement the UART Controller**: Create the controller module with its register map and control logic.
2.  **Implement the Top-Level Module**: Integrate all components (Controller, Receiver, Transmitter) into a final top-level design.
3.  **Create a Baud Generator Testbench**: Develop a dedicated testbench to fully validate the baud generator's functionality across all configurations.
