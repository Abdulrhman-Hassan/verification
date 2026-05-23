`ifndef CLK_DIV_CORNER_TEST_SV
`define CLK_DIV_CORNER_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class clk_div_corner_test;

    static task run(ref spi_ref_model ref_model,
                    ref spi_coverage_col coverage);

        bit [15:0] divs [0:5];
        bit [31:0] tx_word;
        bit [31:0] miso_word;

        begin
            $display("[INFO] clk_div_corner_test: starting");

            test_utils::reset_dut(ref_model);

            divs[0] = 16'd0;
            divs[1] = 16'd1;
            divs[2] = 16'd2;
            divs[3] = 16'd3;
            divs[4] = 16'd16;
            divs[5] = 16'd1024;

            for (int i = 0; i < 6; i++) begin

                tx_word   = 32'h0000_0050 + i;
                miso_word = 32'h0000_00A0 + i;

                coverage.sample_config_full(
                    2'b00,     // mode 0
                    1'b0,      // MSB-first
                    2'b00,     // 8-bit
                    1'b0       // loopback off
                );

                coverage.sample_clk_div(divs[i]);
                coverage.sample_delay(8'd0);

                coverage.sample_transfer_scenario(
                    2'b00,         // mode
                    1'b0,          // lsb_first
                    2'b00,         // width
                    1'b0,          // loopback
                    divs[i],       // clk_div
                    8'd0,          // delay
                    4'h1,          // ss_en
                    4'h0,          // ss_val
                    4'b1110,       // expected SS_n after assert
                    1,             // tx_occ approximate
                    0,             // rx_occ approximate before transfer
                    1              // transfer_count
                );

                // ------------------------------------------------------------
                // Actual transfer
                // ------------------------------------------------------------
                test_utils::do_single_transfer(
                    ref_model,
                    coverage,
                    2'b00,          // mode 0
                    2'b00,          // 8-bit
                    1'b0,           // MSB-first
                    1'b0,           // loopback off
                    tx_word,
                    miso_word,
                    divs[i],
                    8'd0,
                    1'b0            
                );

                // ---------------------------------------------------------
                // Expected SCLK half-period = DIV + 1 PCLK cycles
                // ------------------------------------------------------------
                ref_model.check_sclk_half_period(divs[i] + 1);

                if (ref_model.error_count != 0) begin
                    $display("[INFO] clk_div_corner_test stopping after error at div=%0d", divs[i]);
                    return;
                end
            end

            $display("[INFO] clk_div_corner_test: finished, errors=%0d",
                     ref_model.error_count);
        end
    endtask

endclass

`endif