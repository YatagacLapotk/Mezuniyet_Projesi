`include "/Users/yatagaclapotk/Desktop/Genel_Calismalar/Mezuniyet/Mezuniyet_Projesi/CPU/SABIT_VERILER/sabit_veriler.vh"
`timescale 1ps/1ps

// Read-only 2-way set associative instruction cache.
// Same CPU/memory handshake style as D_CACHE, without the write path
// (no stores, write-back state or byte masks).
module I_CACHE (
    input clk,
    input reset,

    //Memory interface
    input mem_ready,
    input  [`INSTRUCTION_WIDTH-1:0] mem_rdata,
    output reg [`CACHE_ADDRESS-1:0] memory_addr,
    output reg mem_req,

    //CPU - CACHE interface
    input [`CACHE_ADDRESS-1:0] cpu_addr,
    input cpu_req,
    output stall,
    output [`INSTRUCTION_WIDTH-1:0] inst_out
);

parameter IDLE = 0,
          START = 1,
          DONE = 2;
reg [1:0] state;

// way0: [56]=valid [55]=dirty(unused, always 0) [54:32]=tag [31:0]=data
// way1: [57]=valid [56]=lru   [55]=dirty(unused) [54:32]=tag [31:0]=data
reg  [`CACHE_WIDTH-1:0] way0_cache [0:`I_CACHE_SIZE-1]; // 0. Cache yolu
reg  [`CACHE_WIDTH  :0] way1_cache [0:`I_CACHE_SIZE-1]; // 1. cache yolu
wire [`INSTRUCTION_WIDTH-1:0] way0_data;
wire [`INSTRUCTION_WIDTH-1:0] way1_data;
wire [`TAG_WIDTH-1:0] tag;
wire [`SET_WIDTH-1:0] set;
wire [`TAG_WIDTH-1:0] way0_tag;
wire [`TAG_WIDTH-1:0] way1_tag;
wire lru;       //Hangi kısım daha önce değiştirildi.
wire way0_valid;
wire way1_valid;
wire hit0;
wire hit1;
wire hit;

// Miss sırasında adres sabit kalsın diye buffer'lanır.
reg  [`CACHE_ADDRESS-1:0] cpu_bff_addr;
wire [`CACHE_ADDRESS-1:0] cur_addr = (state == IDLE) ? cpu_addr : cpu_bff_addr;

assign set = cur_addr[8:2];
assign tag = cur_addr[31:9];

assign way0_data = way0_cache[set][`INSTRUCTION_WIDTH-1:0];
assign way1_data = way1_cache[set][`INSTRUCTION_WIDTH-1:0];

assign way0_tag = way0_cache[set][54:32];
assign way1_tag = way1_cache[set][54:32];

assign way0_valid = way0_cache[set][56];
assign way1_valid = way1_cache[set][57];

assign hit0 = way0_valid && (tag == way0_tag);
assign hit1 = way1_valid && (tag == way1_tag);
assign hit  = hit0 | hit1;

// 1: way0 en son kullanıldı -> way1 değiştirilir
assign lru = way1_cache[set][56];

// Önce boş yol, yoksa LRU yol değiştirilir. (1: way1, 0: way0)
wire victim = !way0_valid ? 1'b0 :
              !way1_valid ? 1'b1 :
              lru;

assign stall    = !reset && cpu_req && (!hit || (state != IDLE));
assign inst_out = hit1 ? way1_data :
                  hit0 ? way0_data : {`INSTRUCTION_WIDTH{1'b0}};

integer i;
always @(posedge clk) begin
    if(reset)begin
        mem_req      <= 1'b0;
        memory_addr  <= {`CACHE_ADDRESS{1'b0}};
        cpu_bff_addr <= {`CACHE_ADDRESS{1'b0}};
        state        <= IDLE;
    end
    else begin
        case (state)
            IDLE: begin
                if(cpu_req)begin
                    if(hit)begin
                        way1_cache[set][56] <= hit0; // LRU güncelle
                    end else begin
                        cpu_bff_addr <= cpu_addr;
                        memory_addr  <= {cpu_addr[31:2], 2'b00};
                        mem_req      <= 1'b1;
                        state        <= START;
                    end
                end
            end
            START: begin
                if (mem_ready)begin
                    state   <= DONE;
                    mem_req <= 1'b0;
                    if(victim)begin
                        way1_cache[set] <= {1'b1,1'b0,1'b0,tag,mem_rdata};
                    end
                    else begin
                        way0_cache[set] <= {1'b1,1'b0,tag,mem_rdata};
                        way1_cache[set][56] <= 1'b1;
                    end
                end
            end
            DONE: begin
                state <= IDLE;
            end
            default: state <= IDLE;
        endcase
    end
end

endmodule