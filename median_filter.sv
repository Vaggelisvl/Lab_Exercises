// Median filter for 3 values
module median_filter (
    input  logic        clk_i,
    input  logic        rstn_i,
    input  logic [15:0] reg_data [0:2],
    input  logic        data_valid,
    output logic [15:0] median_o,
    output logic        median_valid
);
    logic [15:0] sorted [0:2];
    
    // Combinational sorting network for 3 values
    always_comb begin
        // Initialize with input values
        sorted[0] = reg_data[0];
        sorted[1] = reg_data[1];
        sorted[2] = reg_data[2];
        
        // Compare and swap to find median
        // After this network, sorted[1] will be the median
        if (sorted[0] > sorted[1]) begin
            sorted[0] = reg_data[1];
            sorted[1] = reg_data[0];
        end
        
        if (sorted[1] > sorted[2]) begin
            automatic logic [15:0] temp = sorted[2];
            sorted[2] = sorted[1];
            sorted[1] = temp;
            
            if (sorted[0] > sorted[1]) begin
                temp = sorted[1];
                sorted[1] = sorted[0];
                sorted[0] = temp;
            end
        end
    end
    
    // Register output
    always_ff @(posedge clk_i or negedge rstn_i) begin
        if (!rstn_i) begin
            median_o <= 16'h0;
            median_valid <= 1'b0;
        end else begin
            median_valid <= data_valid;
            if (data_valid) begin
                median_o <= sorted[1]; // Middle value is the median
            end
        end
    end
endmodule