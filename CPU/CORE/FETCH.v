`include "sabit_veriler.vh"

module FETCH (
    input clk,
    input reset,
    input stallF,
    input stallD,
    input flushD,    
    input pc_src,
    input [`DATA_WIDTH-1:0] branch_target,
    input [`DATA_WIDTH-1:0] instruction_in;
    input cpu_halt,
    output     [`DATA_WIDTH-1:0] r_addr,
    output reg [`DATA_WIDTH-1:0] instruction_out, 
    output reg [`DATA_WIDTH-1:0] pc_4_out, 
    output reg [`DATA_WIDTH-1:0] pc_out 
);

    wire [31:0] pc;
    wire [31:0] pc_4_out_reg;
    reg [31:0] pc_out_reg;


    I_CACHE I_CACHE(
        .clk(clk),
        .reset(reset),
        .we(loader_we),
        .inst_in(loader_data),
        .w_addr(cache_w_addr>>2),
        .r_addr(pc_out_reg>>2),
        .inst_out(instruction_out_reg)
    );
    

    assign pc = (pc_src) ? (branch_target) : (pc_4_out_reg);
    //PC
    always @(posedge clk) begin
        if (reset) begin
            pc_out_reg <= `FIRST_ADDR;
        end
        else if(load_done)begin //Burasını şu anlık bırakıyorum, çünkü UART ve SPI arayüzlerini nasıl bir şekilde anlayıp onların bulunduğu memory kısmına gideceğiz bilmiyorum.
            pc_out_reg <= `UART_ADDR; 
        end
        else if (~stallF) begin
            pc_out_reg <= pc;
        end
    end 
    assign r_addr = pc_out_reg>>2;
    assign pc_4_out_reg = pc_out_reg + 4;
    always @(posedge clk) begin
        if (flushD) begin
            pc_4_out <= 0;
            pc_out <= 0;
            instruction_out <= 0;
        end
        else if(~stallD)begin
            pc_4_out <= pc_4_out_reg;
            pc_out <= pc_out_reg;
            instruction_out <= instruction_in;
        end
    end
   

endmodule