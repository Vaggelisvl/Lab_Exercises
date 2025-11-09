`timescale 1ns/1ps
module shift_register (
    input  logic        clk_i,
    input  logic        rstn_i,
    input  logic        data_av_sync,
    input  logic [15:0] data_i,
    output logic [15:0] reg_data [0:2],
    output logic        data_valid
);
    logic [1:0] count;
    
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            reg_data[0] <= 16'h0;
            reg_data[1] <= 16'h0;
            reg_data[2] <= 16'h0;
            count <= 2'b0;
            data_valid <= 1'b0;
        end else begin
            if (data_av_sync) begin
                // Shift data through register
                reg_data[0] <= data_i;
                reg_data[1] <= reg_data[0];
                reg_data[2] <= reg_data[1];
                
                // Count up to 3 to ensure we have valid median
                if (count < 2'd3) begin
                    count <= count + 1'b1;
                    data_valid <= (count == 2'd2); // Valid after 3rd sample
                end else begin
                    data_valid <= 1'b1;
                end
            end else begin
                data_valid <= 1'b0;
            end
        end
    end
endmodule