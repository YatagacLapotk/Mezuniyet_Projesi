`include "sabit_veriler.vh"

module MEM (
    input clk,
    input reset,
    input [`DATA_WIDTH-1:0] execute_result_in,
    input [`DATA_WIDTH-1:0] mem_write_data,
    input [`WB_CNTRL-1:0] wb_controlM,
    input reg_write,
    input mem_write,
    input req_xm,
    input [`DATA_WIDTH-1:0] pc_4,
    input [`ADDRESS_WIDTH-1:0] rdM,
    input [`FUNCT3_WIDTH-1:0] funct3_in,
    output [`ADDRESS_WIDTH-1:0] rdM_hazard_out,
    output reg_write_hazard,
    output reg reg_write_en,
    output reg [`WB_CNTRL-1:0] wb_control_out,
    output reg [`ADDRESS_WIDTH-1:0] rdW,
    output [`DATA_WIDTH-1:0] execute_result_out,
    output reg [`DATA_WIDTH-1:0] mem_result_out,
    output reg [`DATA_WIDTH-1:0] wb_result_out,
    output reg [`DATA_WIDTH-1:0] pc_4_out
);
wire [`DATA_WIDTH-1:0] mem_result_out_temp;

D_CACHE D_CACHE (
    .clk(clk),
    .reset(reset),
    .we(mem_write),
    .funct3(funct3_in),
    .data_in(mem_write_data),
    .w_addr(execute_result_in),
    .r_addr(execute_result_in),
    .data_out(mem_result_out_temp)
);

D_CACHE D_CACHE(
    .clk  (),
    .reset(),
    .mem_ack(),
    .mem_ready(),
    .mem_rdata(),
    .memory_addr(),
    .mem_wdata(),
    .mem_req(),
    .mem_we(),
    .data_in_cpu(),
    .cpu_addr(),
    .cpu_funct3(),
    .cpu_we(),
    .stall(),
    .data_out_cpu()
);

always @(posedge clk) begin
    if(reset) begin
        reg_write_en <= 0;
        wb_control_out <= 0;
        rdW <= 0;
        mem_result_out <= 0;
        wb_result_out <= 0;
        pc_4_out <= 0;
    end else begin
        reg_write_en <= reg_write;
        wb_control_out <= wb_controlM;
        rdW <= rdM;
        mem_result_out <= mem_result_out_temp;
        wb_result_out <= execute_result_in;
        pc_4_out <= pc_4;
    end
end

assign execute_result_out = execute_result_in;
assign rdM_hazard_out = rdM;
assign reg_write_hazard = reg_write;

endmodule