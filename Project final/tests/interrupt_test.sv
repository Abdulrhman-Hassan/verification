// interrupt_test.sv — DIRECTED, R16, R17, R18, R19, R24
`ifndef INTERRUPT_TEST_SV
`define INTERRUPT_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class interrupt_test;

    static task automatic drain_one_rx(ref spi_ref_model ref_model,
                                       ref spi_coverage_col coverage);
        bit [31:0] rd;
        begin
            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
            ref_model.check_rx(rd);
        end
    endtask


    static task run(ref spi_ref_model     ref_model,
                    ref spi_coverage_col  coverage);

        bit [31:0] rd;
        bit [31:0] status;
        bit        timed_out;
        bit [31:0] ctrl;

        begin
            $display("[INFO] interrupt_test: starting");

            coverage.sample_interrupt_phase(`COV_INT_RESET);

            test_utils::reset_dut(ref_model);

            coverage.sample_config_full(2'b00, 1'b0, 2'b00, 1'b1);
            coverage.sample_clk_div(16'd1);
            coverage.sample_delay(8'd0);
            coverage.sample_fifo(0, 0);

            // ================================================================
            // Setup: mode 0, 8-bit, loopback, fast.
            // ================================================================
            coverage.sample_interrupt_phase(`COV_INT_CONFIG);

            test_utils::configure_slave(2'b00, 2'b00, 1'b0, 32'h0000_0000);

            ctrl = test_utils::build_ctrl(
                2'b00,
                2'b00,
                1'b0,
                1'b1
            );

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, ctrl);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_CLK_DIV, 32'h0000_0001);
            coverage.sample_register_access(test_utils::APB_CLK_DIV, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0001);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
            coverage.sample_ss(4'h1, 4'h0, tb_top.spi.ss_n);

            // ================================================================
            // TRANSFER_DONE interrupt
            // ================================================================
            coverage.sample_interrupt_phase(`COV_INT_DONE);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_0010);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00AA);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_fifo(1, 0);

            test_utils::wait_transfer_done(5000, status, timed_out);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (timed_out) begin
                $display("[SCOREBOARD_ERROR] interrupt_test timeout waiting for TRANSFER_DONE transfer");
                ref_model.error_count++;
                return;
            end

            ref_model.predict_transfer(32'h0000_0000);
            coverage.sample_fifo(0, 1);
            coverage.sample_transfer(2'b00, 1'b0, 2'b00, 1);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_interrupt(4, rd[4], 1'b0, 1'b0, tb_top.spi.irq);

            if (rd[4] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] TRANSFER_DONE not set");
                ref_model.error_count++;
            end

            if (tb_top.spi.irq !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] IRQ not asserted for TRANSFER_DONE (R16)");
                ref_model.error_count++;
            end

            drain_one_rx(ref_model, coverage);
            coverage.sample_fifo(0, 0);

            // ================================================================
            // INT_EN masking
            // ================================================================
            coverage.sample_interrupt_phase(`COV_INT_MASKED);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00BB);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_fifo(1, 0);

            test_utils::wait_transfer_done(5000, status, timed_out);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (timed_out) begin
                $display("[SCOREBOARD_ERROR] interrupt_test timeout waiting for masked transfer");
                ref_model.error_count++;
                return;
            end

            ref_model.predict_transfer(32'h0000_0000);
            coverage.sample_fifo(0, 1);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_interrupt(4, rd[4], 1'b0, 1'b1, tb_top.spi.irq);

            if (rd[4] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] Masked event not captured in INT_STAT");
                ref_model.error_count++;
            end

            if (tb_top.spi.irq !== 1'b0) begin
                $display("[SCOREBOARD_ERROR] IRQ asserted while interrupt masked");
                ref_model.error_count++;
            end

            drain_one_rx(ref_model, coverage);
            coverage.sample_fifo(0, 0);

            // ================================================================
            // TX_EMPTY interrupt.
            // ================================================================
            coverage.sample_interrupt_phase(`COV_INT_TX_EMPTY);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_0001);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00CC);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_fifo(1, 0);

            test_utils::wait_transfer_done(5000, status, timed_out);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (timed_out) begin
                $display("[SCOREBOARD_ERROR] interrupt_test timeout waiting for TX_EMPTY transfer");
                ref_model.error_count++;
                return;
            end

            ref_model.predict_transfer(32'h0000_0000);
            drain_one_rx(ref_model, coverage);
            coverage.sample_fifo(0, 0);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_interrupt(0, rd[0], 1'b0, 1'b0, tb_top.spi.irq);

            if (rd[0] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] TX_EMPTY interrupt not set");
                ref_model.error_count++;
            end

            // ================================================================
            // RX_FULL interrupt.
            // ================================================================
            coverage.sample_interrupt_phase(`COV_INT_RX_FULL);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_0002);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            for (int i = 0; i < 8; i++) begin
                test_utils::write_reg(ref_model,
                                      test_utils::APB_TX_DATA,
                                      32'h0000_0010 + i);
                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
                coverage.sample_fifo(1, i);

                test_utils::wait_transfer_done(5000, status, timed_out);
                coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

                if (timed_out) begin
                    $display("[SCOREBOARD_ERROR] interrupt_test timeout during RX_FULL fill i=%0d", i);
                    ref_model.error_count++;
                    return;
                end

                ref_model.predict_transfer(32'h0000_0000);
                coverage.sample_fifo(0, i + 1);

                if (i < 7)
                    repeat (2) @(posedge tb_top.PCLK);
            end

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_interrupt(1, rd[1], 1'b0, 1'b0, tb_top.spi.irq);

            if (rd[1] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] RX_FULL interrupt not set (R12)");
                ref_model.error_count++;
            end

            for (int i = 0; i < 8; i++) begin
                drain_one_rx(ref_model, coverage);
                coverage.sample_fifo(0, 7 - i);
            end

            // ================================================================
            // TX_OVF interrupt.
            // ================================================================
            coverage.sample_interrupt_phase(`COV_INT_TX_OVF);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_0004);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
            coverage.sample_ss(4'h0, 4'h0, tb_top.spi.ss_n);

            for (int i = 0; i < 9; i++) begin
                test_utils::write_reg(ref_model,
                                      test_utils::APB_TX_DATA,
                                      32'h0000_0020 + i);
                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
                coverage.sample_fifo((i < 8) ? (i + 1) : 8, 0);
            end

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_interrupt(2, rd[2], 1'b0, 1'b0, tb_top.spi.irq);
            coverage.sample_status_flags(1'b1, rd[2], 1'b1, 1'b0);

            if (rd[2] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] TX_OVF interrupt not set (R13)");
                ref_model.error_count++;
            end

            // ================================================================
            // W1C clear.
            // ================================================================
            coverage.sample_interrupt_phase(`COV_INT_W1C_CLEAR);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_0004);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_interrupt(2, 1'b0, 1'b1, 1'b0, tb_top.spi.irq);

            if (rd[2] !== 1'b0) begin
                $display("[SCOREBOARD_ERROR] W1C failed (R17)");
                ref_model.error_count++;
            end

            // ================================================================
            // Cleanup.
            // ================================================================
            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            if (ref_model.error_count == 0)
                coverage.sample_interrupt_phase(`COV_INT_PASS);

            $display("[INFO] interrupt_test: finished, errors=%0d",
                     ref_model.error_count);
        end
    endtask

endclass

`endif