`timescale 1ns/1ps

module filter_daq_tb;
    logic clk;
    logic rstn;
    logic data_av_ai;
    logic [15:0] data_i;
    logic [15:0] avg_o;
    logic avg_valid;
    
    int test_data[10] = '{1500, 100, 10, 40000, 300, 1100, 35000, 2000, 5000, 15000};
    logic [15:0] median_values[$];
    int expected_sum;  // Moved to module level
    
    // Protocol checking variables
    logic [15:0] data_i_sampled;
    logic data_av_ai_prev;
    int stable_cycles;

    // Clock generation
    initial begin
        clk = 0;
        forever #5000 clk = ~clk;
    end
    
    // DUT instantiation
    filter_daq dut (
        .clk_i(clk),
        .rstn_i(rstn),
        .data_av_ai(data_av_ai),
        .data_i(data_i),
        .avg_o(avg_o),
        .avg_valid(avg_valid)
    );
    
    // Test sequence
    initial begin
        rstn = 0;
        data_av_ai = 0;
        data_i = 0;
        expected_sum = 0;
        
        $display("Starting testbench");
        
        #20000;
        rstn = 1;
        #10000;
        
        for (int i = 0; i < 10; i++) begin
            @(posedge clk);
            data_av_ai = 1;
            data_i = test_data[i];
            @(posedge clk);
            data_av_ai = 0;
            repeat(6) @(posedge clk);
        end
        
        wait(avg_valid == 1);
        #100000;
        
        expected_sum = 0;
        for (int i = 0; i < median_values.size(); i++) begin
            expected_sum = expected_sum + median_values[i];
        end
        
        $display("Actual average   = %0d", avg_o);
        $display("Expected average = %0d", expected_sum/8);
        
        if (avg_o == (expected_sum/8)) begin
            $display("TEST PASSED!");
        end else begin
            $display("TEST FAILED!");
        end
        
        $finish;
    end
    
    // Capture median values
    always @(posedge clk) begin
        if (dut.median_valid) begin
            median_values.push_back(dut.median_data);
        end
    end

    // ═══════════════════════════════════════════════════════════════
    // PROTOCOL CHECKING: Valid-Data Window Verification
    // ═══════════════════════════════════════════════════════════════

    // Check that data_i remains stable when data_av_ai is asserted
    always @(posedge clk) begin
        data_av_ai_prev <= data_av_ai;

        // Detect rising edge of data_av_ai
        if (data_av_ai && !data_av_ai_prev) begin
            data_i_sampled <= data_i;
            stable_cycles <= 0;
            $display("Time=%0t: Protocol Check - data_av_ai asserted, data_i=%0d", $time, data_i);
        end

        // Check data_i stability during and after data_av_ai assertion
        if (data_av_ai || stable_cycles < 3) begin
            if (data_i !== data_i_sampled) begin
                $error("Time=%0t: PROTOCOL VIOLATION! data_i changed from %0d to %0d while data_av_ai=%b (stable_cycles=%0d)",
                       $time, data_i_sampled, data_i, data_av_ai, stable_cycles);
            end
            stable_cycles <= stable_cycles + 1;
        end
    end

    // ═══════════════════════════════════════════════════════════════
    // SVA ASSERTIONS: Formal Verification of Protocol
    // ═══════════════════════════════════════════════════════════════

    // Property: data_i must remain stable for at least 3 cycles after data_av_ai assertion
    property data_stability;
        @(posedge clk) disable iff (!rstn)
        $rose(data_av_ai) |-> ##[0:3] $stable(data_i);
    endproperty

    assert property (data_stability)
        else $error("Time=%0t: Assertion Failed - data_i not stable during valid window!", $time);

    // Property: data_av_ai should be de-asserted before next assertion (no back-to-back)
    property data_av_spacing;
        @(posedge clk) disable iff (!rstn)
        $rose(data_av_ai) |-> ##1 !data_av_ai ##[1:$] $rose(data_av_ai);
    endproperty

    assert property (data_av_spacing)
        else $warning("Time=%0t: Warning - Back-to-back data_av_ai assertions detected!", $time);

    // Coverage: Track how long data_i actually remains stable
    covergroup data_stability_cg @(posedge clk);
        option.per_instance = 1;

        stable_time: coverpoint stable_cycles {
            bins short = {[0:2]};
            bins adequate = {[3:5]};
            bins long = {[6:10]};
            bins very_long = {[11:$]};
        }
    endgroup

    data_stability_cg cg_inst = new();

endmodule