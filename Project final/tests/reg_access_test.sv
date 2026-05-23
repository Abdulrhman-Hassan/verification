// reg_access_test.sv — DIRECTED, R1, R2, R3, R13, R15, R17, R20, R23
`ifndef REG_ACCESS_TEST_SV
`define REG_ACCESS_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class reg_access_test;

    static task run(ref spi_ref_model     ref_model,
                    ref spi_coverage_col  coverage);

        bit [31:0] rd;
        bit [31:0] ctrl;

        begin
            $display("[INFO] reg_access_test: starting");

            coverage.sample_reg_phase(`COV_REG_RESET);

            test_utils::reset_dut(ref_model);

            // ================================================================
            // RESET VALUES (R2)
            // ================================================================
            test_utils::read_reg(test_utils::APB_STATUS, rd);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);
            coverage.sample_register_reset(test_utils::APB_STATUS);
            ref_model.check_reg("STATUS_RST", 32'h0000_0014, rd);

            test_utils::read_reg(test_utils::APB_CTRL, rd);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b0, 1'b1);
            coverage.sample_register_reset(test_utils::APB_CTRL);
            ref_model.check_reg("CTRL_RST", 32'h0000_0000, rd);

            test_utils::read_reg(test_utils::APB_CLK_DIV, rd);
            coverage.sample_register_access(test_utils::APB_CLK_DIV, 1'b0, 1'b1);
            coverage.sample_register_reset(test_utils::APB_CLK_DIV);
            ref_model.check_reg("CLK_DIV_RST", 32'h0000_0000, rd);

            test_utils::read_reg(test_utils::APB_SS_CTRL, rd);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b0, 1'b1);
            coverage.sample_register_reset(test_utils::APB_SS_CTRL);
            ref_model.check_reg("SS_CTRL_RST", 32'h0000_0000, rd);

            test_utils::read_reg(test_utils::APB_INT_EN, rd);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b0, 1'b1);
            coverage.sample_register_reset(test_utils::APB_INT_EN);
            ref_model.check_reg("INT_EN_RST", 32'h0000_0000, rd);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_register_reset(test_utils::APB_INT_STAT);
            ref_model.check_reg("INT_STAT_RST", 32'h0000_0000, rd);

            test_utils::read_reg(test_utils::APB_DELAY, rd);
            coverage.sample_register_access(test_utils::APB_DELAY, 1'b0, 1'b1);
            coverage.sample_register_reset(test_utils::APB_DELAY);
            ref_model.check_reg("DELAY_RST", 32'h0000_0000, rd);

            // ================================================================
            // R/W REGISTERS (R1)
            // ================================================================
            coverage.sample_reg_phase(`COV_REG_RW);

            ctrl = test_utils::build_ctrl(
                2'b11,
                2'b10,
                1'b1,
                1'b1,
                1'b1,
                1'b1
            );

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'hFFFF_0000 | ctrl);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);
            coverage.sample_config_full(2'b11, 1'b1, 2'b10, 1'b1);

            test_utils::read_reg(test_utils::APB_CTRL, rd);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b0, 1'b1);
            ref_model.check_reg("CTRL_RW", ctrl, rd);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_CLK_DIV, 32'hFFFF_ABCD);
            coverage.sample_register_access(test_utils::APB_CLK_DIV, 1'b1, 1'b0);
            coverage.sample_clk_div(16'hABCD);

            test_utils::read_reg(test_utils::APB_CLK_DIV, rd);
            coverage.sample_register_access(test_utils::APB_CLK_DIV, 1'b0, 1'b1);
            ref_model.check_reg("CLK_DIV_RW", 32'h0000_ABCD, rd);

            test_utils::write_reg(ref_model, test_utils::APB_CLK_DIV, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CLK_DIV, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'hFFFF_FF5A);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_SS_CTRL, rd);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b0, 1'b1);
            ref_model.check_reg("SS_CTRL_RW", 32'h0000_005A, rd);

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'hFFFF_FFFF);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_INT_EN, rd);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b0, 1'b1);
            ref_model.check_reg("INT_EN_RW", 32'h0000_001F, rd);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_DELAY, 32'hFFFF_FFA5);
            coverage.sample_register_access(test_utils::APB_DELAY, 1'b1, 1'b0);
            coverage.sample_delay(8'hA5);

            test_utils::read_reg(test_utils::APB_DELAY, rd);
            coverage.sample_register_access(test_utils::APB_DELAY, 1'b0, 1'b1);
            ref_model.check_reg("DELAY_RW", 32'h0000_00A5, rd);

            test_utils::write_reg(ref_model, test_utils::APB_DELAY, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_DELAY, 1'b1, 1'b0);

            // ================================================================
            // TX_DATA is WO (R1)
            // ================================================================
            coverage.sample_reg_phase(`COV_REG_TX_WO);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0003);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_BEEF);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_fifo(1, 0);

            test_utils::read_reg(test_utils::APB_TX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b0, 1'b1);
            ref_model.check_reg("TX_WO", 32'h0000_0000, rd);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            // ================================================================
            // RX empty read returns 0 (R15)
            // ================================================================
            coverage.sample_reg_phase(`COV_REG_RX_EMPTY);

            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
            coverage.sample_error_case(1'b0, 1'b1, 1'b0, 1'b0, 1'b0);
            coverage.sample_fifo(0, 0);
            ref_model.check_reg("RX_EMPTY", 32'h0000_0000, rd);

            // ================================================================
            // Reserved offsets read 0 (R23)
            // ================================================================
            coverage.sample_reg_phase(`COV_REG_RESERVED);

            test_utils::read_reg(8'h24, rd);
            coverage.sample_register_access(8'h24, 1'b0, 1'b1);
            coverage.sample_error_case(1'b0, 1'b0, 1'b0, 1'b0, 1'b1);
            ref_model.check_reg("RSVD_0x24", 32'h0000_0000, rd);

            test_utils::read_reg(8'h30, rd);
            coverage.sample_register_access(8'h30, 1'b0, 1'b1);
            coverage.sample_error_case(1'b0, 1'b0, 1'b0, 1'b0, 1'b1);
            ref_model.check_reg("RSVD_0x30", 32'h0000_0000, rd);

            // ================================================================
            // W1C behavior using TX_OVF (R13, R17)
            // ================================================================
            coverage.sample_reg_phase(`COV_REG_W1C);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0003);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            repeat (9) begin
                test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00FF);
                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            end

            coverage.sample_fifo(8, 0);
            coverage.sample_error_case(1'b1, 1'b0, 1'b0, 1'b0, 1'b0);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_interrupt(2, rd[2], 1'b0, 1'b0, tb_top.spi.irq);

            if (rd[2] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] TX_OVF not set after overflow (R13)");
                ref_model.error_count++;
            end

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_0004);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);
            coverage.sample_interrupt(2, 1'b0, 1'b1, 1'b0, tb_top.spi.irq);

            if (rd[2] !== 1'b0) begin
                $display("[SCOREBOARD_ERROR] W1C did not clear TX_OVF (R17)");
                ref_model.error_count++;
            end

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00FF);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);

            if (rd[2] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] TX_OVF not re-set");
                ref_model.error_count++;
            end

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_INT_STAT, rd);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b0, 1'b1);

            if (rd[2] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] Writing 0 cleared INT_STAT (R17)");
                ref_model.error_count++;
            end

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            // ================================================================
            // CTRL.EN 1->0 flushes FIFOs (R3)
            // ================================================================
            coverage.sample_reg_phase(`COV_REG_FLUSH);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0003);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00AA);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_fifo(1, 0);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00BB);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_fifo(2, 0);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            repeat (3) @(posedge tb_top.PCLK);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0003);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_STATUS, rd);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);
            coverage.sample_status_flags(rd[1], rd[5], rd[4], rd[6]);
            coverage.sample_fifo(0, 0);

            if (rd[2] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] TX FIFO not flushed after EN 1->0 (R3)");
                ref_model.error_count++;
            end

            if (rd[4] !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] RX FIFO not flushed after EN 1->0 (R3)");
                ref_model.error_count++;
            end

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            if (ref_model.error_count == 0)
                coverage.sample_reg_phase(`COV_REG_PASS);

            $display("[INFO] reg_access_test: finished, errors=%0d",
                     ref_model.error_count);
        end
    endtask

endclass

`endif