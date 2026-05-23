// =============================================================================
// tb_top.sv  (SV-only starter scaffold)
// -----------------------------------------------------------------------------
// Plain-SV top-level module. Instantiates the DUT wrapper, the APB master BFM,
// the SPI slave BFM, the scoreboard/coverage collectors, and selects the test
// via +TESTNAME=<name> (or +UVM_TESTNAME=<name> as a fallback so the same
// Makefile works for SV-only and UVM flows).
//
// Contract with the grader:
//   * Every test MUST end with exactly one "[TEST_PASSED] <name>" or
//     "[TEST_FAILED] <name> errors=<n>" line.
// =============================================================================

`timescale 1ns/1ps

`include "env/ref_model.sv"
`include "env/coverage.sv"
`include "sequences/stim_lib.sv"
`include "tests/test_utils.sv"
`include "tests/sanity_test.sv"
`include "tests/randomized_sanity_test.sv"
`include "tests/fifo_stress_test.sv"
`include "tests/loopback_test.sv"
`include "tests/reg_access_test.sv"
`include "tests/w1c_race_test.sv"
`include "tests/mode_coverage_test.sv"
`include "tests/width_coverage_test.sv"
`include "tests/interrupt_test.sv"
`include "tests/clk_div_corner_test.sv"
`include "tests/delay_transfer_test.sv"
`include "tests/error_injection_test.sv"
`include "tests/Whole_test.sv"


