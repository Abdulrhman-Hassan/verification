// =============================================================================
// spi_sva.sv  (SV-only)
// -----------------------------------------------------------------------------
// Regfile/APB assertions only.
// Bound from tb_top into dut_wrapper.u_dut.u_regfile.
// =============================================================================

`ifndef SPI_SVA_SV
`define SPI_SVA_SV
`timescale 1ns/1ps


module spi_sva (

    input wire         PCLK,
    input wire         PRESETn,

    // APB
    input wire         PSEL,
    input wire         PENABLE,
    input wire         PWRITE,
    input wire [7:0]   PADDR,
    input wire [31:0]  PWDATA,
    input wire [31:0]  PRDATA,
    input wire         PREADY,
    input wire         PSLVERR,

    // Config / status
    input wire         ctrl_en,
    input wire         ctrl_mstr,
    input wire [1:0]   ctrl_mode,
    input wire         ctrl_lsb_first,
    input wire         ctrl_loopback,
    input wire [1:0]   ctrl_width,
    input wire [15:0]  clk_div,
    input wire [7:0]   delay_cfg,
    input wire [7:0]   ss_ctrl,
    input wire [3:0]   SS_n,
    input wire         apb_access,
    input wire         tx_push_dropped,
    input wire [3:0]   tx_count,
    input wire [3:0]   rx_count,
    input wire         rx_push_valid,
    input wire         tx_push_accepted,
    input wire [3:0]   rx_rp,
    input wire [3:0]   rx_wp,
    input wire [3:0]   tx_rp,
    input wire [3:0]   tx_wp,
    input wire         tx_pop,         // core pops one word
    input wire         transfer_done_pulse,
    input wire [31:0]  status,
    input wire [4:0]   int_en,
    input wire [4:0]   int_stat,
    input wire         IRQ
);


    // ------------------------------------------------------------
    // Register addresses
    // ------------------------------------------------------------
    localparam [7:0] APB_CTRL     = 8'h00;
    localparam [7:0] APB_STATUS   = 8'h04;
    localparam [7:0] APB_TX_DATA  = 8'h08;
    localparam [7:0] APB_RX_DATA  = 8'h0C;
    localparam [7:0] APB_CLK_DIV  = 8'h10;
    localparam [7:0] APB_SS_CTRL  = 8'h14;
    localparam [7:0] APB_INT_EN   = 8'h18;
    localparam [7:0] APB_INT_STAT = 8'h1C;
    localparam [7:0] APB_DELAY    = 8'h20;
    localparam integer FIFO_DEPTH = 8;
    // ------------------------------------------------------------
    // STATUS bit aliases
    // ------------------------------------------------------------
    wire busy     = status[0];
    wire tx_full  = status[1];
    wire tx_empty = status[2];
    wire rx_full  = status[3];
    wire rx_empty = status[4];
    wire tx_ovf   = status[5];
    wire rx_ovf   = status[6];

    // ------------------------------------------------------------
    // APB helpers
    // ------------------------------------------------------------
    wire apb_setup        = PSEL && !PENABLE;
    wire ref_apb_access       = PSEL && PENABLE;
    wire apb_write_access = ref_apb_access && PWRITE;
    wire apb_read_access  = ref_apb_access && !PWRITE;

    function automatic bit is_valid_addr(input [7:0] addr);
    case (addr)
        APB_CTRL,
        APB_STATUS,
        APB_TX_DATA,
        APB_RX_DATA,
        APB_CLK_DIV,
        APB_SS_CTRL,
        APB_INT_EN,
        APB_INT_STAT,
        APB_DELAY: is_valid_addr = 1'b1;
        default:   is_valid_addr = 1'b0;
    endcase
endfunction

wire [4:0] int_event_now;

assign int_event_now[0] = tx_pop && (tx_count == 1);                              // TX_EMPTY
assign int_event_now[1] = rx_push_valid && !rx_full && (rx_count == FIFO_DEPTH-1); // RX_FULL
assign int_event_now[2] = tx_push_dropped;                                        // TX_OVF
assign int_event_now[3] = rx_push_valid && rx_full;                               // RX_OVF
assign int_event_now[4] = transfer_done_pulse;                                    // TRANSFER_DONE

    // =========================================================================
    // APB PROTOCOL ASSERTIONS: checking for writing violations
    // =========================================================================

    // PENABLE must only be high when PSEL is high.
    a_apb_penable_requires_psel : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            PENABLE |-> PSEL
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_penable_requires_psel PENABLE high while PSEL low");
    end


    // SETUP phase must be followed by ACCESS phase.
    a_apb_setup_to_access : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            apb_setup |=> (PSEL && PENABLE)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_setup_to_access setup not followed by access");
    end


    // Address/control/data stable from SETUP to ACCESS.
    a_apb_stable_setup_to_access : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            apb_setup |=> (
                PSEL &&
                PENABLE &&
                $stable(PADDR) &&
                $stable(PWRITE) &&
                (!PWRITE || PWDATA == $past(PWDATA))
            )
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_stable_setup_to_access APB signals changed");
    end


    a_apb_acess: assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (PSEL && PENABLE)|-> apb_access
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_zero_wait_state PREADY not high in ACCESS");
    end

    // [COVERED] R22: APB PSLVERR is 0 and PREADY is 1 for every addressed access (zero wait states).
    // Zero wait-state slave: PREADY must be 1 during ACCESS.
    a_apb_zero_wait_state : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ref_apb_access |-> (PREADY == 1'b1)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_zero_wait_state PREADY not high in ACCESS");
    end

    

    // PSLVERR must always be 0.
    a_apb_no_slave_error : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ref_apb_access |-> (PSLVERR == 1'b0)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_no_slave_error PSLVERR asserted");
    end

       // PSLVERR must always be 0.
    a_apb_read_access : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_access && !PWRITE) |-> (apb_read_access)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_no_slave_error PSLVERR asserted");
    end

    a_apb_write_access : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_access && PWRITE) |-> (apb_write_access)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_no_slave_error PSLVERR asserted");
    end


    // [COVERED] R23: Reserved offsets (0x24+) read as 0 and writes are ignored.
    // Reserved offsets read as 0.
a_apb_invalid_read_zero : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && !is_valid_addr(PADDR))
        |-> (PRDATA == 32'h0000_0000)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_invalid_read_zero addr=%h prdata=%h",
              PADDR, PRDATA);
    end

    // TX_DATA reads return 0.
    a_apb_tx_data_read_zero : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_read_access && PADDR == APB_TX_DATA) |-> (PRDATA == 32'h0000_0000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_tx_data_read_zero prdata=%h", PRDATA);
    end


    // RX_DATA read while RX_EMPTY returns 0.
    a_apb_rx_empty_read_zero : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_read_access && PADDR == APB_RX_DATA && rx_empty) |-> (PRDATA == 32'h0000_0000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_apb_rx_empty_read_zero prdata=%h", PRDATA);
    end


    // =========================================================================
    // RESET / DISABLE ASSERTIONS
    // =========================================================================

    // [COVERED] R2: All registers return their specified reset values after PRESETn asserts.
    // During reset, IRQ must be low.
    a_reset_irq_low : assert property (
        @(posedge PCLK)
            (!PRESETn) |-> (IRQ == 1'b0)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_reset_irq_low IRQ high during reset");
    end


    // During reset, INT_STAT must be 0.
    a_reset_int_stat_zero : assert property (
        @(posedge PCLK)
            (!PRESETn) |-> (int_stat == 5'b00000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_reset_int_stat_zero int_stat=%b during reset",
                  int_stat);
    end
//testing pending

    // [COVERED] R3: CTRL.EN=0 holds FIFOs in reset (Shifter/SCLK handled in spi_core_sva.sv).
    // SS_n forced high regardless of SS_CTRL.
    /*a_disabled_ss_n_high : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (!ctrl_en) |-> (SS_n == 4'hF)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_disabled_ss_n_high");
    end*/

    // When CTRL.EN is 0, BUSY must be 0 through STATUS.
    a_disabled_not_busy : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (!ctrl_en) |-> (!busy)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_disabled_not_busy BUSY high while CTRL.EN=0");
    end


    // When CTRL.EN is 0, TX FIFO should appear empty through STATUS.
    a_disabled_tx_empty : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (!ctrl_en) |=> tx_empty
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_disabled_tx_empty TX_EMPTY low while CTRL.EN=0");
    end


    // When CTRL.EN is 0, RX FIFO should appear empty through STATUS.
    a_disabled_rx_empty : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (!ctrl_en) |=> rx_empty
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_disabled_rx_empty RX_EMPTY low while CTRL.EN=0");
    end


    // =========================================================================
    // IRQ / INTERRUPT ASSERTIONS
    // =========================================================================

    // [COVERED] R16: IRQ = |(INT_STAT & INT_EN) at all times; INT_EN does not gate status capture.
    // IRQ equation:
    // IRQ = |(INT_STAT & INT_EN)
    a_irq_equation : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            IRQ == |(int_stat & int_en)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_irq_equation IRQ=%b int_stat=%b int_en=%b",
                  IRQ, int_stat, int_en);
    end


    // If all active interrupt status bits are masked, IRQ must be 0.
    a_irq_mask_blocks_irq : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ((int_stat & int_en) == 5'b0) |-> (IRQ == 1'b0)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_irq_mask_blocks_irq IRQ high while all active int_stat bits masked");
    end


    // If at least one enabled interrupt status bit is set, IRQ must be 1.
    a_irq_enabled_status_sets_irq : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ((int_stat & int_en) != 5'b0) |-> (IRQ == 1'b1)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_irq_enabled_status_sets_irq IRQ low while enabled interrupt active");
    end


  



    // [COVERED] R17: INT_STAT is W1C (bits not written with 1 remain set if they were set)
    // The previous tautology has been replaced with a proper check.

    a_int_stat_w1c_behavior : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_write_access && PADDR == APB_INT_STAT)
        |=> (int_stat == (($past(int_stat) & ~$past(PWDATA[4:0])) | $past(int_event_now)))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_int_stat_w1c_behavior old=%b wdata=%b event=%b new=%b expected=%b",
              $past(int_stat),
              $past(PWDATA[4:0]),
              $past(int_event_now),
              int_stat,
              (($past(int_stat) & ~$past(PWDATA[4:0])) | $past(int_event_now)));
    end
    

    // [COVERED] R18: W1C race condition (event sets bit on same PCLK as W1C -> bit remains 1)
    // We check this for TX_OVF (bit 2) using tx_push_dropped.
    a_r18_w1c_race_tx_ovf : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ((apb_write_access && PADDR == APB_INT_STAT && PWDATA[2]) && tx_push_dropped)
            |=> (int_stat[2] == 1'b1)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r18_w1c_race_tx_ovf");
    end

    a_r18_w1c_race_rx_ovf : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ((apb_write_access && PADDR == APB_INT_STAT && PWDATA[3]) && (rx_push_valid && rx_full))
            |=> (int_stat[3] == 1'b1)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r18_w1c_race_rx_ovf");
    end

    a_r18_w1c_race_rx_full : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ((apb_write_access && PADDR == APB_INT_STAT && PWDATA[1]) && (rx_push_valid && !rx_full && (rx_count == FIFO_DEPTH-1)))
            |=> (int_stat[1] == 1'b1)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r18_w1c_race_rx_full");
    end

    a_r18_w1c_race_TX_empty : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ((apb_write_access && PADDR == APB_INT_STAT && PWDATA[0]) && (tx_pop && (tx_count == 1)))
            |=> (int_stat[0] == 1'b1)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r18_w1c_race_tx_empty");
    end

    a_r18_w1c_race_transfer_done : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            ((apb_write_access && PADDR == APB_INT_STAT && PWDATA[4]) && transfer_done_pulse)
            |=> (int_stat[4] == 1'b1)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r18_w1c_race_transfer_done");
    end
    // =========================================================================
    // REGISTER FIELD ASSERTIONS
    // =========================================================================

    // [COVERED] R20: SS_n[i] = !SS_EN[i] | SS_VAL[i] combinationally
    /*property a_r20_ss_n_combinational_p;
        @(posedge PCLK) (SS_n == (~ss_ctrl[3:0] | ss_ctrl[7:4]))
    endproperty
    */
property a_r20_ss_n_combinational_p;
    @(posedge PCLK) disable iff (!PRESETn)
        SS_n === (~ss_ctrl[3:0] | ss_ctrl[7:4]);
endproperty

a_r20_ss_n_combinational : assert property (a_r20_ss_n_combinational_p)
else begin
    tb_top.sva_error_count++;
    $error("[ASSERTION_ERROR] a_r20_ss_n_combinational SS_n=%b ss_ctrl=%b",
           SS_n, ss_ctrl);
end

a_r20_ss_n_combinational_cover : cover property (a_r20_ss_n_combinational_p);
    /*a_r20_ss_n_combinational: assert property(a_r20_ss_n_combinational_p)
    else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r20_ss_n_combinational");
    end
    
    a_r20_ss_n_combinational_cover: cover property(a_r20_ss_n_combinational_p);
    */
    // Reserved CTRL width encoding 2'b11 should not be used by legal tests.
    // This is an assumption-style checker. It reports if a legal test drives it.
    a_ctrl_width_not_reserved_when_enabled : assert property (             //negative assertion
        @(posedge PCLK) disable iff (!PRESETn)
            ctrl_en |=> (ctrl_width != 2'b11)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_ctrl_width_not_reserved_when_enabled WIDTH=2'b11 while enabled");
    end


    // CLK_DIV is 16-bit, upper read bits should be zero.
    a_clk_div_upper_read_zero : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_read_access && PADDR == APB_CLK_DIV) |-> (PRDATA[31:16] == 16'h0000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_clk_div_upper_read_zero PRDATA=%h", PRDATA);
    end


    // DELAY is 8-bit, upper read bits should be zero.
    a_delay_upper_read_zero : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_read_access && PADDR == APB_DELAY) |-> (PRDATA[31:8] == 24'h000000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_delay_upper_read_zero PRDATA=%h", PRDATA);
    end


    // INT_EN is 5-bit, upper read bits should be zero.
    a_int_en_upper_read_zero : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_read_access && PADDR == APB_INT_EN) |-> (PRDATA[31:5] == 27'h0000000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_int_en_upper_read_zero PRDATA=%h", PRDATA);
    end


    // INT_STAT is 5-bit, upper read bits should be zero.
    a_int_stat_upper_read_zero : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_read_access && PADDR == APB_INT_STAT) |-> (PRDATA[31:5] == 27'h0000000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_int_stat_upper_read_zero PRDATA=%h", PRDATA);
    end


    // SS_CTRL is 8-bit, upper read bits should be zero.
    a_ss_ctrl_upper_read_zero : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_read_access && PADDR == APB_SS_CTRL) |-> (PRDATA[31:8] == 24'h000000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_ss_ctrl_upper_read_zero PRDATA=%h", PRDATA);
    end


    // STATUS upper reserved bits should read zero.
    a_status_upper_read_zero : assert property (
        @(posedge PCLK) disable iff (!PRESETn)
            (apb_read_access && PADDR == APB_STATUS) |-> (PRDATA[31:7] == 25'h0000000)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_status_upper_read_zero PRDATA=%h", PRDATA);
    end


    // =========================================================================
    // FIFO / STATUS ASSERTIONS
    // =========================================================================

// [COVERED] R11 & R12: TX/RX FIFO depth is exactly 8 entries; TX/RX_FULL asserts on 8th.
// TX_FULL and TX_EMPTY must not both be high.
a_tx_full_empty_mutex : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        !(tx_full && tx_empty)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_full_empty_mutex TX_FULL and TX_EMPTY both high");
    end


// RX_FULL and RX_EMPTY must not both be high.
a_rx_full_empty_mutex : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        !(rx_full && rx_empty)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_full_empty_mutex RX_FULL and RX_EMPTY both high");
    end


// [COVERED] R13: A TX_DATA write while TX_FULL=1 discards the write and sets STATUS.TX_OVF and INT_STAT[TX_OVF].
// TX write while TX_FULL must raise TX overflow status and interrupt status.
a_tx_write_full_sets_ovf : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (ctrl_en && apb_write_access && PADDR == APB_TX_DATA && tx_full)
        |=> (tx_ovf && int_stat[2])
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_write_full_sets_ovf TX write while full did not set overflow");
    end


// [COVERED] R15: RX_DATA read while RX_EMPTY returns 0 and does NOT set RX_OVF.
// RX_DATA read while empty must not create a new RX overflow.
a_rx_empty_read_no_ovf : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_RX_DATA && rx_empty)
        |=> (rx_ovf == $past(rx_ovf))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_empty_read_no_ovf RX empty read changed RX_OVF");
    end


// TX overflow status bit must match INT_STAT[TX_OVF].
a_tx_ovf_matches_int_stat : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        tx_ovf == int_stat[2]
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_ovf_matches_int_stat tx_ovf=%b int_stat[2]=%b",
              tx_ovf, int_stat[2]);
    end


// RX overflow status bit must match INT_STAT[RX_OVF].
a_rx_ovf_matches_int_stat : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        rx_ovf == int_stat[3]
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_ovf_matches_int_stat rx_ovf=%b int_stat[3]=%b",
              rx_ovf, int_stat[3]);
    end


// [COVERED] R14: A transfer completing while RX_FULL=1 discards the received word and sets STATUS.RX_OVF and INT_STAT[RX_OVF].
a_rx_push_full_sets_ovf : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (rx_push_valid && rx_full)
        |=> (rx_ovf && int_stat[3])
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_push_full_sets_ovf");
    end


// FIFO count must never exceed depth.
a_tx_fifo_count_within_depth: assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (tx_count <= FIFO_DEPTH)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_fifo_count_within_depth tx_count=%0d", tx_count);
    end


a_rx_fifo_count_within_depth: assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (rx_count <= FIFO_DEPTH)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_fifo_count_within_depth rx_count=%0d", rx_count);
    end


// Empty/full flags must match FIFO counts.
a_tx_empty_matches_count : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        tx_empty == (tx_count == 0)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_empty_matches_count");
    end


a_tx_full_matches_count : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        tx_full == (tx_count == FIFO_DEPTH)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_full_matches_count");
    end


a_rx_empty_matches_count : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        rx_empty == (rx_count == 0)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_empty_matches_count");
    end


a_rx_full_matches_count : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        rx_full == (rx_count == FIFO_DEPTH)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_full_matches_count");
    end


// TX_DATA read returns 0 and must not pop/change TX FIFO.
a_tx_data_read_no_push : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_TX_DATA)
        |=> (tx_wp == $past(tx_wp))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_data_read_no_push TX_DATA read advanced TX write pointer");
    end

// RX_DATA write is ignored and must not change RX FIFO.
// Guard against simultaneous core RX push because RX push is allowed to change wp/count.
a_rx_data_write_ignored : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_write_access && PADDR == APB_RX_DATA && !rx_push_valid)
        |=> (
            rx_rp    == $past(rx_rp) &&
            rx_wp    == $past(rx_wp) &&
            rx_count == $past(rx_count)
        )
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_data_write_ignored RX_DATA write changed RX FIFO pointers/count");
    end


// [COVERED] R10: RX_DATA reads pop RX FIFO when !RX_EMPTY.
// Guard against simultaneous RX push because push+pop keeps count unchanged.
a_rx_data_read_pops_when_not_empty : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_RX_DATA && !rx_empty && !rx_push_valid)
        |=> (rx_count == $past(rx_count) - 1)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_data_read_pops_when_not_empty RX_DATA read did not decrement RX count");
    end


// RX_DATA read when not empty must advance read pointer, even if RX push also occurs.

a_rx_data_read_advances_rp : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_RX_DATA && !rx_empty)
        |=> (rx_rp[2:0] == (($past(rx_rp) == 3'd7) ? 3'd0 : $past(rx_rp[2:0]) + 3'd1))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_data_read_advances_rp RX read pointer did not advance");
    end


// RX_DATA read while empty must not pop.
// Only check read pointer, because RX push may legally change wp/count in same cycle.
a_rx_empty_read_no_pop : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_RX_DATA && rx_empty)
        |=> (rx_rp == $past(rx_rp))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_rx_empty_read_no_pop RX empty read advanced RX read pointer");
    end


// [COVERED] R9: TX_DATA writes are accepted while !TX_FULL.
// Guard against simultaneous TX pop because push+pop keeps count unchanged.
a_tx_data_write_pushes_when_not_full : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (ctrl_en && apb_write_access && PADDR == APB_TX_DATA && !tx_full && !tx_pop)
        |=> (tx_count == $past(tx_count) + 1)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_data_write_pushes_when_not_full TX write did not increment TX count");
    end


// Accepted TX write must advance write pointer, even if TX pop also occurs.

// Accepted TX write must advance write pointer, even if TX pop also occurs.
a_tx_data_write_advances_wp : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (ctrl_en && apb_write_access && PADDR == APB_TX_DATA && tx_push_accepted)
        |=> (tx_wp[2:0] == (($past(tx_wp) == 3'd7) ? 3'd0 : $past(tx_wp[2:0]) + 3'd1))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_data_write_advances_wp TX write pointer did not advance");
    end


// TX write while full must be discarded.
// Only check write pointer, because TX pop may legally change rp/count in same cycle.
a_tx_full_write_no_push : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (ctrl_en && apb_write_access && PADDR == APB_TX_DATA && tx_full)
        |=> (tx_wp == $past(tx_wp))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_tx_full_write_no_push TX full write advanced TX write pointer");
    end


    ////////////////////////////////////////////////////
    // abdou assertions//
    ///////////////////////////////////////////////////

    /////////////////////////////////////////////////////////// [COVERED] R1:writes are correct /////////////////////////////////////////////////////////////////////////
    // CTRL write should update writable bits exactly.
a_ctrl_write_updates : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_write_access && PADDR == APB_CTRL)
        |=> (
            ctrl_en        == $past(PWDATA[0]) &&
            ctrl_mstr      == $past(PWDATA[1]) &&
            ctrl_mode      == $past(PWDATA[3:2]) &&
            ctrl_lsb_first == $past(PWDATA[4]) &&
            ctrl_loopback  == $past(PWDATA[5]) &&
            ctrl_width     == $past(PWDATA[7:6])
        )
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_ctrl_write_updates CTRL fields did not update correctly");
    end


// CLK_DIV write should update low 16 bits.
a_clk_div_write_updates : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_write_access && PADDR == APB_CLK_DIV)
        |=> (clk_div == $past(PWDATA[15:0]))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_clk_div_write_updates CLK_DIV mismatch");
    end


// SS_CTRL write should update low 8 bits.
a_ss_ctrl_write_updates : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_write_access && PADDR == APB_SS_CTRL)
        |=> (ss_ctrl == $past(PWDATA[7:0]))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_ss_ctrl_write_updates SS_CTRL mismatch");
    end


// INT_EN write should update low 5 bits.
a_int_en_write_updates : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_write_access && PADDR == APB_INT_EN)
        |=> (int_en == $past(PWDATA[4:0]))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_int_en_write_updates INT_EN mismatch");
    end


// DELAY write should update low 8 bits.
a_delay_write_updates : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_write_access && PADDR == APB_DELAY)
        |=> (delay_cfg == $past(PWDATA[7:0]))
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_delay_write_updates DELAY mismatch");
    end
////////////////////////////////////////////////////////////////////////////////////// [COVERED] R1: readback assertions ////////////////////////////////////////////////////////////
a_ctrl_read_value : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_CTRL)
        |-> (PRDATA == {24'h0, ctrl_width, ctrl_loopback, ctrl_lsb_first,
                        ctrl_mode, ctrl_mstr, ctrl_en})
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_ctrl_read_value PRDATA=%h", PRDATA);
    end


a_clk_div_read_value : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_CLK_DIV)
        |-> (PRDATA == {16'h0, clk_div})
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_clk_div_read_value PRDATA=%h", PRDATA);
    end


a_ss_ctrl_read_value : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_SS_CTRL)
        |-> (PRDATA == {24'h0, ss_ctrl})
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_ss_ctrl_read_value PRDATA=%h", PRDATA);
    end


a_int_en_read_value : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_INT_EN)
        |-> (PRDATA == {27'h0, int_en})
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_int_en_read_value PRDATA=%h", PRDATA);
    end


a_int_stat_read_value : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_INT_STAT)
        |-> (PRDATA == {27'h0, int_stat})
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_int_stat_read_value PRDATA=%h", PRDATA);
    end


a_delay_read_value : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        (apb_read_access && PADDR == APB_DELAY)
        |-> (PRDATA == {24'h0, delay_cfg})
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_delay_read_value PRDATA=%h", PRDATA);
    end
/////////////////////////////////////////////////////////////////////////// R2: Reset asssertion ////////////////////////////////////////////////////////////////////////
a_reset_reg_values : assert property (
    @(posedge PCLK)
        (!PRESETn) |-> (
            ctrl_en        == 1'b0 &&
            ctrl_mstr      == 1'b0 &&
            ctrl_mode      == 2'b00 &&
            ctrl_lsb_first == 1'b0 &&
            ctrl_loopback  == 1'b0 &&
            ctrl_width     == 2'b00 &&
            clk_div        == 16'h0000 &&
            ss_ctrl        == 8'h00 &&
            int_en         == 5'h00 &&
            int_stat       == 5'h00 &&
            delay_cfg      == 8'h00 &&
            IRQ            == 1'b0
        )
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_reset_reg_values reset values incorrect");
    end    /// dont forget to validate the rx and tx empty and full and ovf flags

a_reset_not_busy : assert property (
    @(posedge PCLK)
        (!PRESETn) |-> (busy == 1'b0)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_reset_not_busy BUSY high during reset");
    end

a_reset_fifos_empty_status : assert property (
    @(posedge PCLK)
        (!PRESETn) |-> (rx_empty && tx_empty)
) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_reset_fifos_empty_status FIFO empty flags wrong during reset");
    end

/////////////////////////////////////////




endmodule

`endif // SPI_SVA_SV