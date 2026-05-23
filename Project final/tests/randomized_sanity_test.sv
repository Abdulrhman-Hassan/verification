// =============================================================================
// randomized_sanity_test.sv  (SV-only)
// -----------------------------------------------------------------------------
// Constrained-random sanity test with deterministic coverage fill.
//
// This version guarantees coverage for:
//   - all 4 modes
//   - all 3 widths
//   - MSB-first and LSB-first
//   - loopback off and loopback on
//
// So it covers:
//   4 x 3 x 2 x 2 = 48 config cross bins
// =============================================================================

`ifndef RANDOMIZED_SANITY_TEST_SV
`define RANDOMIZED_SANITY_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class randomized_sanity_test;

    static task automatic run_one_transfer(
        ref spi_ref_model     ref_model,
        ref spi_coverage_col  coverage,
        input bit [1:0]       mode,
        input bit [1:0]       width,
        input bit             lsb_first,
        input bit             loopback,
        input bit [31:0]      tx_word,
        input bit [31:0]      miso_word,
        input bit [15:0]      clk_div,
        input bit [7:0]       delay_cfg
    );
        begin
            coverage.sample_sanity_phase(`COV_RAND_CFG_BFM);

            coverage.sample_config_full(
                mode,
                lsb_first,
                width,
                loopback
            );

            coverage.sample_clk_div(clk_div);
            coverage.sample_delay(delay_cfg);

            coverage.sample_sanity_phase(`COV_RAND_CFG_REGS);

            coverage.sample_sanity_phase(`COV_RAND_SS_ASSERT);
            coverage.sample_sanity_phase(`COV_RAND_TX_WRITE);

            test_utils::do_single_transfer(
                ref_model,
                coverage,
                mode,
                width,
                lsb_first,
                loopback,
                tx_word,
                miso_word,
                clk_div,
                delay_cfg,
                1'b1
            );

            coverage.sample_sanity_phase(`COV_RAND_WAIT_BUSY);
            coverage.sample_sanity_phase(`COV_RAND_PREDICT);
            coverage.sample_sanity_phase(`COV_RAND_RX_READ);
            coverage.sample_sanity_phase(`COV_RAND_INT_CHECK);
            coverage.sample_sanity_phase(`COV_RAND_SS_CLEANUP);
        end
    endtask


    static task run(ref spi_ref_model     ref_model,
                    ref spi_coverage_col  coverage);

        spi_txn   t;
        bit [31:0] miso_word;
        bit [31:0] tx_word;
        int        seed;
        int        random_count;

        $display("[INFO] randomized_sanity_test: starting");

        coverage.sample_sanity_phase(`COV_RAND_RESET);

        test_utils::reset_dut(ref_model);

        // ---------------------------------------------------------------------
        // 1: deterministic coverage fill.
        // ---------------------------------------------------------------------
        for (int mode_i = 0; mode_i < 4; mode_i++) begin
            for (int width_i = 0; width_i < 3; width_i++) begin
                for (int lsb_i = 0; lsb_i < 2; lsb_i++) begin
                    for (int loop_i = 0; loop_i < 2; loop_i++) begin

                        tx_word =
                            32'hA500_0000 ^
                            (32'(mode_i)  << 20) ^
                            (32'(width_i) << 12) ^
                            (32'(lsb_i)   << 8)  ^
                            (32'(loop_i)  << 4)  ^
                            32'h0000_005A;

                        miso_word =
                            32'h5A00_0000 ^
                            (32'(mode_i)  << 20) ^
                            (32'(width_i) << 12) ^
                            (32'(lsb_i)   << 8)  ^
                            (32'(loop_i)  << 4)  ^
                            32'h0000_00A5;


                        run_one_transfer(
                            ref_model,
                            coverage,
                            mode_i[1:0],
                            width_i[1:0],
                            lsb_i[0],
                            loop_i[0],
                            tx_word,
                            miso_word,
                            16'd0,
                            8'd0
                        );

                        if (ref_model.error_count != 0) begin
                            $display("[INFO] randomized_sanity_test stopping after deterministic error");
                            return;
                        end
                    end
                end
            end
        end

        // ---------------------------------------------------------------------
        // 2: extra randomized traffic.
        // ---------------------------------------------------------------------
        t = new();

        if ($value$plusargs("SEED=%d", seed)) begin
            t.srandom(seed);
        end
        else begin
            seed = 32'h1234_5678;
            t.srandom(seed);
        end

        random_count = 52;

        repeat (random_count) begin

            if (!t.randomize() with {
                    width     inside {2'b00, 2'b01, 2'b10};
                    mode      inside {2'b00, 2'b01, 2'b10, 2'b11};
                    clk_div   inside {[16'd0:16'd8]};
                    delay_cfg inside {[8'd0:8'd2]};
                }) begin
                //$display("[SCOREBOARD_ERROR] randomized_sanity_test randomization failed");
                ref_model.error_count++;
                return;
            end

            miso_word = $urandom();



            run_one_transfer(
                ref_model,
                coverage,
                t.mode,
                t.width,
                t.lsb_first,
                t.loopback,
                t.tx_data,
                miso_word,
                t.clk_div,
                t.delay_cfg
            );

            if (ref_model.error_count != 0) begin
                $display("[INFO] randomized_sanity_test stopping after random error");
                return;
            end
        end

        coverage.sample_sanity_phase(`COV_RAND_PASS);

        $display("[INFO] randomized_sanity_test: finished, errors=%0d",
                 ref_model.error_count);
    endtask

endclass

`endif 