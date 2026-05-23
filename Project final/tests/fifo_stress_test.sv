`ifndef FIFO_STRESS_TEST_SV
`define FIFO_STRESS_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class fifo_stress_test;

    static task run(ref spi_ref_model ref_model,
                    ref spi_coverage_col coverage);

        bit [31:0] status, rd;
        bit timed_out;
        bit [31:0] ctrl;
        bit [31:0] exp_q[$];

        begin
            $display("[INFO] fifo_stress_test: starting");

            coverage.sample_fifo_phase(`COV_FIFO_RESET);
            test_utils::reset_dut(ref_model);

            coverage.sample_fifo(0, 0);
            coverage.sample_config_full(2'b00, 1'b0, 2'b00, 1'b0);
            coverage.sample_clk_div(16'd0);
            coverage.sample_delay(8'd0);

            // ================================================================
            //    0)- TX_DATA read returns zero and does not push
            //      - RX_DATA read while empty returns zero
            //      - RX_DATA empty read does not set RX_OVF
            //      - RX_DATA write ignored
            // ================================================================
            coverage.sample_fifo_phase(`COV_FIFO_CFG_HOLD);

            ctrl = test_utils::build_ctrl(2'b00, 2'b00, 1'b0, 1'b0);
            test_utils::write_reg(ref_model, test_utils::APB_CTRL, ctrl);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_TX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b0, 1'b1);

            if (rd != 32'h0000_0000) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test TX_DATA read returned non-zero rd=0x%08h", rd);
                ref_model.error_count++;
            end

            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
            coverage.sample_error_case(
                1'b0,   // tx_full_write
                1'b1,   // rx_empty_read
                1'b0,   // rx_full_overflow
                1'b0,   // illegal_width
                1'b0    // reserved_access
            );

            if (rd != 32'h0000_0000) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test RX empty read returned non-zero rd=0x%08h", rd);
                ref_model.error_count++;
            end

            test_utils::read_reg(test_utils::APB_STATUS, status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (status[6]) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test RX_OVF set after empty RX read, STATUS=0x%08h", status);
                ref_model.error_count++;
            end

            test_utils::write_reg(ref_model, test_utils::APB_RX_DATA, 32'hDEAD_BEEF);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_STATUS, status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (!status[4]) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test RX_DATA write changed empty RX FIFO, STATUS=0x%08h", status);
                ref_model.error_count++;
            end

            // ================================================================
            // 1)   TX count 0..8
            //      - TX_EMPTY/TX_FULL flag behavior
            //      - TX write accepted while not full
            //      - TX write pointer advances
            //      - TX write while full is discarded
            //      - TX_OVF and INT_STAT[2]
            // ================================================================
            
            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
            coverage.sample_ss(4'h0, 4'h0, tb_top.spi.ss_n);

            coverage.sample_fifo_phase(`COV_FIFO_FILL_TX);

            for (int i = 0; i < 8; i++) begin
                test_utils::write_reg(ref_model,
                                      test_utils::APB_TX_DATA,
                                      32'h0000_0010 + i);

                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
                coverage.sample_fifo(i + 1, 0);
            end

            test_utils::read_reg(test_utils::APB_STATUS, status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);
            coverage.sample_status_flags(status[1], status[5], status[4], status[6]);

            if (!status[1]) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test TX_FULL did not assert on 8 entries, STATUS=0x%08h", status);
                ref_model.error_count++;
            end

            coverage.sample_fifo_phase(`COV_FIFO_TX_FULL);

            test_utils::write_reg(ref_model,
                                  test_utils::APB_TX_DATA,
                                  32'h0000_00EE);

            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_error_case(
                1'b1,   // tx_full_write
                1'b0,   // rx_empty_read
                1'b0,   // rx_full_overflow
                1'b0,   // illegal_width
                1'b0    // reserved_access
            );

            test_utils::read_reg(test_utils::APB_STATUS, status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);
            coverage.sample_status_flags(status[1], status[5], status[4], status[6]);

            if (!status[5]) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test TX_OVF did not assert after 9th write, STATUS=0x%08h", status);
                ref_model.error_count++;
            end

            coverage.sample_fifo_phase(`COV_FIFO_TX_OVF);

            // Flush FIFOs by disabling CTRL.EN.
            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            repeat (3) @(posedge tb_top.PCLK);

            test_utils::read_reg(test_utils::APB_STATUS, status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);
            coverage.sample_fifo(0, 0);
            coverage.sample_fifo_phase(`COV_FIFO_FLUSH);

            if (!status[2] || !status[4] || status[0]) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test FIFO flush failed, STATUS=0x%08h", status);
                ref_model.error_count++;
            end

            // Clear sticky interrupt status from TX overflow section.
            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            repeat (2) @(posedge tb_top.PCLK);

            // ================================================================
            // 2)  - TX pop order
            //      - RX push order
            //      - RX read pop when not empty
            //      - RX read pointer advance
            // ================================================================
            coverage.sample_fifo_phase(`COV_FIFO_CFG_BURST);

            test_utils::configure_slave(2'b00, 2'b00, 1'b0, 32'h0000_0000);

            ctrl = test_utils::build_ctrl(
                2'b00,    // mode 0
                2'b00,    // 8-bit
                1'b0,     // MSB-first
                1'b1      // loopback on
            );

            test_utils::write_reg(ref_model, test_utils::APB_CLK_DIV, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CLK_DIV, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_DELAY, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_DELAY, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, ctrl);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            coverage.sample_config_full(2'b00, 1'b0, 2'b00, 1'b1);
            coverage.sample_clk_div(16'd0);
            coverage.sample_delay(8'd0);

            exp_q.delete();

            coverage.sample_fifo_phase(`COV_FIFO_QUEUE_BURST);

            for (int j = 0; j < 4; j++) begin
                bit [31:0] word;
                word = 32'h0000_00A0 + j;

                test_utils::write_reg(ref_model,
                                      test_utils::APB_TX_DATA,
                                      word);

                exp_q.push_back(word & 32'h0000_00FF);

                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
                coverage.sample_fifo(j + 1, 0);
            end

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0001);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
            coverage.sample_ss(4'h1, 4'h0, tb_top.spi.ss_n);
            coverage.sample_fifo_phase(`COV_FIFO_SS_ASSERT);

            coverage.sample_transfer_scenario(
                2'b00,
                1'b0,
                2'b00,
                1'b1,
                16'd0,
                8'd0,
                4'h1,
                4'h0,
                tb_top.spi.ss_n,
                4,
                0,
                4
            );

            test_utils::wait_idle_tx_empty(5000, status, timed_out);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (timed_out) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test timeout waiting for 4-word loopback burst");
                ref_model.error_count++;
                return;
            end

            coverage.sample_fifo_phase(`COV_FIFO_BURST_DONE);
            coverage.sample_transfer(2'b00, 1'b0, 2'b00, 4);
            coverage.sample_fifo(0, 4);

            coverage.sample_fifo_phase(`COV_FIFO_RX_READ);

            for (int m = 0; m < 4; m++) begin
                bit [31:0] exp;

                test_utils::read_reg(test_utils::APB_RX_DATA, rd);
                coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);

                exp = exp_q.pop_front();

                if ((rd & 32'h0000_00FF) != exp) begin
                    $display("[SCOREBOARD_ERROR] fifo_stress_test RX order mismatch index=%0d exp=0x%08h got=0x%08h",
                             m, exp, rd);
                    ref_model.error_count++;
                end

                coverage.sample_fifo(0, 3 - m);
            end

            // Extra empty read after draining RX.
            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
            coverage.sample_error_case(1'b0, 1'b1, 1'b0, 1'b0, 1'b0);

            if (rd != 32'h0000_0000) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test RX empty read after drain returned non-zero rd=0x%08h", rd);
                ref_model.error_count++;
            end

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
            coverage.sample_ss(4'h0, 4'h0, tb_top.spi.ss_n);
            coverage.sample_fifo_phase(`COV_FIFO_SS_CLEANUP);

            // Clear interrupts before RX full/overflow scenario.
            test_utils::write_reg(ref_model, test_utils::APB_INT_STAT, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_STAT, 1'b1, 1'b0);

            repeat (2) @(posedge tb_top.PCLK);

            // ================================================================
            // 3) RX FIFO full and RX overflow invokatiom
            // ================================================================
            coverage.sample_fifo_phase(`COV_FIFO_CFG_BURST);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, ctrl);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0001);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);

            coverage.sample_fifo_phase(`COV_FIFO_QUEUE_BURST);

            // First 4 received words.
            for (int a = 0; a < 4; a++) begin
                test_utils::write_reg(ref_model,
                                      test_utils::APB_TX_DATA,
                                      32'h0000_0050 + a);
                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            end

            test_utils::wait_idle_tx_empty(5000, status, timed_out);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (timed_out) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test timeout waiting for RX fill burst 1");
                ref_model.error_count++;
                return;
            end

            coverage.sample_fifo(0, 4);

            // Next 4 received words -> RX should become full.
            for (int b = 0; b < 4; b++) begin
                test_utils::write_reg(ref_model,
                                      test_utils::APB_TX_DATA,
                                      32'h0000_0060 + b);
                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            end

            test_utils::wait_idle_tx_empty(5000, status, timed_out);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (timed_out) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test timeout waiting for RX fill burst 2");
                ref_model.error_count++;
                return;
            end

            coverage.sample_fifo(0, 8);

            test_utils::read_reg(test_utils::APB_STATUS, status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);
            coverage.sample_status_flags(status[1], status[5], status[4], status[6]);

            if (!status[3]) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test RX_FULL did not assert after 8 received words, STATUS=0x%08h",
                         status);
                ref_model.error_count++;
            end

            coverage.sample_fifo_phase(`COV_FIFO_TX_FULL);

            // Ninth received word -> RX overflow.
            test_utils::write_reg(ref_model,
                                  test_utils::APB_TX_DATA,
                                  32'h0000_0077);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

            test_utils::wait_idle_tx_empty(5000, status, timed_out);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (timed_out) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test timeout waiting for RX overflow transfer");
                ref_model.error_count++;
                return;
            end

            test_utils::read_reg(test_utils::APB_STATUS, status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);
            coverage.sample_status_flags(status[1], status[5], status[4], status[6]);

            coverage.sample_error_case(
                1'b0,   // tx_full_write
                1'b0,   // rx_empty_read
                1'b1,   // rx_full_overflow
                1'b0,   // illegal_width
                1'b0    // reserved_access
            );

            if (!status[6]) begin
                $display("[SCOREBOARD_ERROR] fifo_stress_test RX_OVF did not assert after 9th received word, STATUS=0x%08h",
                         status);
                ref_model.error_count++;
            end

            coverage.sample_fifo_phase(`COV_FIFO_TX_OVF);

            // Drain RX FIFO after overflow section.
            for (int c = 0; c < 8; c++) begin
                test_utils::read_reg(test_utils::APB_RX_DATA, rd);
                coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
            end

            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
            coverage.sample_ss(4'h0, 4'h0, tb_top.spi.ss_n);

            coverage.sample_fifo_phase(`COV_FIFO_PASS);

            $display("[INFO] fifo_stress_test: finished, errors=%0d",
                     ref_model.error_count);
        end
    endtask

endclass

`endif