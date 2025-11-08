module counter (
    // Inputs
    input  logic       clk_i,      // Clock (active on rising edge)
    input  logic       rstn_i,     // Asynchronous reset (active low)
    input  logic       load_i,     // Synchronous load request
    input  logic       en_i,       // Synchronous count enable
    input  logic [4:0] data_i,     // Data to load (5-bit)

    // Outputs
    output logic [4:0] count_o,    // Counter value (5-bit)
    output logic       match_o     // 1 when count_o is 3 or 10
);

    // ======================================================================
    // Sequential logic: counter register
    // ======================================================================
    // Priority: reset > load > enable > hold
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            // Asynchronous reset: force counter to 0
            count_o <= 5'b00000;
        end else begin
            // In this design, load and enable are not intended to be active
            // at the same time. Flag it if it happens in simulation.
            assert (!(load_i && en_i))
                else $error("counter: load_i and en_i must not be 1 at the same time");
            // synthesis translate_on

            if (load_i) begin
                // Synchronous load on rising edge
                count_o <= data_i;
            end else if (en_i) begin
                // Synchronous increment; wraps naturally at 5 bits
                count_o <= count_o + 1'b1;
            end
            // Otherwise, hold current value
        end
    end

    // ======================================================================
    // Combinational logic: value check (match on 3 or 10)
    // ======================================================================
    always_comb begin
        match_o = (count_o == 5'd3) || (count_o == 5'd10);
    end

endmodule
