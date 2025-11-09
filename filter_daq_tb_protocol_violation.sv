`timescale 1ns/1ps

// Testbench που ΠΑΡΑΒΙΑΖΕΙ το protocol για εκπαιδευτικούς λόγους
module filter_daq_tb_protocol_violation;
    logic clk;
    logic rstn;
    logic data_av_ai;
    logic [15:0] data_i;
    logic [15:0] avg_o;
    logic avg_valid;

    // Clock generation @ 100MHz (10ns period)
    initial begin
        clk = 0;
        forever #5 clk = ~clk;  // 5ns half-period = 10ns full period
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

    // ═══════════════════════════════════════════════════════════════
    // TEST 1: CORRECT PROTOCOL (Baseline)
    // ═══════════════════════════════════════════════════════════════
    task test_correct_protocol();
        $display("\n========================================");
        $display("TEST 1: CORRECT PROTOCOL");
        $display("========================================");

        // Sample 1: data_i stable for 40ns (4 cycles)
        @(posedge clk);
        data_i = 1000;
        #10;  // Wait 1 cycle (setup time)
        @(posedge clk);
        data_av_ai = 1;
        $display("Time=%0t: data_av_ai=1, data_i=%0d", $time, data_i);
        @(posedge clk);
        data_av_ai = 0;
        repeat(3) @(posedge clk);  // Hold time: 3 cycles
        $display("Time=%0t: data_i still stable, OK to change now", $time);
        data_i = 2000;  // Safe to change now

        repeat(5) @(posedge clk);
    endtask

    // ═══════════════════════════════════════════════════════════════
    // TEST 2: PROTOCOL VIOLATION - Early Data Change
    // ═══════════════════════════════════════════════════════════════
    task test_early_data_change();
        $display("\n========================================");
        $display("TEST 2: PROTOCOL VIOLATION - Early Change");
        $display("========================================");
        $display("WARNING: This test INTENTIONALLY violates protocol!");

        @(posedge clk);
        data_i = 3000;
        #10;  // Setup time
        @(posedge clk);
        data_av_ai = 1;
        $display("Time=%0t: data_av_ai=1, data_i=%0d", $time, data_i);
        @(posedge clk);
        data_av_ai = 0;

        // VIOLATION: Change data_i too early (only 1 cycle hold time)
        @(posedge clk);
        $display("Time=%0t: VIOLATION! Changing data_i too early!", $time);
        data_i = 4000;  // ❌ TOO EARLY!

        repeat(5) @(posedge clk);
    endtask

    // ═══════════════════════════════════════════════════════════════
    // TEST 3: PROTOCOL VIOLATION - Data Changes During Assertion
    // ═══════════════════════════════════════════════════════════════
    task test_data_change_during_assertion();
        $display("\n========================================");
        $display("TEST 3: PROTOCOL VIOLATION - Change During Assertion");
        $display("========================================");

        @(posedge clk);
        data_i = 5000;
        #10;
        @(posedge clk);
        data_av_ai = 1;
        $display("Time=%0t: data_av_ai=1, data_i=%0d", $time, data_i);

        // VIOLATION: Change data_i WHILE data_av_ai is still high!
        #5;  // Half cycle later
        $display("Time=%0t: VIOLATION! Changing data_i while data_av_ai=1!", $time);
        data_i = 6000;  // ❌ WORST VIOLATION!

        #5;
        @(posedge clk);
        data_av_ai = 0;

        repeat(5) @(posedge clk);
    endtask

    // ═══════════════════════════════════════════════════════════════
    // TEST 4: RACE CONDITION - Change at Clock Edge
    // ═══════════════════════════════════════════════════════════════
    task test_race_condition();
        $display("\n========================================");
        $display("TEST 4: RACE CONDITION - Change at Clock Edge");
        $display("========================================");

        @(posedge clk);
        data_i = 7000;
        #10;
        @(posedge clk);
        data_av_ai = 1;
        $display("Time=%0t: data_av_ai=1, data_i=%0d", $time, data_i);
        @(posedge clk);
        data_av_ai = 0;
        @(posedge clk);

        // VIOLATION: Change EXACTLY at clock edge (race condition)
        fork
            begin
                @(posedge clk);  // This happens at the same time as flip-flop sampling!
                data_i = 8000;  // ❌ RACE!
                $display("Time=%0t: RACE CONDITION! data_i changed at clock edge!", $time);
            end
        join

        repeat(5) @(posedge clk);
    endtask

    // ═══════════════════════════════════════════════════════════════
    // MAIN TEST
    // ═══════════════════════════════════════════════════════════════
    initial begin
        $display("========================================");
        $display("Protocol Violation Testbench");
        $display("Clock Period: 10ns (100MHz)");
        $display("Required Hold Time: 3 clock cycles (30ns)");
        $display("========================================");

        // Initialize
        rstn = 0;
        data_av_ai = 0;
        data_i = 0;

        #25;  // 2.5 cycles
        rstn = 1;
        #15;  // Wait for reset to propagate

        // Run tests
        test_correct_protocol();
        test_early_data_change();
        test_data_change_during_assertion();
        test_race_condition();

        #100;
        $display("\n========================================");
        $display("Simulation Complete");
        $display("Check for $error messages above!");
        $display("========================================");
        $finish;
    end

    // ═══════════════════════════════════════════════════════════════
    // MONITORING
    // ═══════════════════════════════════════════════════════════════

    // Monitor all signals
    always @(posedge clk) begin
        if (rstn) begin
            $display("Time=%0t: clk=↑ data_i=%0d data_av_ai=%b data_av_sync=%b",
                     $time, data_i, data_av_ai, dut.data_av_sync);
        end
    end

    // Detect when shift register captures data
    always @(posedge clk) begin
        if (dut.data_av_sync) begin
            $display("Time=%0t: *** SHIFT REGISTER CAPTURES: data_i=%0d ***",
                     $time, data_i);
        end
    end

endmodule