module tb_top;

    bit PCLK = 0;
    always #5 PCLK = ~PCLK;   // 100 MHz
    bit PRESETn;
    int sva_error_count = 0;
    // ----------------- Interfaces -------------------------------------------
    apb_if apb (.pclk(PCLK), .presetn(PRESETn));
    spi_if spi (.pclk(PCLK));

    // ------------------------------------------------------------------------
    // Local configuration signals used by the SPI slave BFM.
    //
    // IMPORTANT:
    // Tests must keep these signals in sync with the CTRL register writes.
    //
    // CTRL bits:
    //   CTRL[7:6] = WIDTH
    //   CTRL[4]   = LSB_FIRST
    //   CTRL[3:2] = MODE
    //
    // Width encoding:
    //   2'b00 = 8-bit
    //   2'b01 = 16-bit
    //   2'b10 = 32-bit
    // ------------------------------------------------------------------------
    logic [1:0]  bfm_mode      = 2'b00;        // {CPOL, CPHA}
    logic [1:0]  bfm_width     = 2'b00;        // 00=8, 01=16, 10=32
    logic        bfm_lsb_first = 1'b0;         // 0=MSB-first, 1=LSB-first
    logic [31:0] bfm_miso_word = 32'h0000_00A5;

    // ----------------- DUT wrapper -----------------------------------------
    dut_wrapper u_wrap (
        .apb(apb),
        .spi(spi)
    );

    // ----------------- BFMs -------------------------------------------------
    apb_master_bfm u_apb_bfm (
        .apb(apb.master)
    );

    spi_slave_bfm u_spi_bfm (
        .spi       (spi),
        .mode      (bfm_mode),
        .width     (bfm_width),
        .lsb_first (bfm_lsb_first),
        .miso_word (bfm_miso_word)
    );

    // ----------------- Predictor / Scoreboard / Coverage --------------------
    spi_ref_model    u_ref = new();
    spi_coverage_col u_cov = new();

    // ----------------- SVA bind ---------------------------------------------
    // Bind by *instance path* relative to tb_top: u_wrap is the dut_wrapper
    // instance, u_dut is the spi_master instance inside it, u_regfile is the
    // apb_regfile instance inside spi_master.
    bind u_wrap.u_dut.u_regfile spi_sva u_sva (
        .PCLK          (PCLK),
        .PRESETn       (PRESETn),

        .PSEL          (apb.psel),
        .PENABLE       (apb.penable),
        .PWRITE        (apb.pwrite),
        .PADDR         (apb.paddr),
        .PWDATA        (apb.pwdata),
        .PRDATA        (apb.prdata),
        .PREADY        (apb.pready),
        .PSLVERR       (apb.pslverr),

        .ctrl_en       (u_wrap.u_dut.u_regfile.ctrl_en),
        .ctrl_mstr     (u_wrap.u_dut.u_regfile.ctrl_mstr),
        .ctrl_mode     (u_wrap.u_dut.u_regfile.ctrl_mode),
        .ctrl_lsb_first(u_wrap.u_dut.u_regfile.ctrl_lsb_first),
        .ctrl_loopback (u_wrap.u_dut.u_regfile.ctrl_loopback),
        .ctrl_width    (u_wrap.u_dut.u_regfile.ctrl_width),
        .clk_div       (u_wrap.u_dut.u_regfile.clk_div),
        .delay_cfg     (u_wrap.u_dut.u_regfile.delay_cfg),
        .ss_ctrl       (u_wrap.u_dut.u_regfile.ss_ctrl_word[7:0]),
        .SS_n          (u_wrap.u_dut.u_regfile.SS_n),
        .apb_access    (u_wrap.u_dut.u_regfile.apb_access),
        .tx_count       (u_wrap.u_dut.u_regfile.tx_count),
        .rx_count       (u_wrap.u_dut.u_regfile.rx_count),
        .rx_push_valid  (u_wrap.u_dut.u_regfile.rx_push_valid),
        .tx_push_dropped  (u_wrap.u_dut.u_regfile.tx_push_dropped),
        .tx_push_accepted (u_wrap.u_dut.u_regfile.tx_push_accepted),
        .rx_rp          (u_wrap.u_dut.u_regfile.rx_rp),
        .rx_wp          (u_wrap.u_dut.u_regfile.rx_wp),
        .tx_rp          (u_wrap.u_dut.u_regfile.tx_rp),
        .tx_wp          (u_wrap.u_dut.u_regfile.tx_wp),
        .tx_pop          (u_wrap.u_dut.u_regfile.tx_pop),
        .transfer_done_pulse(u_wrap.u_dut.u_regfile.transfer_done_pulse),
        .status        (u_wrap.u_dut.u_regfile.status_word),
        .int_en        (u_wrap.u_dut.u_regfile.int_en),
        .int_stat      (u_wrap.u_dut.u_regfile.int_stat),
        .IRQ           (u_wrap.u_dut.u_regfile.IRQ)
    );

    bind u_wrap.u_dut.u_core spi_core_sva u_core_sva (
    .PCLK(PCLK),
    .PRESETn(PRESETn),

    .cfg_en(u_wrap.u_dut.u_core.cfg_en),
    .cfg_mstr(u_wrap.u_dut.u_core.cfg_mstr),
    .cfg_mode(u_wrap.u_dut.u_core.cfg_mode),
    .cfg_lsb_first(u_wrap.u_dut.u_core.cfg_lsb_first),
    .cfg_loopback(u_wrap.u_dut.u_core.cfg_loopback),
    .cfg_width(u_wrap.u_dut.u_core.cfg_width),
    .cfg_clk_div(u_wrap.u_dut.u_core.cfg_clk_div),
    .cfg_delay(u_wrap.u_dut.u_core.cfg_delay),

    .ss_n_drive(u_wrap.u_dut.u_core.ss_n_drive),

    .tx_word(u_wrap.u_dut.u_core.tx_word),
    .tx_empty(u_wrap.u_dut.u_core.tx_empty),
    .tx_pop(u_wrap.u_dut.u_core.tx_pop),

    .rx_push_valid(u_wrap.u_dut.u_core.rx_push_valid),
    .rx_push_data(u_wrap.u_dut.u_core.rx_push_data),

    .busy(u_wrap.u_dut.u_core.busy),
    .transfer_done_pulse(u_wrap.u_dut.u_core.transfer_done_pulse),

    .SCLK(spi.sclk),
    .MOSI(spi.mosi),
    .MISO(spi.miso),

    .state(u_wrap.u_dut.u_core.state),
    .xfer_mode(u_wrap.u_dut.u_core.xfer_mode),
    .xfer_lsb_first(u_wrap.u_dut.u_core.xfer_lsb_first),
    .xfer_width(u_wrap.u_dut.u_core.xfer_width),
    .xfer_div(u_wrap.u_dut.u_core.xfer_div),
    .sh_tx(u_wrap.u_dut.u_core.sh_tx),
    .sh_rx(u_wrap.u_dut.u_core.sh_rx),
    .bit_cnt(u_wrap.u_dut.u_core.bit_cnt),
    .sclk_cnt(u_wrap.u_dut.u_core.sclk_cnt),
    .gap_cnt(u_wrap.u_dut.u_core.gap_cnt),
    .sclk_phase(u_wrap.u_dut.u_core.sclk_phase),
    .half_period_dut(u_wrap.u_dut.u_core.half_period)
);
    // ----------------- Test dispatch ----------------------------------------
    string testname;

    initial begin
        PRESETn = 0;
        #50;
        PRESETn = 1;

        if (!$value$plusargs("TESTNAME=%s", testname) &&
            !$value$plusargs("UVM_TESTNAME=%s", testname))
            testname = "w1c_race_test";

        $display("[INFO] Starting test: %s", testname);

        case (testname)

            "sanity_test"               : sanity_test::run(u_ref, u_cov);
            "randomized_sanity_test"    : randomized_sanity_test::run(u_ref, u_cov);
            "fifo_stress_test"          : fifo_stress_test::run(u_ref, u_cov);
            "loopback_test"             : loopback_test::run(u_ref, u_cov);
            "reg_access_test"           : reg_access_test::run(u_ref, u_cov);
            "mode_coverage_test"        : mode_coverage_test::run(u_ref, u_cov);
            "width_coverage_test"       : width_coverage_test::run(u_ref, u_cov);
            "interrupt_test"            : interrupt_test::run(u_ref, u_cov);
            "clk_div_corner_test"       : clk_div_corner_test::run(u_ref, u_cov);
            "delay_transfer_test"       : delay_transfer_test::run(u_ref, u_cov);
            "error_injection_test"      : error_injection_test::run(u_ref, u_cov);
            "w1c_race_test"             : w1c_race_test::run(u_ref, u_cov);
            "Whole_test"                : Whole_test::run(u_ref, u_cov);

            default : begin
                $display("[TEST_FAILED] %s errors=1  (unknown test name)", testname);
                $finish;
            end
        endcase
        // Single PASS/FAIL line for the dispatcher.
        if ((u_ref.error_count + sva_error_count) == 0)
            $display("[TEST_PASSED] %s", testname);
        else
            $display("[TEST_FAILED] %s errors=%0d scoreboard=%0d sva=%0d",
                     testname,
                     u_ref.error_count + sva_error_count,
                     u_ref.error_count,
                     sva_error_count);

        $finish;
    end
    // ----------------- Safety timeout ---------------------------------------
    initial begin
        #10_000_000;  // 10 ms simulation timeout
        $display("[TEST_FAILED] %s errors=1  (timeout)", testname);
        $finish;
    end
    
endmodule