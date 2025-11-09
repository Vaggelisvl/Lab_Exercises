`timescale 1ns/1ps

//═══════════════════════════════════════════════════════════════════════════
//                      FILTER DAQ - TOP MODULE
//═══════════════════════════════════════════════════════════════════════════
//
// Description:
//   Data acquisition system with median filtering and averaging.
//   Samples asynchronous data on trigger, filters with 3-tap median,
//   stores 8 samples in BRAM, and calculates average.
//
//═══════════════════════════════════════════════════════════════════════════
//                    INTERFACE TIMING SPECIFICATION
//═══════════════════════════════════════════════════════════════════════════
//
// ASYNCHRONOUS INPUTS (Clock Domain Crossing):
//   - data_av_ai: Asynchronous data available trigger (from external system)
//   - data_i[15:0]: Asynchronous data input (from external sensor/source)
//
// TIMING PROTOCOL (CONTRACTUAL REQUIREMENT):
//
//   When the external system (Producer) asserts data_av_ai:
//
//   1. SETUP TIME (T_SETUP):
//      → data_i MUST be stable for at least T_SETUP BEFORE data_av_ai rises
//      → T_SETUP ≥ 1 clock cycle (10ns @ 100MHz)
//
//   2. HOLD TIME (T_HOLD):
//      → data_i MUST remain stable for at least T_HOLD AFTER data_av_ai rises
//      → T_HOLD ≥ 3 clock cycles (30ns @ 100MHz)
//
//   3. TOTAL VALID-DATA WINDOW (T_VALID):
//      → T_VALID = T_SETUP + T_HOLD ≥ 4 clock cycles (40ns @ 100MHz)
//
// TIMING DIAGRAM (@ 100MHz, 10ns period):
//
//   Time (ns): 0    10   20   30   40   50
//              ↓    ↓    ↓    ↓    ↓    ↓
//   clk_i:     ┐  ┌─┐  ┌─┐  ┌─┐  ┌─┐  ┌─
//              └──┘ └──┘ └──┘ └──┘ └──┘ └──
//   Cycle:     0    1    2    3    4    5
//
//   data_i:    1500 ════════════════════════ 2000
//              └───────────────────────────┘
//                   VALID WINDOW (40ns)
//
//   data_av_ai: ────┐                   ┌────
//                   └───────────────────┘
//                   ↑                   ↑
//              Assert @ 10ns       De-assert @ 40ns
//
// INTERNAL OPERATION:
//   - Synchronizer latency: 2 clock cycles
//   - data_i sampled at cycle 2 (20ns after trigger)
//   - Safety margin: T_HOLD - T_SYNC = 30ns - 20ns = 10ns (1 cycle)
//
// VIOLATION CONSEQUENCES:
//   ⚠️ If T_HOLD < 3 cycles:
//      → Setup/Hold time violation in shift_register
//      → Possible metastability
//      → Corrupted data samples
//      → Incorrect median/average calculations
//      → UNDEFINED BEHAVIOR
//
//   ⚠️ Responsibility: EXTERNAL SYSTEM (Producer)
//      The external system MUST guarantee the timing requirements!
//      This module assumes compliant behavior.
//
// VERIFICATION:
//   - See filter_daq_tb.sv for SVA assertions that check this protocol
//   - See filter_daq_tb_protocol_violation.sv for violation test scenarios
//
// EXAMPLE COMPLIANT SEQUENCE:
//   @(posedge external_clk);
//   data_i = 1500;              // Set data
//   #10ns;                      // Wait T_SETUP
//   data_av_ai = 1;             // Assert trigger
//   @(posedge external_clk);
//   data_av_ai = 0;             // De-assert after 1 cycle
//   repeat(3) @(posedge clk_i); // Keep data_i stable for T_HOLD
//   data_i = 2000;              // NOW safe to change
//
//═══════════════════════════════════════════════════════════════════════════

module filter_daq (
    input  logic        clk_i,       // System clock (e.g., 100MHz)
    input  logic        rstn_i,      // Active-low asynchronous reset
    input  logic        data_av_ai,  // Async data available trigger (see timing spec above!)
    input  logic [15:0] data_i,      // Async data input (must be stable per timing spec!)
    output logic [15:0] avg_o,       // Average of 8 median-filtered samples
    output logic        avg_valid    // Average result valid flag
);
    // Internal signals
    logic data_av_sync;
    logic [15:0] reg_data [0:2];
    logic data_valid;
    logic [15:0] median_data;
    logic median_valid;
    
    // BRAM signals - Port A (Write)
    logic        wea_bit;
    logic [2:0]  addra;
    logic [15:0] dina;
    
    // BRAM signals - Port B (Read)
    logic        enb;
    logic [2:0]  addrb;
    logic [15:0] doutb;
    
    // FSM signals
    logic wr_done;
    
    // Instantiate synchronizer
    synchronizer sync_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .async_in(data_av_ai),
        .sync_out(data_av_sync)
    );
    
    // Instantiate shift register
    shift_register shift_reg_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .data_av_sync(data_av_sync),
        .data_i(data_i),
        .reg_data(reg_data),
        .data_valid(data_valid)
    );
    
    // Instantiate median filter
    median_filter median_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .reg_data(reg_data),
        .data_valid(data_valid),
        .median_o(median_data),
        .median_valid(median_valid)
    );
    
    // Instantiate FSM write
    fsm_wr fsm_wr_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .median_i(median_data),
        .median_valid(median_valid),
        .wr_en(wea_bit),
        .wr_addr(addra),
        .wr_data(dina),
        .wr_done(wr_done)
    );
    
    // Instantiate BRAM - use concatenation to create the array
    blk_mem_gen_0 bram_inst (
        .clka(clk_i),
        .wea({wea_bit}),        // Use concatenation to create 1-bit array
        .addra(addra),
        .dina(dina),
        .clkb(clk_i),
        .enb(enb),
        .web(1'b0),
        .dinb(16'h0),
        .addrb(addrb),
        .doutb(doutb)
    );
    
    // Instantiate FSM read
    fsm_rd fsm_rd_inst (
        .clk_i(clk_i),
        .rstn_i(rstn_i),
        .wr_done(wr_done),
        .rd_data(doutb),
        .rd_en(enb),
        .rd_addr(addrb),
        .avg_o(avg_o),
        .avg_valid(avg_valid)
    );
endmodule