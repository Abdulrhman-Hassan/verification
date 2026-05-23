`ifndef TEST_UTILS_SV
`define TEST_UTILS_SV
`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
class test_utils;
    localparam bit [7:0] APB_CTRL     = 8'h00;
    localparam bit [7:0] APB_STATUS   = 8'h04;
    localparam bit [7:0] APB_TX_DATA  = 8'h08;
    localparam bit [7:0] APB_RX_DATA  = 8'h0C;
    localparam bit [7:0] APB_CLK_DIV  = 8'h10;
    localparam bit [7:0] APB_SS_CTRL  = 8'h14;
    localparam bit [7:0] APB_INT_EN   = 8'h18;
    localparam bit [7:0] APB_INT_STAT = 8'h1C;
    localparam bit [7:0] APB_DELAY    = 8'h20;

    static function automatic bit [31:0] build_ctrl(
        input bit [1:0] mode,
        input bit [1:0] width,
        input bit       lsb_first,
        input bit       loopback,
        input bit       en = 1'b1,
        input bit       mstr = 1'b1
    );
        begin
            build_ctrl       = 32'h0;
            build_ctrl[0]    = en;
            build_ctrl[1]    = mstr;
            build_ctrl[3:2]  = mode;
            build_ctrl[4]    = lsb_first;
            build_ctrl[5]    = loopback;
            build_ctrl[7:6]  = width;
        end
    endfunction

    static function automatic int width_bits(input bit [1:0] width);
        begin
            case (width)
                2'b00: width_bits = 8;
                2'b01: width_bits = 16;
                2'b10: width_bits = 32;
                default: width_bits = 8;
            endcase
        end
    endfunction

    static function automatic bit [31:0] mask_width(input bit [31:0] data,
                                                    input bit [1:0] width);
        begin
            case (width)
                2'b00: mask_width = {24'h0, data[7:0]};
                2'b01: mask_width = {16'h0, data[15:0]};
                2'b10: mask_width = data;
                default: mask_width = {24'h0, data[7:0]};
            endcase
        end
    endfunction

    static task automatic reset_dut(ref spi_ref_model ref_model);
        begin
            tb_top.PRESETn = 1'b0;
            repeat (5) @(posedge tb_top.PCLK);
            tb_top.PRESETn = 1'b1;
            repeat (3) @(posedge tb_top.PCLK);
            ref_model.reset();
            tb_top.bfm_mode      = 2'b00;
            tb_top.bfm_width     = 2'b00;
            tb_top.bfm_lsb_first = 1'b0;
            tb_top.bfm_miso_word = 32'h0000_00A5;
        end
    endtask

    static task automatic write_reg(ref spi_ref_model ref_model,
                                    input bit [7:0] addr,
                                    input bit [31:0] data);
        begin
            tb_top.u_apb_bfm.apb_write(addr, data);
            ref_model.apb_write(addr, data);
        end
    endtask

    static task automatic read_reg(input bit [7:0] addr,
                                   output bit [31:0] data);
        begin
            tb_top.u_apb_bfm.apb_read(addr, data);
        end
    endtask

    static task automatic read_check(ref spi_ref_model ref_model,
                                     input bit [7:0] addr,
                                     input string name = "APB_READ");
        bit [31:0] rd;
        begin
            tb_top.u_apb_bfm.apb_read(addr, rd);
            ref_model.check_apb_read(addr, rd, name);
        end
    endtask

    static task automatic wait_transfer_done(input int max_polls,
                                             output bit [31:0] final_status,
                                             output bit timed_out);
        bit seen_busy;
        int i;
        begin
            final_status = 32'h0;
            timed_out    = 1'b0;
            seen_busy    = 1'b0;
            for (i = 0; i < max_polls; i++) begin
                tb_top.u_apb_bfm.apb_read(APB_STATUS, final_status);
                if (final_status[0]) seen_busy = 1'b1;
                if (seen_busy && !final_status[0]) return;
            end
            timed_out = 1'b1;
        end
    endtask

    static task automatic wait_idle_tx_empty(input int max_polls,
                                             output bit [31:0] final_status,
                                             output bit timed_out);
        bit seen_busy;
        int i;
        begin
            final_status = 32'h0;
            timed_out    = 1'b0;
            seen_busy    = 1'b0;
            for (i = 0; i < max_polls; i++) begin
                tb_top.u_apb_bfm.apb_read(APB_STATUS, final_status);
                if (final_status[0]) seen_busy = 1'b1;
                if (seen_busy && !final_status[0] && final_status[2]) return;
            end
            timed_out = 1'b1;
        end
    endtask

    static task automatic configure_slave(input bit [1:0] mode,
                                          input bit [1:0] width,
                                          input bit       lsb_first,
                                          input bit [31:0] miso_word);
        begin
            tb_top.bfm_mode      = mode;
            tb_top.bfm_width     = width;
            tb_top.bfm_lsb_first = lsb_first;
            tb_top.bfm_miso_word = miso_word;
        end
    endtask

    static task automatic do_single_transfer(
    ref spi_ref_model ref_model,
    ref spi_coverage_col coverage,
    input bit [1:0] mode,
    input bit [1:0] width,
    input bit       lsb_first,
    input bit       loopback,
    input bit [31:0] tx_word,
    input bit [31:0] miso_word,
    input bit [15:0] clk_div = 16'h0,
    input bit [7:0]  delay_cfg = 8'h0,
    input bit        check_int_stat = 1'b0
);
    bit [31:0] ctrl_word;
    bit [31:0] rd;
    bit [31:0] status;
    bit timed_out;
    int polls;

    begin
        configure_slave(mode, width, lsb_first, miso_word);

        ctrl_word = build_ctrl(mode, width, lsb_first, loopback);

        // ------------------------------------------------------------
        // Generic config coverage
        // ------------------------------------------------------------
        coverage.sample_config_full(mode, lsb_first, width, loopback);
        coverage.sample_clk_div(clk_div);
        coverage.sample_delay(delay_cfg);

        // ------------------------------------------------------------
        // Program DUT + reference model
        // ------------------------------------------------------------
        write_reg(ref_model, APB_CLK_DIV, {16'h0, clk_div});
        coverage.sample_register_access(APB_CLK_DIV, 1'b1, 1'b0);

        write_reg(ref_model, APB_DELAY, {24'h0, delay_cfg});
        coverage.sample_register_access(APB_DELAY, 1'b1, 1'b0);

        write_reg(ref_model, APB_CTRL, ctrl_word);
        coverage.sample_register_access(APB_CTRL, 1'b1, 1'b0);

        write_reg(ref_model, APB_INT_EN, 32'h0000_001F);
        coverage.sample_register_access(APB_INT_EN, 1'b1, 1'b0);

        write_reg(ref_model, APB_SS_CTRL, 32'h0000_0001);
        coverage.sample_register_access(APB_SS_CTRL, 1'b1, 1'b0);

        coverage.sample_sanity_ss(1);
        coverage.sample_sanity_phase(`COV_SAN_SS_ASSERT);

        write_reg(ref_model, APB_TX_DATA, tx_word);
        coverage.sample_register_access(APB_TX_DATA, 1'b1, 1'b0);
        coverage.sample_fifo(1, 0);
        coverage.sample_sanity_phase(`COV_SAN_TX_WRITE);

        coverage.sample_transfer_scenario(
            mode,
            lsb_first,
            width,
            loopback,
            clk_div,
            delay_cfg,
            4'h1,
            4'h0,
            tb_top.spi.ss_n,
            1,
            0,
            1
        );

        // ------------------------------------------------------------
        // Wait for transfer completion
        // ------------------------------------------------------------
        polls = 200 + ((width_bits(width) * 2 * (clk_div + 1)) / 2);
        if (polls < 2000)
            polls = 2000;

        wait_transfer_done(polls, status, timed_out);
        coverage.sample_register_access(APB_STATUS, 1'b0, 1'b1);
        coverage.sample_sanity_phase(`COV_SAN_WAIT_BUSY);

        if (timed_out) begin
            $display("[SCOREBOARD_ERROR] do_single_transfer timeout mode=%0d width=%0d lsb=%0b div=%0d",
                     mode, width, lsb_first, clk_div);
            ref_model.error_count++;
            return;
        end

        // ------------------------------------------------------------
        // Predict transfer
        // ------------------------------------------------------------
        ref_model.predict_transfer(miso_word);
        coverage.sample_sanity_phase(`COV_SAN_PREDICT);

        // Before reading RX_DATA, RX FIFO should contain one item.
        coverage.sample_fifo(0, 1);

        // ------------------------------------------------------------
        // Read RX_DATA and check
        // ------------------------------------------------------------
        tb_top.u_apb_bfm.apb_read(APB_RX_DATA, rd);
        coverage.sample_register_access(APB_RX_DATA, 1'b0, 1'b1);

        ref_model.check_rx(rd);
        coverage.sample_sanity_phase(`COV_SAN_RX_READ);

        // After reading RX_DATA, RX FIFO should be empty.
        coverage.sample_fifo(0, 0);

        coverage.sample_transfer(mode, lsb_first, width, 1);

        // ------------------------------------------------------------
        // INT_STAT check
        // ------------------------------------------------------------
        if (check_int_stat) begin
            tb_top.u_apb_bfm.apb_read(APB_INT_STAT, rd);
            coverage.sample_register_access(APB_INT_STAT, 1'b0, 1'b1);

            ref_model.check_int_stat(rd);

            coverage.sample_interrupt(
                4,          // TRANSFER_DONE
                rd[4],      // asserted
                1'b0,       // cleared
                1'b0,       // masked
                tb_top.spi.irq
            );

            coverage.sample_sanity_phase(`COV_SAN_INT_CHECK);
        end

        // ------------------------------------------------------------
        // IRQ / SS checks
        // ------------------------------------------------------------
        ref_model.check_irq(tb_top.spi.irq);

        coverage.sample_interrupt(
            4,
            1'b0,
            1'b0,
            1'b0,
            tb_top.spi.irq
        );

        coverage.sample_sanity_phase(`COV_SAN_IRQ_CHECK);

        ref_model.check_ss_n(tb_top.spi.ss_n);

        // ------------------------------------------------------------
        // Cleanup
        // ------------------------------------------------------------
        write_reg(ref_model, APB_SS_CTRL, 32'h0000_0000);
        coverage.sample_register_access(APB_SS_CTRL, 1'b1, 1'b0);

        coverage.sample_sanity_ss(0);
        coverage.sample_sanity_phase(`COV_SAN_SS_CLEANUP);
    end
    endtask
endclass

`endif