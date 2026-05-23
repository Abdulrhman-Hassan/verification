`timescale 1ns/1ps

module spi_core_sva (
    input wire        PCLK,
    input wire        PRESETn,

    input wire        cfg_en,
    input wire        cfg_mstr,
    input wire [1:0]  cfg_mode,
    input wire        cfg_lsb_first,
    input wire        cfg_loopback,
    input wire [1:0]  cfg_width,
    input wire [15:0] cfg_clk_div,
    input wire [7:0]  cfg_delay,

    input wire [3:0]  ss_n_drive,

    input wire [31:0] tx_word,
    input wire        tx_empty,
    input wire        tx_pop,

    input wire        rx_push_valid,
    input wire [31:0] rx_push_data,

    input wire        busy,
    input wire        transfer_done_pulse,

    input wire        SCLK,
    input wire        MOSI,
    input wire        MISO,

    input wire [1:0]  state,
    input wire [1:0]  xfer_mode,
    input wire        xfer_lsb_first,
    input wire [1:0]  xfer_width,
    input wire [15:0] xfer_div,
    input wire [31:0] sh_tx,
    input wire [31:0] sh_rx,
    input wire [5:0]  bit_cnt,
    input wire [16:0] sclk_cnt,
    input wire [8:0]  gap_cnt,
    input wire        sclk_phase,
    input wire [16:0] half_period_dut
);

    localparam [1:0] S_IDLE   = 2'd0;
    localparam [1:0] S_SHIFT  = 2'd1;
    localparam [1:0] S_FINISH = 2'd2;
    localparam [1:0] S_GAP    = 2'd3;

    wire [16:0] half_period = {1'b0, xfer_div} + 17'd1;

    logic sclk_q;

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            sclk_q <= 1'b0;
        else
            sclk_q <= SCLK;
    end

    wire sclk_rise = (sclk_q == 1'b0 && SCLK == 1'b1);
    wire sclk_fall = (sclk_q == 1'b1 && SCLK == 1'b0);
    wire any_sclk_edge = sclk_rise || sclk_fall;

    wire leading_edge_now =
        (state == S_SHIFT) &&
        (sclk_cnt == half_period - 1) &&
        (sclk_phase == 1'b0);

    wire trailing_edge_now =
        (state == S_SHIFT) &&
        (sclk_cnt == half_period - 1) &&
        (sclk_phase == 1'b1);

    wire sample_edge_now =
        (xfer_mode[0] == 1'b0) ? leading_edge_now : trailing_edge_now;

    wire launch_edge_now =
        (state == S_SHIFT) &&
        (sclk_cnt == half_period - 1) &&
        !sample_edge_now;

    wire start_condition =
        (state == S_IDLE) &&
        cfg_en &&
        cfg_mstr &&
        !tx_empty &&
        (ss_n_drive != 4'hF);

    // =========================================================================
    // [PARTIALLY COVERED] R3 - CTRL.EN=0 holds core idle/reset-like
    // Note: "SS_n forced high regardless of SS_CTRL" is covered in spi_sva.sv.
    // =========================================================================
    //
    // Important:
    // Do not check this on the exact cycle where cfg_en/cfg_mode changes.
    // The RTL updates state/SCLK using nonblocking assignments, so we check
    // only after cfg_en has been low for a stable cycle.

    property a_r3_core_idle_when_disabled_p;
        @(posedge PCLK) disable iff (!PRESETn) 
            (!cfg_en && !$past(cfg_en)) |-> (
                    state == S_IDLE &&
                    busy == 1'b0 &&
                    tx_pop == 1'b0 &&
                    rx_push_valid == 1'b0 &&
                    transfer_done_pulse == 1'b0
                );
    endproperty
    
    a_r3_core_idle_when_disabled : assert property ( a_r3_core_idle_when_disabled_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r3_core_idle_when_disabled");
    end

    a_r3_core_idle_when_disabled_cover: cover property (a_r3_core_idle_when_disabled_p);
    
    property a_r3_sclk_idle_when_disabled_p;
        @(posedge PCLK) disable iff (!PRESETn) 
            (!cfg_en && !$past(cfg_en)) |-> (SCLK == cfg_mode[1]);
    endproperty
    
    a_r3_sclk_idle_when_disabled : assert property (a_r3_sclk_idle_when_disabled_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r3_sclk_idle_when_disabled");
    end
    
    a_r3_sclk_idle_when_disabled_cover: cover property (a_r3_sclk_idle_when_disabled_p);

    // =========================================================================
    // [COVERED] R4 - SCLK idle polarity matches CPOL before/between/after transfers
    // =========================================================================
    // In IDLE, SCLK should match CPOL, but only after:
    //   1. state has been IDLE for at least one full cycle
    //   2. cfg_mode is stable
    //
    // This avoids false failures on the same cycle CTRL.MODE is written.

    property a_r4_idle_sclk_cpol_after_idle_settles_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (state == S_IDLE &&$past(state) == S_IDLE &&cfg_en &&$stable(cfg_mode))|-> (SCLK == cfg_mode[1]);
    endproperty    
    
    a_r4_idle_sclk_cpol_after_idle_settles : assert property (a_r4_idle_sclk_cpol_after_idle_settles_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r4_idle_sclk_cpol_after_idle_settles");
    end

    a_r4_idle_sclk_cpol_after_idle_settles_cover: cover property (a_r4_idle_sclk_cpol_after_idle_settles_p);
    // During inter-transfer GAP, SCLK must stay at the latched CPOL.
    // We ignore the first cycle entering S_GAP and check only stable GAP cycles.
    property a_r4_gap_sclk_cpol_after_gap_entry_p;
         @(posedge PCLK) disable iff (!PRESETn)
            (state == S_GAP && $past(state) == S_GAP) |-> (SCLK == xfer_mode[1]);
    endproperty

    a_r4_gap_sclk_cpol_after_gap_entry : assert property (a_r4_gap_sclk_cpol_after_gap_entry_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r4_gap_sclk_cpol_after_gap_entry");
    end

    a_r4_gap_sclk_cpol_after_gap_entry_cover: cover property (a_r4_gap_sclk_cpol_after_gap_entry_p);

    // =========================================================================
    // Start-condition / TX pop helper checks
    // Not a numbered requirement alone, but supports R7/R9/R25 debug
    // =========================================================================

    property a_start_pops_tx_p;
        @(posedge PCLK) disable iff (!PRESETn)
            start_condition |=> (state == S_SHIFT && busy && tx_pop);
    endproperty
    
    a_start_pops_tx : assert property ( a_start_pops_tx_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_start_pops_tx");
    end
    
    a_start_pops_tx_cover : cover property ( a_start_pops_tx_p);
    //TX pop must only happen if start just occurred. If start condition is missed, the transfer won't start and TX pop will be unexpected.No random FIFO pop without transfer start
    property a_no_tx_pop_without_start_p;
        @(posedge PCLK) disable iff (!PRESETn)
            tx_pop |-> $past(start_condition);
    endproperty

    a_no_tx_pop_without_start : assert property ( a_no_tx_pop_without_start_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_no_tx_pop_without_start");
    end

    a_no_tx_pop_without_start_cover : cover property ( a_no_tx_pop_without_start_p);
    // =========================================================================
    // [COVERED] R5 - MOSI stable on sample edge and only changes on launch/start
    // =========================================================================
    //Receiver samples stable data 
   // Sample and launch must never be the same SPI edge

        property a_r5_mosi_stable_on_sample_p;
            @(posedge PCLK) disable iff (!PRESETn)
                (sample_edge_now && bit_cnt > 0) |-> (MOSI == (xfer_lsb_first ? sh_tx[width_bits - bit_cnt] : sh_tx[bit_cnt - 1]));
        endproperty

        a_r5_mosi_stable_on_sample : assert property (a_r5_mosi_stable_on_sample_p)
         else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r5_mosi_stable_on_sample");
    end
  
        a_r5_mosi_stable_on_sample_cover : cover property (a_r5_mosi_stable_on_sample_p);

        property a_r5_sample_launch_mutually_exclusive_p;
            @(posedge PCLK) disable iff (!PRESETn)
                !(sample_edge_now && launch_edge_now);
        endproperty
  
        a_r5_sample_launch_mutually_exclusive : assert property (a_r5_sample_launch_mutually_exclusive_p)
         else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r5_sample_launch_mutually_exclusive");
    end

        a_r5_sample_launch_mutually_exclusive_cover : cover property (a_r5_sample_launch_mutually_exclusive_p);
        //check later
        // MOSI may only change because of a launch edge or transfer start
        
        property a_r5_mosi_changes_only_after_launch_or_start_p;
            @(posedge PCLK) disable iff (!PRESETn)
                ($changed(MOSI) && state == S_SHIFT) |-> ($past(launch_edge_now) || $past(start_condition));
        endproperty
        
        a_r5_mosi_changes_only_after_launch_or_start : assert property (a_r5_mosi_changes_only_after_launch_or_start_p)
         else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r5_mosi_changes_only_after_launch_or_start");
    end

        a_r5_mosi_changes_only_after_launch_or_start_cover : cover property (a_r5_mosi_changes_only_after_launch_or_start_p);  
    
    /*
    a_r5_miso_stable_on_launch : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        launch_edge_now |-> $stable(MISO)
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r5_miso_stable_on_launch");
    end

    a_r5_miso_changes_only_on_sample : assert property (
    @(posedge PCLK) disable iff (!PRESETn)
        ($changed(MISO) && $past(state) == S_SHIFT) |-> (
            $past(sample_edge_now) ||
            $past(start_condition)
        )
    ) else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r5_miso_changes_only_on_sample");
    end
    */

    // =========================================================================
    // [COVERED] R6 - MSB-first / LSB-first first-bit sanity
    // Full bit-order checking should also be done by SPI monitor/ref_model.
    // =========================================================================
    property a_r6_cpha0_first_mosi_msb_p;
            @(posedge PCLK) disable iff (!PRESETn)
            ($past(start_condition) &&
             $past(cfg_mode[0]) == 1'b0 &&
             $past(cfg_lsb_first) == 1'b0)
            |-> (
                MOSI == $past(tx_word[
                    ($past(cfg_width) == 2'b00) ? 7  :
                    ($past(cfg_width) == 2'b01) ? 15 : 31
                ])
            );
    endproperty

    a_r6_cpha0_first_mosi_msb : assert property (a_r6_cpha0_first_mosi_msb_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r6_cpha0_first_mosi_msb");
    end

    a_r6_cpha0_first_mosi_msb_cover : cover property (a_r6_cpha0_first_mosi_msb_p);
    //not checked yet
    property a_r6_cpha0_first_mosi_lsb_p;
            @(posedge PCLK) disable iff (!PRESETn)
            ($past(start_condition) &&
             $past(cfg_mode[0]) == 1'b0 &&
             $past(cfg_lsb_first) == 1'b1)
            |-> (MOSI == $past(tx_word[0]));
    endproperty
    a_r6_cpha0_first_mosi_lsb : assert property (a_r6_cpha0_first_mosi_lsb_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r6_cpha0_first_mosi_lsb");
    end

    a_r6_cpha0_first_mosi_lsb_cover : cover property (a_r6_cpha0_first_mosi_lsb_p);
    // =========================================================================
    // [COVERED] R7 - Transfer lasts WIDTH SCLK cycles, bit counter decreases on samples,
    //      final sample moves to FINISH, FINISH generates RX push + done pulse
    // =========================================================================

    property a_r7_bit_cnt_decrements_on_sample_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (sample_edge_now && bit_cnt > 0) |=> (bit_cnt == $past(bit_cnt) - 6'd1);
    endproperty

    a_r7_bit_cnt_decrements_on_sample : assert property (a_r7_bit_cnt_decrements_on_sample_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r7_bit_cnt_decrements_on_sample");
    end

    a_r7_bit_cnt_decrements_on_sample_cover : cover property (a_r7_bit_cnt_decrements_on_sample_p);

    property a_r7_final_sample_goes_finish_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (sample_edge_now && bit_cnt == 6'd1) |=> (state == S_FINISH);
    endproperty

    a_r7_final_sample_goes_finish : assert property (a_r7_final_sample_goes_finish_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r7_final_sample_goes_finish");
    end

    a_r7_final_sample_goes_finish_cover : cover property (a_r7_final_sample_goes_finish_p);

    property a_r7_finish_pushes_rx_done_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (state == S_FINISH && sclk_cnt == half_period - 1) |=> (rx_push_valid && transfer_done_pulse);
    endproperty

    a_r7_finish_pushes_rx_done : assert property (a_r7_finish_pushes_rx_done_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r7_finish_pushes_rx_done");
    end

    a_r7_finish_pushes_rx_done_cover : cover property (a_r7_finish_pushes_rx_done_p);

    property a_r7_rx_push_8bit_zero_extended_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (rx_push_valid && xfer_width == 2'b00) |-> (rx_push_data[31:8] == 24'h0);
    endproperty
    
    a_r7_rx_push_8bit_zero_extended : assert property (a_r7_rx_push_8bit_zero_extended_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r7_rx_push_8bit_zero_extended");
    end

    a_r7_rx_push_8bit_zero_extended_cover : cover property (a_r7_rx_push_8bit_zero_extended_p);

    //not checked yet
    property a_r7_rx_push_16bit_zero_extended_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (rx_push_valid && xfer_width == 2'b01) |-> (rx_push_data[31:16] == 16'h0);
    endproperty

    a_r7_rx_push_16bit_zero_extended : assert property (a_r7_rx_push_16bit_zero_extended_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r7_rx_push_16bit_zero_extended");
    end

    a_r7_rx_push_16bit_zero_extended_cover : cover property (a_r7_rx_push_16bit_zero_extended_p);

    // =========================================================================
    // [COVERED] R8 - SCLK frequency = PCLK / (2 * (DIV + 1))
    // =========================================================================

    property a_r8_sclk_count_increments_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (state == S_SHIFT && sclk_cnt < half_period - 1)
            |=> (sclk_cnt == $past(sclk_cnt) + 17'd1);
    endproperty
    
    a_r8_sclk_count_increments : assert property (a_r8_sclk_count_increments_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r8_sclk_count_increments");
    end
    
    a_r8_sclk_count_increments_cover : cover property (a_r8_sclk_count_increments_p);

    property a_r8_sclk_toggles_at_half_period_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (state == S_SHIFT && sclk_cnt == half_period - 1) |=> (SCLK == ~$past(SCLK) && sclk_cnt == 17'd0);
    endproperty

    a_r8_sclk_toggles_at_half_period : assert property (a_r8_sclk_toggles_at_half_period_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r8_sclk_toggles_at_half_period");
    end

    a_r8_sclk_toggles_at_half_period_cover : cover property (a_r8_sclk_toggles_at_half_period_p);

    property a_r8_sclk_half_period_calculation_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (half_period==half_period_dut);
    endproperty

    a_r8_sclk_half_period_calculation : assert property (a_r8_sclk_half_period_calculation_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r8_sclk_toggles_at_half_period");
    end

    a_r8_sclk_half_period_calculation_cover : cover property (a_r8_sclk_half_period_calculation_p);

    // =========================================================================
    // [COVERED] R19 - Loopback mode
    // Full loopback correctness is better checked in loopback_test/ref_model:
    // LOOPBACK=1, external MISO nonsense, expected RX == TX.
    // =========================================================================

    // No simple pin-level assertion here because loopback does NOT mean
    // external MISO == MOSI. It means internal sampled MISO source is MOSI.
    
    //need to be check
        // =========================================================================
        // R19 - Loopback mode
        // =========================================================================

        wire [5:0] width_bits =
            (xfer_width == 2'b00) ? 6'd8  :
            (xfer_width == 2'b01) ? 6'd16 : 6'd32;

        wire [5:0] rx_sample_index =
            xfer_lsb_first ? (width_bits - bit_cnt) : (bit_cnt - 6'd1);
        
        property a_r19_loopback_samples_mosi_p;
            @(posedge PCLK) disable iff (!PRESETn)
                (sample_edge_now && cfg_loopback && bit_cnt > 0) |=> (sh_rx[$past(rx_sample_index)] == $past(MOSI));
        endproperty

        a_r19_loopback_samples_mosi : assert property (a_r19_loopback_samples_mosi_p)
         else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r19_loopback_samples_mosi");
    end

        a_r19_loopback_samples_mosi_cover : cover property (a_r19_loopback_samples_mosi_p);

        property a_r19_loopback_ignores_external_miso_p;
            @(posedge PCLK) disable iff (!PRESETn)
                (sample_edge_now && cfg_loopback && bit_cnt > 0 && (MISO != MOSI)) |=> (sh_rx[$past(rx_sample_index)] == $past(MOSI));
        endproperty

        a_r19_loopback_ignores_external_miso : assert property (a_r19_loopback_ignores_external_miso_p)
         else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r19_loopback_ignores_external_miso");
    end

        a_r19_loopback_ignores_external_miso_cover : cover property (a_r19_loopback_ignores_external_miso_p);


        property a_r19_non_loopback_samples_miso_p;
            @(posedge PCLK) disable iff (!PRESETn)
                (sample_edge_now && !cfg_loopback && bit_cnt > 0) |=> (sh_rx[$past(rx_sample_index)] == $past(MISO));
        endproperty

        a_r19_non_loopback_samples_miso : assert property (a_r19_non_loopback_samples_miso_p)
         else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r19_non_loopback_samples_miso");
    end

        a_r19_non_loopback_samples_miso_cover : cover property (a_r19_non_loopback_samples_miso_p);
    // =========================================================================
    // [COVERED] R21 - DELAY half-cycles inserted between consecutive transfers
    // =========================================================================
    
    //not checked yet
    property a_r21_enter_gap_when_delay_and_next_tx_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (state == S_FINISH &&
             sclk_cnt == half_period - 1 &&
             !tx_empty &&
             cfg_delay != 8'h0)
            |=> (state == S_GAP);
    endproperty

    a_r21_enter_gap_when_delay_and_next_tx : assert property (a_r21_enter_gap_when_delay_and_next_tx_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r21_enter_gap_when_delay_and_next_tx");
    end

    a_r21_enter_gap_when_delay_and_next_tx_cover : cover property (a_r21_enter_gap_when_delay_and_next_tx_p);

    //not checked yet
    property a_r21_gap_sclk_idle_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (state == S_GAP) |-> (SCLK == xfer_mode[1]);
    endproperty

    a_r21_gap_sclk_idle : assert property (a_r21_gap_sclk_idle_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r21_gap_sclk_idle");
    end

    a_r21_gap_sclk_idle_cover : cover property (a_r21_gap_sclk_idle_p);

    //not checked yet
    property a_r21_gap_counter_decrements_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (state == S_GAP &&
             sclk_cnt == half_period - 1 &&
             gap_cnt > 0)
            |=> (gap_cnt == $past(gap_cnt) - 9'd1);
    endproperty

    a_r21_gap_counter_decrements : assert property (a_r21_gap_counter_decrements_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r21_gap_counter_decrements");
    end

    a_r21_gap_counter_decrements_cover : cover property (a_r21_gap_counter_decrements_p);

    // =========================================================================
    // [COVERED] R24 - CLK_DIV=0 yields SCLK=PCLK/2
    // =========================================================================
    
    //not checked yet
    property a_r24_div0_toggle_every_pclk_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (state == S_SHIFT && xfer_div == 16'd0) |=> (SCLK == ~$past(SCLK));
    endproperty

    a_r24_div0_toggle_every_pclk : assert property (a_r24_div0_toggle_every_pclk_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r24_div0_toggle_every_pclk");
    end

    a_r24_div0_toggle_every_pclk_cover : cover property (a_r24_div0_toggle_every_pclk_p);

    // =========================================================================
    // [COVERED] R25 - DIV, MODE, WIDTH, LSB_FIRST sampled at transfer start and held
    // =========================================================================

    property a_r25_config_latched_on_start_p;
        @(posedge PCLK) disable iff (!PRESETn)
            $past(start_condition) |-> (
                xfer_mode      == $past(cfg_mode) &&
                xfer_lsb_first == $past(cfg_lsb_first) &&
                xfer_width     == $past(cfg_width) &&
                xfer_div       == $past(cfg_clk_div)
            );
    endproperty
    
    a_r25_config_latched_on_start : assert property (a_r25_config_latched_on_start_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r25_config_latched_on_start");
    end

    a_r25_config_latched_on_start_cover : cover property (a_r25_config_latched_on_start_p);

    property a_r25_latched_config_stable_p;
        @(posedge PCLK) disable iff (!PRESETn)
            (busy && $past(busy)) |-> (
                xfer_mode      == $past(xfer_mode) &&
                xfer_lsb_first == $past(xfer_lsb_first) &&
                xfer_width     == $past(xfer_width) &&
                xfer_div       == $past(xfer_div)
            );
    endproperty
    a_r25_latched_config_stable : assert property (a_r25_latched_config_stable_p)
     else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_r25_latched_config_stable");
    end

    a_r25_latched_config_stable_cover : cover property (a_r25_latched_config_stable_p);
            // =========================================================================
            //mandatory assertions       
            // =========================================================================
            // 1. SPI: SCLK idle level matches CPOL whenever BUSY=0
            // =========================================================================
            // We check after BUSY has been low for a stable cycle and CTRL.MODE is stable,
            // to avoid false failures on the same cycle mode is written.
            property a_sclk_idle_matches_cpol_p;
                @(posedge PCLK) disable iff (!PRESETn)
                    (
                        !busy &&
                        $past(!busy) &&
                        $stable(cfg_mode)
                    )
                    |-> (SCLK == cfg_mode[1]);
            endproperty

            a_sclk_idle_matches_cpol : assert property (a_sclk_idle_matches_cpol_p)
            else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_sclk_idle_matches_cpol SCLK=%b CPOL=%b",
                        SCLK, cfg_mode[1]);
    end

            a_sclk_idle_matches_cpol_cover : cover property (a_sclk_idle_matches_cpol_p);

            //2.SPI: MOSI stable for at least 1 PCLK around each sample edge (WIRE-STABILITY)
            // Meaning:
            // If this PCLK cycle is a SPI sample edge, then:
            //   1. MOSI must be same as previous PCLK cycle
            //   2. MOSI must remain same for the next PCLK cycle
                property a_sample_and_launch_not_same_edge_p;
                @(posedge PCLK) disable iff (!PRESETn)
                    !(sample_edge_now && launch_edge_now);
            endproperty

            a_sample_and_launch_not_same_edge : assert property (a_sample_and_launch_not_same_edge_p)
            else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_sample_and_launch_not_same_edge");
    end

            a_sample_and_launch_not_same_edge_cover : cover property (a_sample_and_launch_not_same_edge_p);
            property a_mosi_changes_only_on_launch_or_start_p;
                @(posedge PCLK) disable iff (!PRESETn)
                    ($changed(MOSI) && state == S_SHIFT)
                    |-> (
                        $past(launch_edge_now) ||
                        $past(start_condition)
                    );
            endproperty

            a_mosi_changes_only_on_launch_or_start : assert property (a_mosi_changes_only_on_launch_or_start_p)
            else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_mosi_changes_only_on_launch_or_start");
    end

            a_mosi_changes_only_on_launch_or_start_cover : cover property (a_mosi_changes_only_on_launch_or_start_p);
/*
            property a_spi_mosi_stable_1pclk_around_sample_p;
                @(posedge PCLK) disable iff (!PRESETn)
                    (sample_edge_now && bit_cnt > 0)
                    |-> (
                        (MOSI == $past(MOSI)) ##1 (MOSI == $past(MOSI))
                    );
            endproperty
            a_spi_mosi_stable_1pclk_around_sample :
            assert property (a_spi_mosi_stable_1pclk_around_sample_p)
            else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_spi_mosi_stable_1pclk_around_sample");
    end

            a_spi_mosi_stable_1pclk_around_sample_cover :
            cover property (a_spi_mosi_stable_1pclk_around_sample_p);
*/
        //3. SPI: SS_n held asserted for the entire WIDTH-bit transfer.
        property a_ss_held_from_start_until_finish_p;
            logic [3:0] ss_at_start;
            @(posedge PCLK) disable iff (!PRESETn)
                (start_condition, ss_at_start = ss_n_drive)
                |=> (ss_n_drive == ss_at_start && ss_n_drive != 4'hF)
                    throughout (state == S_SHIFT)[*1:$] ##1 (state == S_FINISH);
        endproperty

        a_ss_held_from_start_until_finish : assert property (a_ss_held_from_start_until_finish_p)
        else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_ss_held_from_start_until_finish");
    end

        a_ss_held_from_start_until_finish_cover : cover property (a_ss_held_from_start_until_finish_p);
        //addtional assertion
        property a_width_bits_decode_p;
            @(posedge PCLK) disable iff (!PRESETn)
                1'b1 |-> (
                    (xfer_width == 2'b00 && width_bits == 6'd8 ) ||
                    (xfer_width == 2'b01 && width_bits == 6'd16) ||
                    (xfer_width == 2'b10 && width_bits == 6'd32) ||
                    (xfer_width == 2'b11 && width_bits == 6'd32)
        );
        endproperty
        a_width_bits_decode : assert property (a_width_bits_decode_p)
        else begin
        tb_top.sva_error_count++;
        $error("[ASSERTION_ERROR] a_width_bits_decode");
    end
        a_width_bits_decode_cover : cover property (a_width_bits_decode_p);

endmodule