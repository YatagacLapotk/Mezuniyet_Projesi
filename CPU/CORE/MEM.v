`include "sabit_veriler.vh"

module MEM (
    input clk,
    input reset,
    input [`WB_CNTRL-1:0] wb_controlM,
    input reg_write,
    input req_xm,
    input [`DATA_WIDTH-1:0] pc_4,
    input [`ADDRESS_WIDTH-1:0] rdM,
    input [`DATA_WIDTH-1:0] mem_result_in,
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
        mem_result_out <= mem_result_in;
        wb_result_out <= execute_result_in;
        pc_4_out <= pc_4;
    end
end

assign execute_result_out = execute_result_in;
assign rdM_hazard_out = rdM;
assign reg_write_hazard = reg_write;

endmodule