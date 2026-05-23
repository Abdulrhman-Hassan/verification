`ifndef W1C_RACE_TEST_SV
`define W1C_RACE_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../tests/test_utils.sv"

class w1c_race_test;

    static task automatic wait_core_idle(input int max_cycles);
        int cyc;
        begin
            for (cyc = 0; cyc < max_cycles; cyc++) begin
                @(posedge tb_top.PCLK);
                if (!tb_top.u_wrap.u_dut.u_core.busy)
                    return;
            end
        end
    endtask


    static task automatic drain_rx_fifo(ref spi_coverage_col coverage);
        bit [31:0] rd;
        begin
            for (int j = 0; j < 8; j++) begin
                test_utils::read_reg(test_utils::APB_RX_DATA, rd);
                coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
            end
            coverage.sample_fifo(0, 0);
        end
    endtask


    static task automatic clear_int_stat(ref spi_ref_model ref_model,
                                         ref spi_coverage_col coverage);
        begin
            test_utils::write_reg(ref_model,
                                  test_utils::APB_INT_STAT,
                                  32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);
        end
    endtask


    static task automatic wait_transfer_done_pulse(output int delay_cycles);
        int cyc;
        begin
            delay_cycles = 0;
            for (cyc = 0; cyc < 100; cyc++) begin
                @(posedge tb_top.PCLK);
                delay_cycles++;
                if (tb_top.u_wrap.u_dut.u_core.transfer_done_pulse)
                    return;
            end
        end
    endtask


    static task automatic wait_tx_pop_pulse(output int delay_cycles);
        int cyc;
        begin
            delay_cycles = 0;
            for (cyc = 0; cyc < 100; cyc++) begin
                @(posedge tb_top.PCLK);
                delay_cycles++;
                if (tb_top.u_wrap.u_dut.u_core.tx_pop)
                    return;
            end
        end
    endtask


    static task automatic wait_rx_push_valid_pulse(output int delay_cycles);
        int cyc;
        begin
            delay_cycles = 0;
            for (cyc = 0; cyc < 100; cyc++) begin
                @(posedge tb_top.PCLK);
                delay_cycles++;
                if (tb_top.u_wrap.u_dut.u_core.rx_push_valid)
                    return;
            end
        end
    endtask


    static task run(ref spi_ref_model    ref_model,
                    ref spi_coverage_col coverage);

        bit [31:0] rd;
        bit [31:0] ctrl;
        int        cal_delay;

        $display("[INFO] w1c_race_test: starting");

        coverage.sample_w1c_phase(`COV_W1C_RESET);

        test_utils::reset_dut(ref_model);

        coverage.sample_config_full(2'b00, 1'b0, 2'b00, 1'b0);
        coverage.sample_clk_div(16'd0);
        coverage.sample_delay(8'd0);
        coverage.sample_fifo(0, 0);

        // ---------------------------------------------------------------------
        // Init.
        // ---------------------------------------------------------------------
        coverage.sample_w1c_phase(`COV_W1C_CONFIG);

        test_utils::configure_slave(2'b00, 2'b00, 1'b0, 32'h0000_00A5);

        ctrl = test_utils::build_ctrl(2'b00, 2'b00, 1'b0, 1'b0);

        test_utils::write_reg(ref_model, test_utils::APB_CLK_DIV, 32'h0000_0000);
        coverage.sample_register_access(test_utils::APB_CLK_DIV, 1'b1, 1'b0);

        test_utils::write_reg(ref_model, test_utils::APB_DELAY, 32'h0000_0000);
        coverage.sample_register_access(test_utils::APB_DELAY, 1'b1, 1'b0);

        test_utils::write_reg(ref_model, test_utils::APB_CTRL, ctrl);
        coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

        test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0001);
        coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
        coverage.sample_ss(4'h1, 4'h0, tb_top.spi.ss_n);

        test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_001F);
        coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

        clear_int_stat(ref_model, coverage);

        // =====================================================================
        // Setup 1: transfer_done timing.
        // =====================================================================
        coverage.sample_w1c_phase(`COV_W1C_CAL_DONE);

        test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00CA);
        coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
        coverage.sample_fifo(1, 0);

        wait_transfer_done_pulse(cal_delay);
        wait_core_idle(100);
        repeat (5) @(posedge tb_top.PCLK);

        test_utils::read_reg(test_utils::APB_RX_DATA, rd);
        coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
        coverage.sample_fifo(0, 0);

        clear_int_stat(ref_model, coverage);

        // =====================================================================
        // Race 1: TRANSFER_DONE, INT_STAT[4].
        // =====================================================================
        coverage.sample_w1c_phase(`COV_W1C_RACE_DONE);

        for (int d = cal_delay - 6; d <= cal_delay + 3; d++) begin
            if (d < 0)
                continue;

            clear_int_stat(ref_model, coverage);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00AA);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

            repeat (d) @(posedge tb_top.PCLK);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_0010);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);
            coverage.sample_interrupt(4, 1'b1, 1'b1, 1'b0, tb_top.spi.irq);

            wait_core_idle(100);
            repeat (3) @(posedge tb_top.PCLK);

            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
        end

        // =====================================================================
        // Setup 2: tx_pop timing.
        // =====================================================================
        coverage.sample_w1c_phase(`COV_W1C_CAL_TX_EMPTY);

        clear_int_stat(ref_model, coverage);

        test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00BB);
        coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

        wait_tx_pop_pulse(cal_delay);
        wait_core_idle(100);

        test_utils::read_reg(test_utils::APB_RX_DATA, rd);
        coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);

        clear_int_stat(ref_model, coverage);

        // =====================================================================
        // Race 2: TX_EMPTY, INT_STAT[0].
        // =====================================================================
        coverage.sample_w1c_phase(`COV_W1C_RACE_TX_EMPTY);

        for (int d = cal_delay - 6; d <= cal_delay + 3; d++) begin
            if (d < 0)
                continue;

            clear_int_stat(ref_model, coverage);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00CC);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

            repeat (d) @(posedge tb_top.PCLK);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_0001);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);
            coverage.sample_interrupt(0, 1'b1, 1'b1, 1'b0, tb_top.spi.irq);

            wait_core_idle(100);
            repeat (3) @(posedge tb_top.PCLK);

            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
        end

        // =====================================================================
        // setup 3: rx_push_valid timing.
        // =====================================================================
        coverage.sample_w1c_phase(`COV_W1C_CAL_RX);

        clear_int_stat(ref_model, coverage);

        test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_0001);
        coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

        wait_rx_push_valid_pulse(cal_delay);
        wait_core_idle(100);
        clear_int_stat(ref_model, coverage);

        // =====================================================================
        // Race 3: RX_FULL, INT_STAT[1].
        // =====================================================================
        coverage.sample_w1c_phase(`COV_W1C_RACE_RX_FULL);

        for (int d = cal_delay - 6; d <= cal_delay + 3; d++) begin
            if (d < 0)
                continue;

            drain_rx_fifo(coverage);
            clear_int_stat(ref_model, coverage);

            for (int i = 0; i < 7; i++) begin
                test_utils::write_reg(ref_model,
                                      test_utils::APB_TX_DATA,
                                      32'h0000_0001 + i);
                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

                wait_transfer_done_pulse(cal_delay);
                wait_core_idle(100);
                coverage.sample_fifo(0, i + 1);

                clear_int_stat(ref_model, coverage);
            end

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00FF);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

            repeat (d) @(posedge tb_top.PCLK);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_0002);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);
            coverage.sample_interrupt(1, 1'b1, 1'b1, 1'b0, tb_top.spi.irq);

            wait_core_idle(100);
            repeat (3) @(posedge tb_top.PCLK);
            coverage.sample_fifo(0, 8);
        end

        // =====================================================================
        // Race 4: RX_OVF, INT_STAT[3].
        // =====================================================================
        coverage.sample_w1c_phase(`COV_W1C_RACE_RX_OVF);

        for (int d = cal_delay - 6; d <= cal_delay + 3; d++) begin
            if (d < 0)
                continue;

            drain_rx_fifo(coverage);
            clear_int_stat(ref_model, coverage);

            for (int i = 0; i < 8; i++) begin
                test_utils::write_reg(ref_model,
                                      test_utils::APB_TX_DATA,
                                      32'h0000_0001 + i);
                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

                wait_transfer_done_pulse(cal_delay);
                wait_core_idle(100);
                coverage.sample_fifo(0, i + 1);

                clear_int_stat(ref_model, coverage);
            end

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00AA);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

            repeat (d) @(posedge tb_top.PCLK);

            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_0008);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);
            coverage.sample_interrupt(3, 1'b1, 1'b1, 1'b0, tb_top.spi.irq);

            wait_core_idle(100);
            repeat (3) @(posedge tb_top.PCLK);
            coverage.sample_fifo(0, 8);
        end

        drain_rx_fifo(coverage);
        clear_int_stat(ref_model, coverage);

        test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0000);
        coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
        coverage.sample_ss(4'h0, 4'h0, tb_top.spi.ss_n);

        test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_0000);
        coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

        test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
        coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

        if (ref_model.error_count == 0)
            coverage.sample_w1c_phase(`COV_W1C_PASS);

        $display("[INFO] w1c_race_test: finished, errors=%0d",
                 ref_model.error_count);
    endtask

endclass

`endif