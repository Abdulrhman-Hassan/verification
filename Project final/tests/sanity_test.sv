// =============================================================================
// sanity_test.sv  (SV-only)
// -----------------------------------------------------------------------------
// Directed test: mode-0, MSB-first, 8-bit transfer, external MISO.
// Uses test_utils.sv helpers.
// =============================================================================

`ifndef SANITY_TEST_SV
`define SANITY_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class sanity_test;

    static task run(ref spi_ref_model     ref_model,
                    ref spi_coverage_col  coverage);

        bit [1:0]  mode;
        bit [1:0]  width;
        bit        lsb_first;
        bit        loopback;
        bit [31:0] tx_word;
        bit [31:0] miso_word;

        $display("[INFO] sanity_test: starting");

        coverage.sample_sanity_phase(`COV_SAN_RESET);

        // Start from clean DUT/reference state
        test_utils::reset_dut(ref_model);

        mode      = 2'b00;
        width     = 2'b00;
        lsb_first = 1'b0;
        loopback  = 1'b0;
        tx_word   = 32'h0000_005A;
        miso_word = 32'h0000_00A5;

        coverage.sample_sanity_phase(`COV_SAN_CFG_BFM);
        coverage.sample_config_full(mode, lsb_first, width, loopback);
        coverage.sample_clk_div(16'h0000);
        coverage.sample_delay(8'h00);

        coverage.sample_sanity_phase(`COV_SAN_CFG_REGS);

        // ------------------------------------------------------------
        // do only one check
        // ------------------------------------------------------------
        test_utils::do_single_transfer(
            ref_model,
            coverage,
            mode,
            width,
            lsb_first,
            loopback,
            tx_word,
            miso_word,
            16'h0000,
            8'h00,
            1'b1
        );

        coverage.sample_sanity_phase(`COV_SAN_PASS);

        $display("[INFO] sanity_test: finished, errors=%0d",
                 ref_model.error_count);
    endtask

endclass

`endif // SANITY_TEST_SV