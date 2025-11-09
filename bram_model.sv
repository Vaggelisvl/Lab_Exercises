`timescale 1ns/1ps
module blk_mem_gen_0 (
    input  logic        clka,
    input  logic        wea,
    input  logic [2:0]  addra,
    input  logic [15:0] dina,
    input  logic        clkb,
    input  logic        enb,
    input  logic [2:0]  addrb,
    output logic [15:0] doutb
);
    // Memory array
    logic [15:0] mem [0:7];
    
    // Port A: Write
    always_ff @(posedge clka) begin
        if (wea) begin
            mem[addra] <= dina;
            $display("BRAM Write: addr=%0d, data=%0d", addra, dina);
        end
    end
    
    // Port B: Read
    always_ff @(posedge clkb) begin
        if (enb) begin
            doutb <= mem[addrb];
            $display("BRAM Read: addr=%0d, data=%0d", addrb, mem[addrb]);
        end
    end
    
    // Initialize memory for simulation
    initial begin
        for (int i = 0; i < 8; i++) begin
            mem[i] = 16'h0;
        end
    end
endmodule