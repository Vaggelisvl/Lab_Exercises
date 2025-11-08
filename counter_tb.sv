`timescale 1ns/1ps

module counter_tb;

    // ==========================================================================
    // Signal declarations for testbench
    // ==========================================================================
    logic       clk_i;
    logic       rstn_i;
    logic       load_i;
    logic       en_i;
    logic [4:0] data_i;
    logic [4:0] count_o;
    logic       match_o;

    // Variables for checking
    int error_count = 0;
    int test_count = 0;

    // Clock parameters
    parameter CLK_PERIOD = 10; // 10ns clock period (100MHz)

    // ==========================================================================
    // Instantiation of the module under test (DUT - Device Under Test)
    // ==========================================================================
    counter dut (
        .clk_i   (clk_i),
        .rstn_i  (rstn_i),
        .load_i  (load_i),
        .en_i    (en_i),
        .data_i  (data_i),
        .count_o (count_o),
        .match_o (match_o)
    );

    // ==========================================================================
    // Clock signal generation
    // ==========================================================================
    initial begin
        clk_i = 0;
        forever #(CLK_PERIOD/2) clk_i = ~clk_i;
    end

    // ==========================================================================
    // Task for checking expected value
    // ==========================================================================
    task check_value(
        input logic [4:0] expected_count,
        input logic       expected_match,
        input string      test_name
    );
        test_count++;
        #1; // Small delay to let signals settle after clock edge
        if (count_o !== expected_count || match_o !== expected_match) begin
            $display("[%0t ns] TEST FAILED: %s", $time, test_name);
            $display("          Expected: count_o=%0d, match_o=%0b", expected_count, expected_match);
            $display("          Got:      count_o=%0d, match_o=%0b", count_o, match_o);
            error_count++;
        end else begin
            $display("[%0t ns] PASS: %s (count_o=%0d, match_o=%0b)", $time, test_name, count_o, match_o);
        end
    endtask

    // ==========================================================================
    // Task for waiting one clock cycle
    // ==========================================================================
    task wait_clk(input int cycles = 1);
        repeat(cycles) @(posedge clk_i);
    endtask

    // ==========================================================================
    // Main test procedure (Test Stimulus)
    // ==========================================================================
    initial begin
        $display("==============================================================================");
        $display("Counter Testbench Started");
        $display("==============================================================================");

        // Signal initialization
        rstn_i = 1;
        load_i = 0;
        en_i   = 0;
        data_i = 5'd0;

        // ======================================================================
        // TEST 1: Asynchronous Reset
        // ======================================================================
        $display("\n[TEST 1] Asynchronous Reset Test");
        rstn_i = 0; // Activate reset (active low)
        #(CLK_PERIOD * 2);
        check_value(5'd0, 1'b0, "Reset - Counter should be 0");

        // Deactivate reset
        rstn_i = 1;
        wait_clk(1);
        check_value(5'd0, 1'b0, "After reset release - Counter should remain 0");

        // ======================================================================
        // TEST 2: Synchronous Load
        // ======================================================================
        $display("\n[TEST 2] Synchronous Load Test");

        // Load value 5
        data_i = 5'd5;
        load_i = 1;
        wait_clk(1);
        check_value(5'd5, 1'b0, "Load value 5");
        load_i = 0;

        // Load value 10 (match_o should activate)
        data_i = 5'd10;
        load_i = 1;
        wait_clk(1);
        check_value(5'd10, 1'b1, "Load value 10 - match_o should be 1");
        load_i = 0;

        // Load value 3 (match_o should activate)
        data_i = 5'd3;
        load_i = 1;
        wait_clk(1);
        check_value(5'd3, 1'b1, "Load value 3 - match_o should be 1");
        load_i = 0;

        // ======================================================================
        // TEST 3: Synchronous Counting with Enable
        // ======================================================================
        $display("\n[TEST 3] Counting with Enable Test");

        // Reset counter
        rstn_i = 0;
        #(CLK_PERIOD);
        rstn_i = 1;
        wait_clk(1);

        // Count from 0 to 15
        for (int i = 0; i <= 15; i++) begin
            if (i == 0) begin
                // Check initial value before enabling
                check_value(i[4:0], 1'b0, $sformatf("Count = %0d", i));
                en_i = 1;  // Enable counting after checking 0
            end else if (i == 3 || i == 10) begin
                check_value(i[4:0], 1'b1, $sformatf("Count = %0d (match expected)", i));
            end else begin
                check_value(i[4:0], 1'b0, $sformatf("Count = %0d", i));
            end
            if (i < 15) wait_clk(1);  // Don't wait after last check
        end

        en_i = 0;

        // ======================================================================
        // TEST 4: Hold Value without Enable
        // ======================================================================
        $display("\n[TEST 4] Hold Value Test");

        // Value should remain at 15
        wait_clk(3);
        check_value(5'd15, 1'b0, "Hold value at 15 (en_i=0)");

        // ======================================================================
        // TEST 5: Wrap-around at Maximum Value
        // ======================================================================
        $display("\n[TEST 5] Wrap-around Test");

        // Load maximum value (31 = 5'b11111)
        data_i = 5'd31;
        load_i = 1;
        wait_clk(1);
        check_value(5'd31, 1'b0, "Load maximum value (31)");
        load_i = 0;

        // Enable counting - should wrap to 0
        en_i = 1;
        wait_clk(1);
        check_value(5'd0, 1'b0, "Wrap-around from 31 to 0");

        // Continue counting
        wait_clk(1);
        check_value(5'd1, 1'b0, "Count continues to 1");

        wait_clk(1);
        check_value(5'd2, 1'b0, "Count continues to 2");

        wait_clk(1);
        check_value(5'd3, 1'b1, "Count reaches 3 - match_o active");

        en_i = 0;

        // ======================================================================
        // TEST 6: Load Priority Test
        // ======================================================================
        $display("\n[TEST 6] Load Priority Test");

        // Load value 20
        data_i = 5'd20;
        load_i = 1;
        en_i   = 0; // Only load active
        wait_clk(1);
        check_value(5'd20, 1'b0, "Load 20 with en_i=0");
        load_i = 0;

        // ======================================================================
        // TEST 7: Detailed Match Signal Test
        // ======================================================================
        $display("\n[TEST 7] Detailed Match Signal Test");

        // Check values that should match
        begin
            automatic int match_val;
            match_val = 3;
            data_i = match_val[4:0];
            load_i = 1;
            wait_clk(1);
            check_value(match_val[4:0], 1'b1,
                        $sformatf("Match test - value %0d should match", match_val));
            load_i = 0;

            match_val = 10;
            data_i = match_val[4:0];
            load_i = 1;
            wait_clk(1);
            check_value(match_val[4:0], 1'b1,
                        $sformatf("Match test - value %0d should match", match_val));
            load_i = 0;
        end

        // Check values that should NOT match
        begin
            automatic int non_match_val;

            non_match_val = 0;
            data_i = non_match_val[4:0];
            load_i = 1;
            wait_clk(1);
            check_value(non_match_val[4:0], 1'b0,
                        $sformatf("Non-match test - value %0d should not match", non_match_val));
            load_i = 0;

            non_match_val = 1;
            data_i = non_match_val[4:0];
            load_i = 1;
            wait_clk(1);
            check_value(non_match_val[4:0], 1'b0,
                        $sformatf("Non-match test - value %0d should not match", non_match_val));
            load_i = 0;

            non_match_val = 7;
            data_i = non_match_val[4:0];
            load_i = 1;
            wait_clk(1);
            check_value(non_match_val[4:0], 1'b0,
                        $sformatf("Non-match test - value %0d should not match", non_match_val));
            load_i = 0;

            non_match_val = 15;
            data_i = non_match_val[4:0];
            load_i = 1;
            wait_clk(1);
            check_value(non_match_val[4:0], 1'b0,
                        $sformatf("Non-match test - value %0d should not match", non_match_val));
            load_i = 0;

            non_match_val = 25;
            data_i = non_match_val[4:0];
            load_i = 1;
            wait_clk(1);
            check_value(non_match_val[4:0], 1'b0,
                        $sformatf("Non-match test - value %0d should not match", non_match_val));
            load_i = 0;
        end

        // ======================================================================
        // TEST 8: Full Count Cycle 0-31
        // ======================================================================
        $display("\n[TEST 8] Full Count Cycle 0-31 Test");

        // Reset
        rstn_i = 0;
        #(CLK_PERIOD);
        rstn_i = 1;
        wait_clk(1);

        // Count from 0 to 31 and wrap back to 0
        for (int i = 0; i <= 32; i++) begin
            automatic int expected_val = i % 32;
            automatic logic expected_match = (expected_val == 3 || expected_val == 10) ? 1'b1 : 1'b0;

            if (i == 0) begin
                // Check initial value before enabling
                check_value(expected_val[4:0], expected_match,
                            $sformatf("Full cycle count = %0d", expected_val));
                en_i = 1;  // Enable counting after checking 0
            end else begin
                check_value(expected_val[4:0], expected_match,
                            $sformatf("Full cycle count = %0d", expected_val));
            end
            wait_clk(1);
        end

        en_i = 0;

        // ======================================================================
        // Final check and results report
        // ======================================================================
        wait_clk(5);

        $display("\n==============================================================================");
        $display("Simulation Completed");
        $display("==============================================================================");
        $display("Total tests: %0d", test_count);
        $display("Failed tests: %0d", error_count);

        if (error_count == 0) begin
            $display("\n*** ALL TESTS PASSED ***\n");
        end else begin
            $display("\n*** TEST FAILED - %0d errors detected ***\n", error_count);
        end

        $display("==============================================================================\n");

        // Terminate simulation
        $finish;
    end

    // ==========================================================================
    // Simulation timeout for safety reasons
    // ==========================================================================
    initial begin
        #100000; // 100 us timeout
        $display("\n[TIMEOUT] Simulation exceeded 100 us; terminating.");
        $finish;
    end

endmodule
