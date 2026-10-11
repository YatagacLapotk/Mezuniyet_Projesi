`include "/Users/yatagaclapotk/Desktop/Genel_Calismalar/Mezuniyet/Mezuniyet_Projesi/CPU/SABIT_VERILER/sabit_veriler.vh"
`timescale 1ns / 1ps

module I_CACHE_tb;

    // ------------------------------------------------------------------
    // DUT interface (current I_CACHE.v: read-only, 2-way, mem handshake)
    // ------------------------------------------------------------------
    reg  clk;
    reg  reset;

    // Memory side
    reg                          mem_ready;     // read data valid on mem_rdata
    reg  [`INSTRUCTION_WIDTH-1:0] mem_rdata;
    wire [`CACHE_ADDRESS-1:0]    memory_addr;
    wire                         mem_req;

    // CPU side
    reg  [`CACHE_ADDRESS-1:0]    cpu_addr;
    reg                          cpu_req;
    wire                         stall;
    wire [`INSTRUCTION_WIDTH-1:0] inst_out;

    I_CACHE uut (
        .clk         (clk),
        .reset       (reset),
        .mem_ready   (mem_ready),
        .mem_rdata   (mem_rdata),
        .memory_addr (memory_addr),
        .mem_req     (mem_req),
        .cpu_addr    (cpu_addr),
        .cpu_req     (cpu_req),
        .stall       (stall),
        .inst_out    (inst_out)
    );

    // ------------------------------------------------------------------
    // Backdoor main memory model (word-addressable).
    // While mem_req is high, a 1-cycle mem_ready pulse is produced every
    // MEM_LAT cycles, returning mem[memory_addr] on mem_rdata.
    // ------------------------------------------------------------------
    localparam MEM_LAT = 2;
    reg [`INSTRUCTION_WIDTH-1:0] mem [0:16383];  // 64 KB
    integer mem_cnt;
    integer mem_rd_count;
    reg [`CACHE_ADDRESS-1:0] last_mem_addr;

    initial begin
        mem_ready     = 0;
        mem_rdata     = 0;
        mem_cnt       = 0;
        mem_rd_count  = 0;
        last_mem_addr = 0;
    end

    always @(posedge clk) begin
        mem_ready <= 1'b0;
        if (mem_req) last_mem_addr <= memory_addr;
        if (reset || !mem_req) begin
            mem_cnt <= 0;
        end else begin
            mem_cnt <= mem_cnt + 1;
            if (mem_cnt == MEM_LAT-1) begin
                mem_cnt   <= 0;
                mem_rdata <= mem[memory_addr[31:2]];
                mem_ready <= 1'b1;
                mem_rd_count = mem_rd_count + 1;
            end
        end
    end

    // ------------------------------------------------------------------
    // Test infrastructure
    // ------------------------------------------------------------------
    integer pass_count = 0;
    integer fail_count = 0;
    integer test_count = 0;
    reg     verbose = 1;
    reg     saw_miss;
    reg [`INSTRUCTION_WIDTH-1:0] rdata;

    localparam CLK_PERIOD = 10;

    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // Watchdog
    initial begin
        #2000000;
        $display("[FAIL] watchdog timeout (DUT stuck, stall never released?)");
        $finish;
    end

    // Unique, address-derived instruction word
    function [`INSTRUCTION_WIDTH-1:0] pat;
        input [`CACHE_ADDRESS-1:0] a;
        begin
            pat = {16'hC0DE, 2'b00, a[15:2]};
        end
    endfunction

    integer k;
    initial begin
        for (k = 0; k < 16384; k = k + 1)
            mem[k] = pat(k << 2);
    end

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------
    task check_data;
        input [`INSTRUCTION_WIDTH-1:0] expected;
        input [`INSTRUCTION_WIDTH-1:0] actual;
        input [200*8:0]                name;
        begin
            test_count = test_count + 1;
            if (expected === actual) begin
                if (verbose)
                    $display("[PASS] %0d: %s | Expected: 0x%08h Got: 0x%08h",
                             test_count, name, expected, actual);
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] %0d: %s | Expected: 0x%08h Got: 0x%08h",
                         test_count, name, expected, actual);
                fail_count = fail_count + 1;
            end
        end
    endtask

    task check_hit_miss;
        input            expect_miss;
        input            got_miss;
        input [200*8:0]  name;
        begin
            test_count = test_count + 1;
            if (expect_miss === got_miss) begin
                if (verbose)
                    $display("[PASS] %0d: %s | hit/miss OK (%s)",
                             test_count, name, (expect_miss ? "MISS expected and got" : "HIT expected and got"));
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] %0d: %s | hit/miss WRONG (expected %s, got %s)",
                         test_count, name, (expect_miss ? "MISS" : "HIT"), (got_miss ? "MISS" : "HIT"));
                fail_count = fail_count + 1;
            end
        end
    endtask

    // One CPU fetch. Holds cpu_req until stall releases; inst_out is
    // sampled in the very first non-stalled cycle (catches stale data),
    // then one more edge lets the LRU update on the hit.
    task access;
        input [`CACHE_ADDRESS-1:0] addr;
        begin
            cpu_addr = addr;
            cpu_req  = 1;
            saw_miss = 0;
            #1;
            if (stall) saw_miss = 1;
            while (stall) begin
                @(posedge clk); #1;
            end
            rdata = inst_out;
            @(posedge clk); #1;
            cpu_req = 0;
            @(posedge clk); #1;
        end
    endtask

    // Fetch + check data, hit/miss and the number of memory reads.
    task fetch;
        input [`CACHE_ADDRESS-1:0]     addr;
        input [`INSTRUCTION_WIDTH-1:0] expected;
        input                          expect_miss;
        input [200*8:0]                name;
        integer rd_before;
        begin
            rd_before = mem_rd_count;
            access(addr);
            check_data(expected, rdata, name);
            check_hit_miss(expect_miss, saw_miss, name);
            check_data(expect_miss ? 1 : 0, mem_rd_count - rd_before, "memory reads for this fetch");
        end
    endtask

    task do_reset;
        begin
            reset   = 1;
            cpu_req = 0;
            @(posedge clk); #1;
            @(posedge clk); #1;
            reset   = 0;
            @(posedge clk); #1;
        end
    endtask

    // ------------------------------------------------------------------
    // Main test sequence
    // ------------------------------------------------------------------
    integer s;
    initial begin
        $dumpfile("I_CACHE_tb.vcd");
        $dumpvars(0, I_CACHE_tb);
        $display("==============================================");
        $display("  I_CACHE read-only testbench");
        $display("==============================================");

        cpu_req  = 0;
        cpu_addr = 0;

        // ---------------------------------------------------------------
        // T1: Reset
        // ---------------------------------------------------------------
        $display("\n--- Test 1: Reset ---");
        reset = 1;
        cpu_req = 1;                 // request during reset must not stall
        @(posedge clk); #1;
        @(posedge clk); #1;
        check_data(1'b0, stall,   "stall==0 during reset");
        check_data(1'b0, mem_req, "mem_req==0 during reset");
        cpu_req = 0;
        reset = 0;
        @(posedge clk); #1;

        // ---------------------------------------------------------------
        // T2: Cold miss, then hit
        // ---------------------------------------------------------------
        $display("\n--- Test 2: Cold miss then hit ---");
        fetch(32'h0000_0000, pat(32'h0000_0000), 1, "addr 0x0 cold miss");
        fetch(32'h0000_0000, pat(32'h0000_0000), 0, "addr 0x0 hit");

        // ---------------------------------------------------------------
        // T3: Resident line is served from cache, not memory
        // ---------------------------------------------------------------
        $display("\n--- Test 3: Hit does not re-read memory ---");
        mem[0] = 32'h1111_1111;
        fetch(32'h0000_0000, pat(32'h0000_0000), 0, "addr 0x0 stale value kept (hit)");
        mem[0] = pat(32'h0);

        // ---------------------------------------------------------------
        // T4: Different sets
        // ---------------------------------------------------------------
        $display("\n--- Test 4: Different sets ---");
        fetch(32'h0000_0004, pat(32'h0000_0004), 1, "addr 0x4 set 1 miss");
        fetch(32'h0000_0004, pat(32'h0000_0004), 0, "addr 0x4 set 1 hit");
        fetch(32'h0000_0008, pat(32'h0000_0008), 1, "addr 0x8 set 2 miss");
        fetch(32'h0000_0000, pat(32'h0000_0000), 0, "addr 0x0 still resident");

        // ---------------------------------------------------------------
        // T5: Both ways of a set hold different tags
        // ---------------------------------------------------------------
        $display("\n--- Test 5: Two tags in one set (both ways) ---");
        fetch(32'h0000_0200, pat(32'h0000_0200), 1, "addr 0x200 set 0 tag 1 miss (way1)");
        fetch(32'h0000_0000, pat(32'h0000_0000), 0, "addr 0x0 hit (way0)");
        fetch(32'h0000_0200, pat(32'h0000_0200), 0, "addr 0x200 hit (way1)");

        // ---------------------------------------------------------------
        // T6: LRU replacement in set 1 (A=0x4 resident in way0)
        // ---------------------------------------------------------------
        $display("\n--- Test 6: LRU replacement ---");
        fetch(32'h0000_0204, pat(32'h0000_0204), 1, "B=0x204 miss (fills way1)");
        fetch(32'h0000_0004, pat(32'h0000_0004), 0, "A=0x4 hit (B becomes LRU)");
        fetch(32'h0000_0404, pat(32'h0000_0404), 1, "C=0x404 miss (evicts B)");
        fetch(32'h0000_0004, pat(32'h0000_0004), 0, "A=0x4 still resident");
        fetch(32'h0000_0404, pat(32'h0000_0404), 0, "C=0x404 resident");
        mem[32'h0000_0204 >> 2] = 32'hFEED_FACE;
        fetch(32'h0000_0204, 32'hFEED_FACE,       1, "B=0x204 evicted -> miss, new value");

        // ---------------------------------------------------------------
        // T7: Full sweep of every set (two tags), then re-read all hits
        // ---------------------------------------------------------------
        $display("\n--- Test 7: Sweep all %0d sets ---", `I_CACHE_SIZE);
        do_reset;
        verbose = 0;
        for (s = 0; s < `I_CACHE_SIZE; s = s + 1)
            fetch(32'h0000_1000 + (s << 2), pat(32'h0000_1000 + (s << 2)), 1, "sweep way fill (tag 8)");
        for (s = 0; s < `I_CACHE_SIZE; s = s + 1)
            fetch(32'h0000_1200 + (s << 2), pat(32'h0000_1200 + (s << 2)), 1, "sweep way fill (tag 9)");
        for (s = 0; s < `I_CACHE_SIZE; s = s + 1)
            fetch(32'h0000_1000 + (s << 2), pat(32'h0000_1000 + (s << 2)), 0, "sweep re-read (tag 8)");
        for (s = 0; s < `I_CACHE_SIZE; s = s + 1)
            fetch(32'h0000_1200 + (s << 2), pat(32'h0000_1200 + (s << 2)), 0, "sweep re-read (tag 9)");
        verbose = 1;
        $display("sweep done");

        // ---------------------------------------------------------------
        // T8: Idle bus when cpu_req is low
        // ---------------------------------------------------------------
        $display("\n--- Test 8: No request, no activity ---");
        cpu_addr = 32'h0000_2000;    // uncached address, but cpu_req=0
        repeat (4) begin @(posedge clk); #1; end
        check_data(1'b0, stall,   "stall==0 without cpu_req");
        check_data(1'b0, mem_req, "mem_req==0 without cpu_req");

        // ---------------------------------------------------------------
        // T9: Memory request address is word aligned
        // ---------------------------------------------------------------
        $display("\n--- Test 9: Memory address alignment ---");
        fetch(32'h0000_3002, pat(32'h0000_3002), 1, "addr 0x3002 (unaligned) miss");
        check_data(32'h0000_3000, last_mem_addr, "memory_addr word aligned");

        // ---------------------------------------------------------------
        // T10: Reset invalidates the cache
        // ---------------------------------------------------------------
        $display("\n--- Test 10: Reset invalidates ---");
        fetch(32'h0000_0000, pat(32'h0000_0000), 1, "addr 0x0 fill before reset");
        fetch(32'h0000_0000, pat(32'h0000_0000), 0, "addr 0x0 hit before reset");
        do_reset;
        fetch(32'h0000_0000, pat(32'h0000_0000), 1, "addr 0x0 miss after reset");

        // ---------------------------------------------------------------
        // Summary
        // ---------------------------------------------------------------
        $display("\n==============================================");
        $display("  Total: %0d  Passed: %0d  Failed: %0d", test_count, pass_count, fail_count);
        $display("  Memory reads: %0d", mem_rd_count);
        $display("==============================================");
        if (fail_count == 0) $display("*** ALL TESTS PASSED ***");
        else                 $display("*** SOME TESTS FAILED ***");
        $finish;
    end

endmodule