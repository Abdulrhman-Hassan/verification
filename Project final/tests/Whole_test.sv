`ifndef Whole_test_sv
`define Whole_test_sv

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

`include "../tests/sanity_test.sv"
`include "../tests/randomized_sanity_test.sv"
`include "../tests/fifo_stress_test.sv"
`include "../tests/loopback_test.sv"
`include "../tests/reg_access_test.sv"
`include "../tests/w1c_race_test.sv"
`include "../tests/mode_coverage_test.sv"
`include "../tests/width_coverage_test.sv"
`include "../tests/interrupt_test.sv"
`include "../tests/clk_div_corner_test.sv"
`include "../tests/delay_transfer_test.sv"
`include "../tests/error_injection_test.sv"

class Whole_test;

    static int total_errors;
    static int total_scoreboard_errors;
    static int total_sva_errors;

    static task automatic reset_between_tests(ref spi_ref_model ref_model);
        begin
            // Put external BFM controls back to a clean/default state.
            tb_top.bfm_mode      = 2'b00;
            tb_top.bfm_width     = 2'b00;
            tb_top.bfm_lsb_first = 1'b0;
            tb_top.bfm_miso_word = 32'h0000_00A5;

            // Apply real hardware reset and reset reference model state.
            test_utils::reset_dut(ref_model);

            // A few extra cycles to let bound assertions and BFMs settle.
            repeat (5) @(posedge tb_top.PCLK);
        end
    endtask


    static task automatic run_one(
        ref spi_ref_model     ref_model,
        ref spi_coverage_col  coverage,
        input string          name
    );
        int before_scoreboard_errors;
        int after_scoreboard_errors;
        int sub_scoreboard_errors;

        int before_sva_errors;
        int after_sva_errors;
        int sub_sva_errors;

        int sub_total_errors;

        begin
            $display("");
            $display("============================================================");
            $display("[ALL_TESTS] Starting subtest: %s", name);
            $display("============================================================");

            reset_between_tests(ref_model);

            // Each subtest starts with local scoreboard errors cleared.
            // SVA errors are not cleared globally; instead we take a before/after delta.
            ref_model.error_count = 0;

            before_scoreboard_errors = ref_model.error_count;
            before_sva_errors        = tb_top.sva_error_count;

            if (name == "sanity_test") begin
                sanity_test::run(ref_model, coverage);
            end
            else if (name == "randomized_sanity_test") begin
                randomized_sanity_test::run(ref_model, coverage);
            end
            else if (name == "fifo_stress_test") begin
                fifo_stress_test::run(ref_model, coverage);
            end
            else if (name == "loopback_test") begin
                loopback_test::run(ref_model, coverage);
            end
            else if (name == "reg_access_test") begin
                reg_access_test::run(ref_model, coverage);
            end
            else if (name == "mode_coverage_test") begin
                mode_coverage_test::run(ref_model, coverage);
            end
            else if (name == "width_coverage_test") begin
                width_coverage_test::run(ref_model, coverage);
            end
            else if (name == "interrupt_test") begin
                interrupt_test::run(ref_model, coverage);
            end
            else if (name == "clk_div_corner_test") begin
                clk_div_corner_test::run(ref_model, coverage);
            end
            else if (name == "delay_transfer_test") begin
                delay_transfer_test::run(ref_model, coverage);
            end
            else if (name == "error_injection_test") begin
                error_injection_test::run(ref_model, coverage);
            end
            else if (name == "w1c_race_test") begin
                w1c_race_test::run(ref_model, coverage);
            end
            else begin
                $display("[SCOREBOARD_ERROR] all_tests unknown subtest %s", name);
                ref_model.error_count++;
            end

            after_scoreboard_errors = ref_model.error_count;
            after_sva_errors        = tb_top.sva_error_count;

            sub_scoreboard_errors = after_scoreboard_errors - before_scoreboard_errors;
            sub_sva_errors        = after_sva_errors - before_sva_errors;
            sub_total_errors      = sub_scoreboard_errors + sub_sva_errors;

            if (sub_total_errors == 0) begin
                $display("[TEST_PASSED] %s", name);
            end
            else begin
                $display("[TEST_FAILED] %s errors=%0d scoreboard=%0d sva=%0d",
                         name,
                         sub_total_errors,
                         sub_scoreboard_errors,
                         sub_sva_errors);
            end

            total_errors            += sub_total_errors;
            total_scoreboard_errors += sub_scoreboard_errors;
            total_sva_errors        += sub_sva_errors;

            // Cleanup after subtest too, so next one starts clean even if this one failed.
            reset_between_tests(ref_model);
        end
    endtask


    static task run(ref spi_ref_model     ref_model,
                    ref spi_coverage_col  coverage);

        begin
            $display("[INFO] Whole_test: starting full single-simulation regression");

            total_errors = 0;
            total_scoreboard_errors = 0;
            total_sva_errors = 0;

            // Keep quick / basic tests first.
            run_one(ref_model, coverage, "sanity_test");
            run_one(ref_model, coverage, "reg_access_test");

            // Functional directed tests.
            run_one(ref_model, coverage, "loopback_test");
            run_one(ref_model, coverage, "mode_coverage_test");
            run_one(ref_model, coverage, "width_coverage_test");
            run_one(ref_model, coverage, "clk_div_corner_test");
            run_one(ref_model, coverage, "delay_transfer_test");

            // FIFO / interrupt / error tests.
            run_one(ref_model, coverage, "fifo_stress_test");
            run_one(ref_model, coverage, "interrupt_test");
            run_one(ref_model, coverage, "error_injection_test");

            // Random and race tests near the end because they are heavier.
            run_one(ref_model, coverage, "randomized_sanity_test");
            run_one(ref_model, coverage, "w1c_race_test");

            // Keep ref_model.error_count as scoreboard-only here.
            // tb_top adds tb_top.sva_error_count in the final PASS/FAIL line.
            ref_model.error_count = total_scoreboard_errors;

            $display("");
            $display("============================================================");
            $display("[ALL_TESTS] Finished all tests, total_errors=%0d scoreboard=%0d sva=%0d",
                     total_errors,
                     total_scoreboard_errors,
                     total_sva_errors);
            $display("============================================================");
        end
    endtask

endclass

`endif