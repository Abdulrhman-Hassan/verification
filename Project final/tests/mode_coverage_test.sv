`ifndef MODE_COVERAGE_TEST_SV
`define MODE_COVERAGE_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class mode_coverage_test;

    static task run(ref spi_ref_model ref_model,
                    ref spi_coverage_col coverage);

        bit [31:0] tx;
        bit [31:0] miso;

        bit [1:0] mode_b;
        bit [1:0] width_b;
        bit       lsb_b;

        begin
            $display("[INFO] mode_coverage_test: starting");

            coverage.sample_sanity_phase(`COV_MODE_RESET);

            test_utils::reset_dut(ref_model);

            for (int mode_i = 0; mode_i < 4; mode_i++) begin
                for (int lsb_i = 0; lsb_i < 2; lsb_i++) begin
                    for (int width_i = 0; width_i < 3; width_i++) begin

                        mode_b  = mode_i[1:0];
                        width_b = width_i[1:0];
                        lsb_b   = lsb_i[0];

                        tx   = 32'h1357_9BDF ^
                               (32'(mode_i)  << 20) ^
                               (32'(lsb_i)   << 12) ^
                               (32'(width_i) << 4);

                        miso = 32'h2468_ACE0 ^
                               (32'(mode_i)  << 16) ^
                               (32'(lsb_i)   << 8)  ^
                               (32'(width_i));


                        coverage.sample_sanity_phase(`COV_MODE_CFG);

                        coverage.sample_config_full(
                            mode_b,
                            lsb_b,
                            width_b,
                            1'b0
                        );

                        coverage.sample_clk_div(16'd0);
                        coverage.sample_delay(8'd0);

                        test_utils::do_single_transfer(
                            ref_model,
                            coverage,
                            mode_b,
                            width_b,
                            lsb_b,
                            1'b0,
                            tx,
                            miso,
                            16'd0,
                            8'd0,
                            1'b0
                        );

                        coverage.sample_sanity_phase(`COV_MODE_TRANSFER);

                        if (ref_model.error_count != 0) begin
                            $display("[INFO] mode_coverage_test stopping after error");
                            return;
                        end
                    end
                end
            end

            coverage.sample_sanity_phase(`COV_MODE_PASS);

            $display("[INFO] mode_coverage_test: finished, errors=%0d",
                     ref_model.error_count);
        end
    endtask

endclass

`endif