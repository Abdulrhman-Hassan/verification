`ifndef LOOPBACK_TEST_SV
`define LOOPBACK_TEST_SV

`include "../env/ref_model.sv"
`include "../env/coverage.sv"
`include "../sequences/stim_lib.sv"
`include "../tests/test_utils.sv"

class loopback_test;
    static task run(ref spi_ref_model ref_model,
                    ref spi_coverage_col coverage);
        begin
            $display("[INFO] loopback_test: starting");
            test_utils::reset_dut(ref_model);

            // External MISO is intentionally nonsense; loopback should ignore it.
            test_utils::do_single_transfer(ref_model, coverage, 2'b00, 2'b00, 1'b0, 1'b1,
                                           32'h0000_00C3, 32'h0000_003C, 16'd0, 8'd0, 1'b0);
            test_utils::do_single_transfer(ref_model, coverage, 2'b01, 2'b01, 1'b0, 1'b1,
                                           32'h0000_BEEF, 32'h0000_1111, 16'd0, 8'd0, 1'b0);
            test_utils::do_single_transfer(ref_model, coverage, 2'b10, 2'b10, 1'b1, 1'b1,
                                           32'h89AB_CDEF, 32'h7654_3210, 16'd0, 8'd0, 1'b0);

            $display("[INFO] loopback_test: finished, errors=%0d", ref_model.error_count);
        end
    endtask
endclass

`endif