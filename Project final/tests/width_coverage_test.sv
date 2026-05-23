`ifndef WIDTH_COVERAGE_TEST_SV
`define WIDTH_COVERAGE_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class width_coverage_test;

    static task automatic run_one(
        ref spi_ref_model     ref_model,
        ref spi_coverage_col  coverage,
        input bit [1:0]       mode,
        input bit [1:0]       width,
        input bit             lsb_first,
        input bit [31:0]      tx_word,
        input bit [31:0]      miso_word
    );
        begin
            coverage.sample_sanity_phase(`COV_WIDTH_TRANSFER);

            coverage.sample_config_full(
                mode,
                lsb_first,
                width,
                1'b0
            );

            coverage.sample_clk_div(16'd0);
            coverage.sample_delay(8'd0);

            test_utils::do_single_transfer(
                ref_model,
                coverage,
                mode,
                width,
                lsb_first,
                1'b0,
                tx_word,
                miso_word,
                16'd0,
                8'd0,
                1'b0
            );
        end
    endtask


    static task run(ref spi_ref_model ref_model,
                    ref spi_coverage_col coverage);

        begin
            $display("[INFO] width_coverage_test: starting");

            coverage.sample_sanity_phase(`COV_WIDTH_RESET);

            test_utils::reset_dut(ref_model);

            coverage.sample_sanity_phase(`COV_WIDTH_CFG);

            run_one(
                ref_model,
                coverage,
                2'b00,
                2'b00,
                1'b0,
                32'hFFFF_FFA5,
                32'hFFFF_005A
            );

            if (ref_model.error_count != 0)
                return;

            run_one(
                ref_model,
                coverage,
                2'b01,
                2'b01,
                1'b0,
                32'hFFFF_BEEF,
                32'h1234_CAFE
            );

            if (ref_model.error_count != 0)
                return;

            run_one(
                ref_model,
                coverage,
                2'b10,
                2'b10,
                1'b0,
                32'hDEAD_BEEF,
                32'h1020_3040
            );

            if (ref_model.error_count != 0)
                return;

            run_one(
                ref_model,
                coverage,
                2'b00,
                2'b00,
                1'b1,
                32'h0000_0081,
                32'h0000_0042
            );

            if (ref_model.error_count != 0)
                return;

            run_one(
                ref_model,
                coverage,
                2'b01,
                2'b01,
                1'b1,
                32'h0000_8001,
                32'h0000_A55A
            );

            if (ref_model.error_count != 0)
                return;

            run_one(
                ref_model,
                coverage,
                2'b11,
                2'b10,
                1'b1,
                32'h8000_0001,
                32'h5A5A_A5A5
            );

            if (ref_model.error_count == 0)
                coverage.sample_sanity_phase(`COV_WIDTH_PASS);

            $display("[INFO] width_coverage_test: finished, errors=%0d",
                     ref_model.error_count);
        end
    endtask

endclass

`endif