`timescale 1ns/1ps

// FSM for reading from BRAM (addresses 1-7, then 0)
module fsm_rd (
    input  logic        clk_i,
    input  logic        rstn_i,
    input  logic        wr_done,
    input  logic [15:0] rd_data,
    output logic        rd_en,
    output logic [2:0]  rd_addr,
    output logic [15:0] avg_o,
    output logic        avg_valid
);
    typedef enum logic [3:0] {
        IDLE       = 4'b0000,
        WAIT_BRAM1 = 4'b0001,
        WAIT_BRAM2 = 4'b0010,
        WAIT_BRAM3 = 4'b0011,
        PRIME_READ = 4'b0100,
        WAIT_PRIME = 4'b0101,
        READ       = 4'b0110,
        WAIT_PIPE1 = 4'b0111,
        WAIT_PIPE2 = 4'b1000,
        ACCUMULATE = 4'b1001,
        CALC       = 4'b1010,
        DONE       = 4'b1011
    } state_t;
    
    state_t state, next_state;
    logic [3:0] read_count;
    logic [31:0] sum;
    
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end
    
    always_comb begin
        next_state = state;
        
        case (state)
            IDLE: if (wr_done) next_state = WAIT_BRAM1;
            WAIT_BRAM1: next_state = WAIT_BRAM2;
            WAIT_BRAM2: next_state = WAIT_BRAM3;
            WAIT_BRAM3: next_state = PRIME_READ;
            PRIME_READ: next_state = WAIT_PRIME;
            WAIT_PRIME: next_state = READ;
            READ: next_state = WAIT_PIPE1;
            WAIT_PIPE1: next_state = WAIT_PIPE2;
            WAIT_PIPE2: next_state = ACCUMULATE;
            
            ACCUMULATE: begin
                if (read_count == 4'd8)  // Changed from 7 to 8
                    next_state = CALC;
                else
                    next_state = READ;
            end
            
            CALC: next_state = DONE;
            DONE: next_state = DONE;
            default: next_state = IDLE;
        endcase
    end
    
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            rd_en <= 1'b0;
            rd_addr <= 3'd0;
            read_count <= 4'd0;
            sum <= 32'h0;
            avg_o <= 16'h0;
            avg_valid <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    rd_en <= 1'b0;
                    read_count <= 4'd1;  // Start at 1, not 0
                    sum <= 32'h0;
                    avg_valid <= 1'b0;
                end
                
                WAIT_BRAM1, WAIT_BRAM2, WAIT_BRAM3: begin
                    rd_en <= 1'b0;
                end
                
                PRIME_READ: begin
                    rd_en <= 1'b1;
                    rd_addr <= 3'd1;
                    $display("Time=%0t: FSM_RD PRIME READ addr=1", $time);
                end
                
                WAIT_PRIME: begin
                    rd_en <= 1'b0;
                end
                
                READ: begin
                    rd_en <= 1'b1;
                    // read_count starts at 1, so first read is addr 2
                    if (read_count == 4'd8)
                        rd_addr <= 3'd0;
                    else
                        rd_addr <= read_count[2:0] + 3'd1;
                    $display("Time=%0t: FSM_RD READ addr=%0d, read_count=%0d", 
                             $time, (read_count == 4'd8) ? 3'd0 : (read_count[2:0] + 3'd1), read_count);
                end
                
                WAIT_PIPE1, WAIT_PIPE2: begin
                    rd_en <= 1'b0;
                end
                
                ACCUMULATE: begin
                    sum <= sum + rd_data;
                    read_count <= read_count + 1'b1;
                    $display("Time=%0t: FSM_RD ACCUMULATE read_count=%0d, data=%0d, sum=%0d", 
                             $time, read_count, rd_data, sum + rd_data);
                end
                
                CALC: begin
                    avg_o <= sum[18:3];
                    $display("Time=%0t: FSM_RD CALC sum=%0d, avg=%0d", $time, sum, sum[18:3]);
                end
                
                DONE: begin
                    avg_valid <= 1'b1;
                end
            endcase
        end
    end
endmodule