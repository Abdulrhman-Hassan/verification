`ifndef ERROR_INJECTION_TEST_SV
`define ERROR_INJECTION_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class error_injection_test;

    static task run(ref spi_ref_model ref_model,
                    ref spi_coverage_col coverage);

        bit [31:0] rd;
        bit [31:0] before_status;
        bit [31:0] after_status;
        bit [31:0] ctrl;

        begin
            $display("[INFO] error_injection_test: starting");

            test_utils::reset_dut(ref_model);

            coverage.sample_error_phase(`COV_ERR_RESET);
            coverage.sample_fifo(0, 0);

            // -----------------------------------------------------------------
            // Reserved reads return zero and writes are ignored.
            // -----------------------------------------------------------------
            test_utils::read_reg(8'h24, rd);
            coverage.sample_register_access(8'h24, 1'b0, 1'b1);

            coverage.sample_error_case(
                1'b0,
                1'b0,
                1'b0,
                1'b0,
                1'b1
            );

            coverage.sample_error_phase(`COV_ERR_RESERVED_READ);

            ref_model.check_reg("reserved read 0x24", 32'h0000_0000, rd);

            test_utils::write_reg(ref_model, 8'h24, 32'hFFFF_FFFF);
            coverage.sample_register_access(8'h24, 1'b1, 1'b0);

            coverage.sample_error_case(
                1'b0,
                1'b0,
                1'b0,
                1'b0,
                1'b1
            );

            coverage.sample_error_phase(`COV_ERR_RESERVED_WRITE);

            test_utils::read_reg(8'h24, rd);
            coverage.sample_register_access(8'h24, 1'b0, 1'b1);

            ref_model.check_reg("reserved read after write", 32'h0000_0000, rd);

            // -----------------------------------------------------------------
            // RX_DATA read while empty returns zero and must not set RX_OVF.
            // -----------------------------------------------------------------
            test_utils::read_reg(test_utils::APB_STATUS, before_status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            test_utils::read_reg(test_utils::APB_RX_DATA, rd);
            coverage.sample_register_access(test_utils::APB_RX_DATA, 1'b0, 1'b1);

            ref_model.check_rx(rd);

            test_utils::read_reg(test_utils::APB_STATUS, after_status);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            coverage.sample_error_case(
                1'b0,
                1'b1,
                1'b0,
                1'b0,
                1'b0
            );

            coverage.sample_status_flags(
                after_status[1],
                after_status[5],
                after_status[4],
                after_status[6]
            );

            coverage.sample_error_phase(`COV_ERR_RX_EMPTY_READ);

            if (after_status[6]) begin
                $display("[SCOREBOARD_ERROR] error_injection_test RX_OVF set after empty RX_DATA read");
                ref_model.error_count++;
            end

            // -----------------------------------------------------------------
            // TX_DATA write while disabled should be ignored.
            // -----------------------------------------------------------------
            test_utils::write_reg(ref_model, test_utils::APB_CTRL, 32'h0000_0000);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            test_utils::write_reg(ref_model, test_utils::APB_TX_DATA, 32'h0000_00AA);
            coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);

            test_utils::read_reg(test_utils::APB_STATUS, rd);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            coverage.sample_tx_disabled_case();
            coverage.sample_error_phase(`COV_ERR_TX_DISABLED);

            if (!rd[2]) begin
                $display("[SCOREBOARD_ERROR] error_injection_test TX_DATA accepted while CTRL.EN=0 STATUS=0x%08h",
                         rd);
                ref_model.error_count++;
            end

            // -----------------------------------------------------------------
            // Illegal WIDTH encoding with EN=0 only.
            // -----------------------------------------------------------------
            ctrl = test_utils::build_ctrl(
                2'b00,
                2'b11,
                1'b0,
                1'b0,
                1'b0,
                1'b1
            );

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, ctrl);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            coverage.sample_config_full(2'b00, 1'b0, 2'b11, 1'b0);

            test_utils::read_reg(test_utils::APB_CTRL, rd);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b0, 1'b1);

            coverage.sample_error_case(
                1'b0,
                1'b0,
                1'b0,
                1'b1,
                1'b0
            );

            coverage.sample_error_phase(`COV_ERR_ILLEGAL_WIDTH);

            ref_model.check_apb_read(
                test_utils::APB_CTRL,
                rd,
                "illegal width readback while disabled"
            );

            // -----------------------------------------------------------------
            // TX overflow error condition.
            // Keep SS inactive, enable DUT, and push 9 writes.
            // -----------------------------------------------------------------
            ctrl = test_utils::build_ctrl(
                2'b00,
                2'b00,
                1'b0,
                1'b0,
                1'b1,
                1'b1
            );

            test_utils::write_reg(ref_model, test_utils::APB_CTRL, ctrl);
            coverage.sample_register_access(test_utils::APB_CTRL, 1'b1, 1'b0);

            coverage.sample_config_full(2'b00, 1'b0, 2'b00, 1'b0);

            for (int i = 0; i < 9; i++) begin
                test_utils::write_reg(
                    ref_model,
                    test_utils::APB_TX_DATA,
                    32'h0000_0040 + i
                );

                coverage.sample_register_access(test_utils::APB_TX_DATA, 1'b1, 1'b0);
                coverage.sample_fifo((i < 8) ? (i + 1) : 8, 0);
            end

            test_utils::read_reg(test_utils::APB_STATUS, rd);
            coverage.sample_register_access(test_utils::APB_STATUS, 1'b0, 1'b1);

            coverage.sample_status_flags(
                rd[1],
                rd[5],
                rd[4],
                rd[6]
            );

            coverage.sample_error_case(
                1'b1,
                1'b0,
                1'b0,
                1'b0,
                1'b0
            );

            coverage.sample_error_phase(`COV_ERR_TX_OVF);

            if (!rd[5]) begin
                $display("[SCOREBOARD_ERROR] error_injection_test TX_OVF not set after write when full STATUS=0x%08h",
                         rd);
                ref_model.error_count++;
            end

            coverage.sample_config(2'b00, 1'b0, 2'b00);

            if (ref_model.error_count == 0)
                coverage.sample_error_phase(`COV_ERR_PASS);

            $display("[INFO] error_injection_test: finished, errors=%0d",
                     ref_model.error_count);
        end
    endtask

endclass

`endif