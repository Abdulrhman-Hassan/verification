`ifndef DELAY_TRANSFER_TEST_SV
`define DELAY_TRANSFER_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class delay_transfer_test;

    static task run(ref spi_ref_model ref_model,
                    ref spi_coverage_col coverage);

        bit [31:0] status;
        bit [31:0] rd;
        bit        timed_out;
        bit [31:0] ctrl;

        bit [31:0] tx0;
        bit [31:0] tx1;
        bit [7:0]  delay_cfg;

        begin
            $display("[INFO] delay_transfer_test: starting");

            test_utils::reset_dut(ref_model);

            tx0       = 32'h0000_0012;
            tx1       = 32'h0000_0034;
            delay_cfg = 8'd8;


            test_utils::configure_slave(
                2'b00,          // mode 0
                2'b00,          // 8-bit
                1'b0,           // MSB-first
                32'h0000_0000
            );

            ctrl = test_utils::build_ctrl(
                2'b00,          // mode 0
                2'b00,          // 8-bit
                1'b0,           // MSB-first
                1'b1            // loopback on
            );

            // -----------------------------------------------------------------
            // Coverage for delay/burst scenario
            // -----------------------------------------------------------------
            coverage.sample_config_full(
                2'b00,
                1'b0,
                2'b00,
                1'b1
            );

            coverage.sample_clk_div(16'd0);
            coverage.sample_delay(delay_cfg);

            coverage.sample_fifo(0, 0);

            // -----------------------------------------------------------------
            // configure DUT
            // -----------------------------------------------------------------
            test_utils::write_reg(ref_model, test_utils::APB_CLK_DIV, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CLK_DIV, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_DELAY, {24'h0, delay_cfg});
            coverage.sample_register_access(test_utils::APB_DELAY, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, ctrl);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_INT_EN, 32'h0000_001F);
            coverage.sample_register_access(test_utils::APB_INT_EN, 1'b1, 1'b0);

            // Queue two TX words while SS inactive.
            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, tx0);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_fifo(1, 0);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, tx1);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
            coverage.sample_fifo(2, 0);

            // Assert SS to start burst.
            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0001);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
            coverage.sample_ss(4'h1, 4'h0, tb_top.spi.ss_n);

            coverage.sample_transfer_scenario(
                2'b00,          // mode
                1'b0,           // lsb_first
                2'b00,          // width
                1'b1,           // loopback
                16'd0,          // clk_div
                delay_cfg,      // delay
                4'h1,           // ss_en
                4'h0,           // ss_val
                tb_top.spi.ss_n,
                2,              // tx_occ approximate
                0,              // rx_occ before burst
                2               // transfer_count
            );

            // -----------------------------------------------------------------
            // Wait until both transfers finish and TX FIFO becomes empty.
            // -----------------------------------------------------------------
            test_utils::wait_idle_tx_empty(6000, status, timed_out);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            if (timed_out) begin
                $display("[SCOREBOARD_ERROR] delay_transfer_test timeout waiting for delayed burst");
                ref_model.error_count++;
                return;
            end

            // -----------------------------------------------------------------
            // Predict two completed transfers.
            // Loopback means RX should equal TX.
            // -----------------------------------------------------------------
            ref_model.predict_transfer(32'h0000_0000);
            ref_model.predict_transfer(32'h0000_0000);

            coverage.sample_transfer(2'b00, 1'b0, 2'b00, 2);
            coverage.sample_fifo(0, 2);

            // -----------------------------------------------------------------
            // Read RX FIFO and compare order.
            // -----------------------------------------------------------------
            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
            ref_model.check_rx(rd);
            coverage.sample_fifo(0, 1);

            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);
            ref_model.check_rx(rd);
            coverage.sample_fifo(0, 0);

            // Cleanup.
            test_utils::write_reg(ref_model, test_utils::APB_SS_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_SS_CTRL, 1'b1, 1'b0);
            coverage.sample_ss(4'h0, 4'h0, tb_top.spi.ss_n);

            $display("[INFO] delay_transfer_test: finished, errors=%0d",
                     ref_model.error_count);
        end
    endtask

endclass

`endif