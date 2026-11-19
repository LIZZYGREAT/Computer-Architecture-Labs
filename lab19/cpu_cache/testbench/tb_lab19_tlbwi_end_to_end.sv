`timescale 1ns/1ps

module tb_lab19_tlbwi_end_to_end;
    localparam [31:0] TARGET_VA = 32'h0040_0100;
    localparam [31:0] TARGET_PA = 32'h0000_0100;

    reg resetn = 1'b0;
    reg clk = 1'b0;
    wire [15:0] led;
    wire [1:0] led_rg0;
    wire [1:0] led_rg1;
    wire [7:0] num_csn;
    wire [6:0] num_a_g;
    wire [3:0] btn_key_col;
    reg [7:0] switch = 8'hff;
    reg [3:0] btn_key_row = 4'd0;
    reg [1:0] btn_step = 2'd3;

    integer cycles = 0;
    integer tlbwi_commits = 0;
    integer mapped_fetch_accepts = 0;
    integer target_wb_count = 0;
    integer replay_fetch_accepts = 0;
    reg read_stall_armed = 1'b0;
    reg read_stall_active = 1'b0;
    reg stale_if_seen = 1'b0;
    reg stale_if_drained = 1'b0;
    reg [31:0] held_fetch_pc = 32'b0;
    reg [31:0] replay_pc = 32'b0;
    reg [2:0] held_axi_owner = 3'b0;

    always #5 clk = ~clk;

    initial begin
        #2000 resetn = 1'b1;
    end

    // Stall the AXI read response for a fetch accepted while the software
    // TLBWI is committing, then verify the real stale-response drain/replay.
    always @(negedge clk) begin
        if (resetn && !read_stall_armed &&
            soc_lite.u_cpu.tlb_commit &&
            soc_lite.u_cpu.tlb_op_commit == 3'b010 &&
            soc_lite.u_cpu.if_stage.state == 2'd1 &&
            soc_lite.u_cpu.u_cache_axi3_bridge.rd_state == 2'd1 &&
            (soc_lite.u_cpu.u_cache_axi3_bridge.rd_owner == 3'd1 ||
             soc_lite.u_cpu.u_cache_axi3_bridge.rd_owner == 3'd3) &&
            !soc_lite.u_cpu.inst_sram_data_ok) begin
            force soc_lite.u_axi_ram.ar_and = 1'b1;
            force soc_lite.u_axi_ram.ram_arready = 1'b1;
            force soc_lite.u_axi_ram.r_and = 1'b0;
            read_stall_armed = 1'b1;
            read_stall_active = 1'b1;
            held_fetch_pc = soc_lite.u_cpu.if_stage.request_pc;
            held_axi_owner = soc_lite.u_cpu.u_cache_axi3_bridge.rd_owner;
        end
    end

    soc_axi_lite_top #(
        .SIMULATION(1'b1),
        .ICACHE_ENABLE(1'b1),
        .DCACHE_ENABLE(1'b1)
    ) soc_lite (
        .resetn(resetn),
        .clk(clk),
        .led(led),
        .led_rg0(led_rg0),
        .led_rg1(led_rg1),
        .num_csn(num_csn),
        .num_a_g(num_a_g),
        .switch(switch),
        .btn_key_col(btn_key_col),
        .btn_key_row(btn_key_row),
        .btn_step(btn_step)
    );

    always @(posedge clk) begin
        if (!resetn) begin
            cycles = 0;
            tlbwi_commits = 0;
            mapped_fetch_accepts = 0;
            target_wb_count = 0;
            replay_fetch_accepts = 0;
            read_stall_armed = 1'b0;
            read_stall_active = 1'b0;
            stale_if_seen = 1'b0;
            stale_if_drained = 1'b0;
            held_fetch_pc = 32'b0;
            replay_pc = 32'b0;
            held_axi_owner = 3'b0;
        end else begin
            cycles = cycles + 1;

            if (soc_lite.u_cpu.tlb_commit &&
                soc_lite.u_cpu.tlb_op_commit == 3'b010) begin
                tlbwi_commits = tlbwi_commits + 1;
                if (tlbwi_commits != 1)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=duplicate_tlbwi_commit count=%0d",
                           tlbwi_commits);
                if (!soc_lite.u_cpu.tlb_write_enable ||
                    !soc_lite.u_cpu.pipeline_flush ||
                    soc_lite.u_cpu.tlb_w_index !== 4'd0 ||
                    soc_lite.u_cpu.cp0_index[3:0] !== 4'd0 ||
                    soc_lite.u_cpu.cp0_entryhi !== 32'h0040_0000 ||
                    soc_lite.u_cpu.cp0_entrylo0 !== 32'h0000_001e ||
                    soc_lite.u_cpu.cp0_entrylo1 !== 32'h0000_001e)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=commit_payload index=%x entryhi=%08x lo0=%08x lo1=%08x flush=%b",
                           soc_lite.u_cpu.cp0_index[3:0],
                           soc_lite.u_cpu.cp0_entryhi,
                           soc_lite.u_cpu.cp0_entrylo0,
                           soc_lite.u_cpu.cp0_entrylo1,
                           soc_lite.u_cpu.pipeline_flush);
                if (!read_stall_active ||
                    soc_lite.u_cpu.if_stage.state !== 2'd1 ||
                    soc_lite.u_cpu.u_cache_axi3_bridge.rd_state !== 2'd1 ||
                    !soc_lite.u_cpu.arvalid || !soc_lite.u_cpu.arready ||
                    soc_lite.u_cpu.inst_sram_data_ok)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=tlbwi_without_outstanding_if_fetch state=%0d rd_state=%0d arvalid=%b arready=%b data_ok=%b",
                           soc_lite.u_cpu.if_stage.state,
                           soc_lite.u_cpu.u_cache_axi3_bridge.rd_state,
                           soc_lite.u_cpu.arvalid, soc_lite.u_cpu.arready,
                           soc_lite.u_cpu.inst_sram_data_ok);
                $display("LAB19_TLBWI_COMMIT_OBSERVED pc=%08x index=%x vpn2=%05x lo0=%08x lo1=%08x",
                         soc_lite.u_cpu.mem_stage.ms_pc,
                         soc_lite.u_cpu.tlb_w_index,
                         soc_lite.u_cpu.cp0_entryhi[31:13],
                         soc_lite.u_cpu.cp0_entrylo0,
                         soc_lite.u_cpu.cp0_entrylo1);
                #1;
                if (soc_lite.u_cpu.u_cache_axi3_bridge.rd_state !== 2'd2)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=accepted_if_read_not_outstanding rd_state=%0d",
                           soc_lite.u_cpu.u_cache_axi3_bridge.rd_state);
                if (!soc_lite.u_cpu.u_tlb.entry_valid[0] ||
                    soc_lite.u_cpu.u_tlb.entry_vpn2[0] !== 19'h00200 ||
                    soc_lite.u_cpu.u_tlb.entry_pfn0[0] !== 20'h00000 ||
                    soc_lite.u_cpu.u_tlb.entry_c0[0] !== 3'b011 ||
                    soc_lite.u_cpu.u_tlb.entry_d0[0] !== 1'b1 ||
                    soc_lite.u_cpu.u_tlb.entry_v0[0] !== 1'b1)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=tlb_entry_not_installed");
                if (!soc_lite.u_cpu.if_stage.stale_response)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=outstanding_if_response_not_marked_stale");
                replay_pc = soc_lite.u_cpu.if_stage.restart_pc;
                stale_if_seen = 1'b1;
                $display("LAB19_TLBWI_INFLIGHT_COMMIT_PASS commits=1 old_fetch_va=%08x axi_owner=%0d axi_ar_handshake=1 rd_state=%0d restart_pc=%08x stale_response=1",
                         held_fetch_pc, held_axi_owner,
                         soc_lite.u_cpu.u_cache_axi3_bridge.rd_state, replay_pc);
                release soc_lite.u_axi_ram.ar_and;
                release soc_lite.u_axi_ram.ram_arready;
                release soc_lite.u_axi_ram.r_and;
                read_stall_active = 1'b0;
            end

            if (stale_if_seen && !read_stall_active &&
                !soc_lite.u_cpu.if_stage.stale_response)
                stale_if_drained = 1'b1;

            if (stale_if_drained && soc_lite.u_cpu.inst_sram_req &&
                soc_lite.u_cpu.inst_sram_addr_ok &&
                soc_lite.u_cpu.inst_sram_addr === replay_pc)
                replay_fetch_accepts = replay_fetch_accepts + 1;

            if (soc_lite.u_cpu.inst_sram_req &&
                soc_lite.u_cpu.inst_sram_addr_ok &&
                soc_lite.u_cpu.inst_sram_addr === TARGET_VA) begin
                mapped_fetch_accepts = mapped_fetch_accepts + 1;
                if (!soc_lite.u_cpu.inst_translation_valid ||
                    !soc_lite.u_cpu.tlb_s0_found ||
                    soc_lite.u_cpu.inst_sram_pa !== TARGET_PA ||
                    !soc_lite.u_cpu.inst_cacheable)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=translated_fetch va=%08x pa=%08x valid=%b tlb_found=%b cacheable=%b",
                           soc_lite.u_cpu.inst_sram_addr,
                           soc_lite.u_cpu.inst_sram_pa,
                           soc_lite.u_cpu.inst_translation_valid,
                           soc_lite.u_cpu.tlb_s0_found,
                           soc_lite.u_cpu.inst_cacheable);
                $display("LAB19_TLBWI_MAPPED_FETCH va=%08x pa=%08x tlb_index=%x",
                         soc_lite.u_cpu.inst_sram_addr,
                         soc_lite.u_cpu.inst_sram_pa,
                         soc_lite.u_cpu.tlb_s0_index);
            end

            if (soc_lite.debug_wb_rf_wen != 4'b0 &&
                soc_lite.debug_wb_rf_wnum == 5'd23 &&
                soc_lite.debug_wb_rf_wdata == 32'h0000_0019) begin
                target_wb_count = target_wb_count + 1;
                if (soc_lite.debug_wb_pc !== TARGET_VA)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=unexpected_target_value pc=%08x value=%08x",
                           soc_lite.debug_wb_pc, soc_lite.debug_wb_rf_wdata);
            end

            if (soc_lite.u_cpu.axi_fault || soc_lite.u_cpu.icache_fault ||
                soc_lite.u_cpu.dcache_fault)
                $fatal(1, "LAB19_TLBWI_E2E_FAIL=cache_or_axi_fault");

            if (target_wb_count != 0) begin
                if (tlbwi_commits != 1 || mapped_fetch_accepts == 0 ||
                    target_wb_count != 1 || !stale_if_seen ||
                    !stale_if_drained || replay_fetch_accepts == 0)
                    $fatal(1, "LAB19_TLBWI_E2E_FAIL=coverage commits=%0d mapped_fetches=%0d target_wb=%0d stale_seen=%b stale_drained=%b replay_fetches=%0d",
                           tlbwi_commits, mapped_fetch_accepts, target_wb_count,
                           stale_if_seen, stale_if_drained, replay_fetch_accepts);
                $display("LAB19_TLBWI_ARCH_COMMIT_PASS commits=1 index=0 va=00400000 pfn=00000");
                $display("LAB19_TLBWI_MAPPED_FETCH_PASS va=00400100 pa=00000100 target_wb=00400100");
                $display("LAB19_TLBWI_REPLAY_PASS stale_if_response=1 stale_drained=1 replay_fetches=%0d restart_pc=%08x",
                         replay_fetch_accepts, replay_pc);
                $display("TLBWI_ARCH_SCOPE=software_mtc0_entryhi_entrylo_index_then_tlbwi_commit_then_translated_if_fetch");
                $display("TLB_REPLAY_SCOPE=software_tlbwi_commit_overlapped_with_stalled_accepted_if_response");
                $display("LAB19_TLBWI_E2E_PASS cycles=%0d", cycles);
                $finish;
            end
        end
    end

    initial begin
        repeat (200_000) begin
            @(posedge clk);
            #2;
        end
        $fatal(1, "LAB19_TLBWI_E2E_FAIL=watchdog_timeout commits=%0d mapped_fetches=%0d target_wb=%0d pc=%08x",
               tlbwi_commits, mapped_fetch_accepts, target_wb_count,
               soc_lite.debug_wb_pc);
    end
endmodule
