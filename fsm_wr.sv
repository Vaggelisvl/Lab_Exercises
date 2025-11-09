`timescale 1ns/1ps

// FSM for writing to BRAM (addresses 1-7 plus address 0 as 8th location)
module fsm_wr (
    input  logic        clk_i,
    input  logic        rstn_i,
    input  logic [15:0] median_i,
    input  logic        median_valid,
    output logic        wr_en,
    output logic [2:0]  wr_addr,
    output logic [15:0] wr_data,
    output logic        wr_done
);
    typedef enum logic [1:0] {
        IDLE    = 2'b00,
        WRITE   = 2'b01,
        WAIT    = 2'b10,
        DONE    = 2'b11
    } state_t;
    
    state_t state, next_state;
    logic [3:0] write_count;
    
    // State register
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end
    
    // Next state logic
    always_comb begin
        next_state = state;
        
        case (state)
            IDLE: begin
                if (median_valid && write_count < 4'd8)
                    next_state = WRITE;
                else if (write_count == 4'd8)
                    next_state = WAIT;
            end
            
            WRITE: begin
                if (write_count == 4'd8)
                    next_state = WAIT;
                else
                    next_state = IDLE;
            end
            
            WAIT: begin
                next_state = DONE;
            end
            
            DONE: begin
                next_state = DONE;
            end
            
            default: next_state = IDLE;
        endcase
    end
    
    // Output logic
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            wr_en <= 1'b0;
            wr_addr <= 3'd0;
            wr_data <= 16'h0;
            write_count <= 4'd0;
            wr_done <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    wr_en <= 1'b0;
                end
                
                WRITE: begin
                    wr_en <= 1'b1;
                    wr_data <= median_i;
                    // Write to (write_count % 7) + 1, which gives us addresses 1-7
                    // For write_count 0-6: addr = 1-7
                    // For write_count 7: addr = 0 (we'll handle this specially)
                    if (write_count == 4'd7)
                        wr_addr <= 3'd0;  // 8th write goes to address 0
                    else
                        wr_addr <= write_count[2:0] + 3'd1;  // First 7 writes go to 1-7
                    
                    write_count <= write_count + 1'b1;
                    $display("Time=%0t: FSM_WR writing to BRAM addr=%0d, data=%0d, write_count=%0d", 
                             $time, (write_count == 4'd7) ? 3'd0 : (write_count[2:0] + 3'd1), median_i, write_count + 1);
                end
                
                WAIT: begin
                    wr_en <= 1'b0;
                end
                
                DONE: begin
                    wr_en <= 1'b0;
                    wr_done <= 1'b1;
                end
                
                default: begin
                    wr_en <= 1'b0;
                end
            endcase
        end
    end
endmodule