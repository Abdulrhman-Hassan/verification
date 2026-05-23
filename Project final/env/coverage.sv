// =============================================================================
// coverage.sv  (SV-only per-test coverage collector)
// =============================================================================

`ifndef SPI_COVERAGE_COL_SV
`define SPI_COVERAGE_COL_SV

`define COV_SAN_RESET          0
`define COV_SAN_CFG_BFM        1
`define COV_SAN_CFG_REGS       2
`define COV_SAN_SS_ASSERT      3
`define COV_SAN_TX_WRITE       4
`define COV_SAN_WAIT_BUSY      5
`define COV_SAN_PREDICT        6
`define COV_SAN_RX_READ        7
`define COV_SAN_INT_CHECK      8
`define COV_SAN_IRQ_CHECK      9
`define COV_SAN_SS_CLEANUP     10
`define COV_SAN_PASS           11

`define COV_RAND_RESET         100
`define COV_RAND_CFG_BFM       101
`define COV_RAND_CFG_REGS      102
`define COV_RAND_SS_ASSERT     103
`define COV_RAND_TX_WRITE      104
`define COV_RAND_WAIT_BUSY     105
`define COV_RAND_PREDICT       106
`define COV_RAND_RX_READ       107
`define COV_RAND_INT_CHECK     108
`define COV_RAND_SS_CLEANUP    109
`define COV_RAND_PASS          110

`define COV_FIFO_RESET         200
`define COV_FIFO_CFG_HOLD      201
`define COV_FIFO_FILL_TX       202
`define COV_FIFO_TX_FULL       203
`define COV_FIFO_TX_OVF        204
`define COV_FIFO_FLUSH         205
`define COV_FIFO_CFG_BURST     206
`define COV_FIFO_QUEUE_BURST   207
`define COV_FIFO_SS_ASSERT     208
`define COV_FIFO_BURST_DONE    209
`define COV_FIFO_PREDICT       210
`define COV_FIFO_RX_READ       211
`define COV_FIFO_SS_CLEANUP    212
`define COV_FIFO_PASS          213

`define COV_ERR_RESET          300
`define COV_ERR_RESERVED_READ  301
`define COV_ERR_RESERVED_WRITE 302
`define COV_ERR_RX_EMPTY_READ  303
`define COV_ERR_TX_DISABLED    304
`define COV_ERR_ILLEGAL_WIDTH  305
`define COV_ERR_TX_OVF         306
`define COV_ERR_PASS           307

`define COV_MODE_RESET         400
`define COV_MODE_CFG           401
`define COV_MODE_TRANSFER      402
`define COV_MODE_PASS          403

`define COV_WIDTH_RESET        500
`define COV_WIDTH_CFG          501
`define COV_WIDTH_TRANSFER     502
`define COV_WIDTH_PASS         503

`define COV_INT_RESET          600
`define COV_INT_CONFIG         601
`define COV_INT_DONE           602
`define COV_INT_MASKED         603
`define COV_INT_TX_EMPTY       604
`define COV_INT_RX_FULL        605
`define COV_INT_TX_OVF         606
`define COV_INT_W1C_CLEAR      607
`define COV_INT_PASS           608

`define COV_REG_RESET          700
`define COV_REG_RW             701
`define COV_REG_TX_WO          702
`define COV_REG_RX_EMPTY       703
`define COV_REG_RESERVED       704
`define COV_REG_W1C            705
`define COV_REG_FLUSH          706
`define COV_REG_PASS           707

`define COV_W1C_RESET          900
`define COV_W1C_CONFIG         901
`define COV_W1C_CAL_DONE       902
`define COV_W1C_RACE_DONE      903
`define COV_W1C_CAL_TX_EMPTY   904
`define COV_W1C_RACE_TX_EMPTY  905
`define COV_W1C_CAL_RX         906
`define COV_W1C_RACE_RX_FULL   907
`define COV_W1C_RACE_RX_OVF    908
`define COV_W1C_PASS           909

class spi_coverage_col;

    localparam bit [7:0] APB_CTRL     = 8'h00;
    localparam bit [7:0] APB_STATUS   = 8'h04;
    localparam bit [7:0] APB_TX_DATA  = 8'h08;
    localparam bit [7:0] APB_RX_DATA  = 8'h0C;
    localparam bit [7:0] APB_CLK_DIV  = 8'h10;
    localparam bit [7:0] APB_SS_CTRL  = 8'h14;
    localparam bit [7:0] APB_INT_EN   = 8'h18;
    localparam bit [7:0] APB_INT_STAT = 8'h1C;
    localparam bit [7:0] APB_DELAY    = 8'h20;

    string cov_testname;

    bit [1:0]  cv_mode;
    bit        cv_lsb_first;
    bit [1:0]  cv_width;
    bit        cv_loopback;

    bit [15:0] cv_clk_div;
    bit [7:0]  cv_delay;

    bit [7:0]  cv_reg_addr;
    int        cv_reg_access;

    int        cv_phase;
    int        cv_ss_state;
    int        cv_tx_occ;
    int        cv_rx_occ;
    int        cv_transfer_count;

    int        cv_interrupt_id;
    int        cv_interrupt_action;

    int        cv_error_kind;
    bit        cv_tx_ovf_seen;
    bit        cv_rx_ovf_seen;
    bit        cv_tx_full_seen;
    bit        cv_rx_empty_seen;

    covergroup cg_sanity;
        option.per_instance = 1;
        option.name = "cg_sanity";

        cp_phase : coverpoint cv_phase {
            bins reset_seen      = {`COV_SAN_RESET};
            bins bfm_configured  = {`COV_SAN_CFG_BFM};
            bins regs_configured = {`COV_SAN_CFG_REGS};
            bins ss_asserted     = {`COV_SAN_SS_ASSERT};
            bins tx_written      = {`COV_SAN_TX_WRITE};
            bins busy_wait_done  = {`COV_SAN_WAIT_BUSY};
            bins predicted       = {`COV_SAN_PREDICT};
            bins rx_read         = {`COV_SAN_RX_READ};
            bins int_checked     = {`COV_SAN_INT_CHECK};
            bins irq_checked     = {`COV_SAN_IRQ_CHECK};
            bins ss_cleanup      = {`COV_SAN_SS_CLEANUP};
            bins pass_reached    = {`COV_SAN_PASS};
        }

        cp_mode : coverpoint cv_mode { bins sanity_mode0 = {2'b00}; }
        cp_width : coverpoint cv_width { bins sanity_w8 = {2'b00}; }
        cp_first : coverpoint cv_lsb_first { bins sanity_msb_first = {1'b0}; }
        cp_loopback : coverpoint cv_loopback { bins sanity_loopback_off = {1'b0}; }
        cp_clk_div : coverpoint cv_clk_div { bins sanity_div0 = {16'd0}; }
        cp_delay : coverpoint cv_delay { bins sanity_delay0 = {8'd0}; }

        cp_reg_addr : coverpoint cv_reg_addr {
            bins ctrl     = {APB_CTRL};
            bins status   = {APB_STATUS};
            bins tx_data  = {APB_TX_DATA};
            bins rx_data  = {APB_RX_DATA};
            bins clk_div  = {APB_CLK_DIV};
            bins ss_ctrl  = {APB_SS_CTRL};
            bins int_en   = {APB_INT_EN};
            bins int_stat = {APB_INT_STAT};
            bins delay    = {APB_DELAY};
        }

        cp_reg_access : coverpoint cv_reg_access {
            bins write = {1};
            bins read  = {2};
        }

        cp_ss_state : coverpoint cv_ss_state {
            bins none_selected = {0};
            bins ss0_selected  = {1};
        }

        cp_tx_occ : coverpoint cv_tx_occ {
            bins tx_empty = {0};
            bins tx_one   = {1};
        }

        cp_rx_occ : coverpoint cv_rx_occ {
            bins rx_empty = {0};
            bins rx_one   = {1};
        }

        cp_transfer_count : coverpoint cv_transfer_count {
            bins one_transfer = {1};
        }

        cp_interrupt_id : coverpoint cv_interrupt_id {
            bins transfer_done = {4};
        }

        cp_interrupt_action : coverpoint cv_interrupt_action {
            bins asserted_or_checked = {1, 2};
        }
    endgroup

    covergroup cg_randomized;
        option.per_instance = 1;
        option.name = "cg_randomized_sanity";

        cp_phase : coverpoint cv_phase {
            bins reset_seen      = {`COV_RAND_RESET};
            bins bfm_configured  = {`COV_RAND_CFG_BFM};
            bins regs_configured = {`COV_RAND_CFG_REGS};
            bins ss_asserted     = {`COV_RAND_SS_ASSERT};
            bins tx_written      = {`COV_RAND_TX_WRITE};
            bins busy_wait_done  = {`COV_RAND_WAIT_BUSY};
            bins predicted       = {`COV_RAND_PREDICT};
            bins rx_read         = {`COV_RAND_RX_READ};
            bins int_checked     = {`COV_RAND_INT_CHECK};
            bins ss_cleanup      = {`COV_RAND_SS_CLEANUP};
            bins pass_reached    = {`COV_RAND_PASS};
        }

        cp_mode : coverpoint cv_mode {
            bins mode0 = {2'b00};
            bins mode1 = {2'b01};
            bins mode2 = {2'b10};
            bins mode3 = {2'b11};
        }

        cp_width : coverpoint cv_width {
            bins w8  = {2'b00};
            bins w16 = {2'b01};
            bins w32 = {2'b10};
        }

        cp_first : coverpoint cv_lsb_first {
            bins msb_first = {1'b0};
            bins lsb_first = {1'b1};
        }

        cp_loopback : coverpoint cv_loopback {
            bins loopback_off = {1'b0};
            bins loopback_on  = {1'b1};
        }

        cp_clk_div : coverpoint cv_clk_div {
            bins div_0     = {16'd0};
            bins div_1     = {16'd1};
            bins div_2_4   = {[16'd2:16'd4]};
            bins div_5_8   = {[16'd5:16'd8]};
            bins div_16    = {16'd16};
            bins div_1024  = {16'd1024};
            bins div_other = default;
        }

        cp_delay : coverpoint cv_delay {
            bins delay_0     = {8'd0};
            bins delay_1     = {8'd1};
            bins delay_2     = {8'd2};
            bins delay_other = default;
        }

        cp_reg_addr : coverpoint cv_reg_addr {
            bins ctrl     = {APB_CTRL};
            bins status   = {APB_STATUS};
            bins tx_data  = {APB_TX_DATA};
            bins rx_data  = {APB_RX_DATA};
            bins clk_div  = {APB_CLK_DIV};
            bins ss_ctrl  = {APB_SS_CTRL};
            bins int_en   = {APB_INT_EN};
            bins int_stat = {APB_INT_STAT};
            bins delay    = {APB_DELAY};
        }

        cp_reg_access : coverpoint cv_reg_access {
            bins write = {1};
            bins read  = {2};
        }

        cp_ss_state : coverpoint cv_ss_state {
            bins none_selected = {0};
            bins ss0_selected  = {1};
        }

        cp_tx_occ : coverpoint cv_tx_occ {
            bins tx_empty = {0};
            bins tx_one   = {1};
        }

        cp_rx_occ : coverpoint cv_rx_occ {
            bins rx_empty = {0};
            bins rx_one   = {1};
        }

        cp_transfer_count : coverpoint cv_transfer_count {
            bins one_transfer = {1};
        }

        cp_interrupt_id : coverpoint cv_interrupt_id {
            bins transfer_done = {4};
        }

        cp_interrupt_action : coverpoint cv_interrupt_action {
            bins asserted_or_checked = {1, 2};
        }

        cx_config_full : cross cp_mode, cp_width, cp_first, cp_loopback;
    endgroup

    covergroup cg_fifo_stress;
        option.per_instance = 1;
        option.name = "cg_fifo_stress";

        cp_phase : coverpoint cv_phase {
            bins reset_seen       = {`COV_FIFO_RESET};
            bins cfg_hold         = {`COV_FIFO_CFG_HOLD};
            bins fill_tx          = {`COV_FIFO_FILL_TX};
            bins tx_full_seen     = {`COV_FIFO_TX_FULL};
            bins tx_ovf_seen      = {`COV_FIFO_TX_OVF};
            bins fifo_flush       = {`COV_FIFO_FLUSH};
            bins cfg_burst        = {`COV_FIFO_CFG_BURST};
            bins queue_burst      = {`COV_FIFO_QUEUE_BURST};
            bins ss_asserted      = {`COV_FIFO_SS_ASSERT};
            bins burst_done       = {`COV_FIFO_BURST_DONE};
            bins rx_read          = {`COV_FIFO_RX_READ};
            bins ss_cleanup       = {`COV_FIFO_SS_CLEANUP};
            bins pass_reached     = {`COV_FIFO_PASS};
        }

        cp_mode : coverpoint cv_mode { bins mode0 = {2'b00}; }
        cp_width : coverpoint cv_width { bins w8 = {2'b00}; }
        cp_first : coverpoint cv_lsb_first { bins msb_first = {1'b0}; }

        cp_loopback : coverpoint cv_loopback {
            bins loopback_off = {1'b0};
            bins loopback_on  = {1'b1};
        }

        cp_delay : coverpoint cv_delay {
            bins d0      = {8'd0};
            bins d1      = {8'd1};
            bins d2      = {8'd2};
            bins d8      = {8'd8};
            bins d_other = default;
        }

        cp_tx_occ : coverpoint cv_tx_occ {
            bins tx_empty = {0};
            bins tx_one   = {1};
            bins tx_two   = {2};
            bins tx_mid   = {[3:6]};
            bins tx_seven = {7};
            bins tx_full  = {8};
        }

        cp_rx_occ : coverpoint cv_rx_occ {
            bins rx_empty = {0};
            bins rx_one   = {1};
            bins rx_two   = {2};
            bins rx_mid   = {[3:6]};
            bins rx_seven = {7};
            bins rx_full  = {8};
        }

        cp_transfer_count : coverpoint cv_transfer_count {
            bins one_transfer   = {1};
            bins two_transfers  = {2};
            bins four_transfers = {4};
        }

        cp_reg_addr : coverpoint cv_reg_addr {
            bins ctrl     = {APB_CTRL};
            bins status   = {APB_STATUS};
            bins tx_data  = {APB_TX_DATA};
            bins rx_data  = {APB_RX_DATA};
            bins clk_div  = {APB_CLK_DIV};
            bins ss_ctrl  = {APB_SS_CTRL};
            bins int_en   = {APB_INT_EN};
            bins delay    = {APB_DELAY};
        }

        cp_reg_access : coverpoint cv_reg_access {
            bins write = {1};
            bins read  = {2};
        }

        cp_tx_full_seen : coverpoint cv_tx_full_seen { bins seen = {1}; }
        cp_tx_ovf_seen  : coverpoint cv_tx_ovf_seen  { bins seen = {1}; }

        cp_ss_state : coverpoint cv_ss_state {
            bins none_selected = {0};
            bins ss0_selected  = {1};
        }
    endgroup

    covergroup cg_error_injection;
        option.per_instance = 1;
        option.name = "cg_error_injection";

        cp_phase : coverpoint cv_phase {
            bins reset_seen       = {`COV_ERR_RESET};
            bins reserved_read    = {`COV_ERR_RESERVED_READ};
            bins reserved_write   = {`COV_ERR_RESERVED_WRITE};
            bins rx_empty_read    = {`COV_ERR_RX_EMPTY_READ};
            bins tx_disabled      = {`COV_ERR_TX_DISABLED};
            bins illegal_width    = {`COV_ERR_ILLEGAL_WIDTH};
            bins tx_ovf           = {`COV_ERR_TX_OVF};
            bins pass_reached     = {`COV_ERR_PASS};
        }

        cp_error_kind : coverpoint cv_error_kind {
            bins reserved_access = {1};
            bins rx_empty_read   = {2};
            bins tx_disabled     = {3};
            bins illegal_width   = {4};
            bins tx_full_write   = {5};
        }

        cp_reg_addr : coverpoint cv_reg_addr {
            bins reserved = {[8'h24:8'hFF]};
            bins ctrl     = {APB_CTRL};
            bins status   = {APB_STATUS};
            bins tx_data  = {APB_TX_DATA};
            bins rx_data  = {APB_RX_DATA};
        }

        cp_reg_access : coverpoint cv_reg_access {
            bins write = {1};
            bins read  = {2};
        }

        cp_rx_empty_seen : coverpoint cv_rx_empty_seen { bins seen = {1}; }
        cp_tx_ovf_seen   : coverpoint cv_tx_ovf_seen   { bins seen = {1}; }

        cp_width : coverpoint cv_width {
            bins illegal_width_3 = {2'b11};
            bins legal_width_8   = {2'b00};
        }

        cp_mode : coverpoint cv_mode {
            bins mode0 = {2'b00};
        }
    endgroup

    covergroup cg_mode_coverage;
        option.per_instance = 1;
        option.name = "cg_mode_coverage";

        cp_phase : coverpoint cv_phase {
            bins reset_seen    = {`COV_MODE_RESET};
            bins cfg_seen      = {`COV_MODE_CFG};
            bins transfer_seen = {`COV_MODE_TRANSFER};
            bins pass_seen     = {`COV_MODE_PASS};
        }

        cp_mode : coverpoint cv_mode {
            bins mode0 = {2'b00};
            bins mode1 = {2'b01};
            bins mode2 = {2'b10};
            bins mode3 = {2'b11};
        }

        cp_width : coverpoint cv_width {
            bins w8  = {2'b00};
            bins w16 = {2'b01};
            bins w32 = {2'b10};
        }

        cp_first : coverpoint cv_lsb_first {
            bins msb_first = {1'b0};
            bins lsb_first = {1'b1};
        }

        cp_loopback : coverpoint cv_loopback {
            bins loopback_off = {1'b0};
        }

        cp_clk_div : coverpoint cv_clk_div { bins div0 = {16'd0}; }
        cp_delay   : coverpoint cv_delay   { bins delay0 = {8'd0}; }

        cp_transfer_count : coverpoint cv_transfer_count {
            bins one_transfer = {1};
        }

        cx_mode_width_first : cross cp_mode, cp_width, cp_first;
    endgroup

    covergroup cg_width_coverage;
        option.per_instance = 1;
        option.name = "cg_width_coverage";

        cp_phase : coverpoint cv_phase {
            bins reset_seen    = {`COV_WIDTH_RESET};
            bins cfg_seen      = {`COV_WIDTH_CFG};
            bins transfer_seen = {`COV_WIDTH_TRANSFER};
            bins pass_seen     = {`COV_WIDTH_PASS};
        }

        cp_mode : coverpoint cv_mode {
            bins mode0 = {2'b00};
            bins mode1 = {2'b01};
            bins mode2 = {2'b10};
            bins mode3 = {2'b11};
        }

        cp_width : coverpoint cv_width {
            bins w8  = {2'b00};
            bins w16 = {2'b01};
            bins w32 = {2'b10};
        }

        cp_first : coverpoint cv_lsb_first {
            bins msb_first = {1'b0};
            bins lsb_first = {1'b1};
        }

        cp_loopback : coverpoint cv_loopback {
            bins loopback_off = {1'b0};
        }

        cp_clk_div : coverpoint cv_clk_div { bins div0 = {16'd0}; }
        cp_delay   : coverpoint cv_delay   { bins delay0 = {8'd0}; }

        cp_transfer_count : coverpoint cv_transfer_count {
            bins one_transfer = {1};
        }

        cx_width_first : cross cp_width, cp_first;
    endgroup

    covergroup cg_interrupt;
        option.per_instance = 1;
        option.name = "cg_interrupt";

        cp_phase : coverpoint cv_phase {
            bins reset_seen     = {`COV_INT_RESET};
            bins config_seen    = {`COV_INT_CONFIG};
            bins done_seen      = {`COV_INT_DONE};
            bins masked_seen    = {`COV_INT_MASKED};
            bins tx_empty_seen  = {`COV_INT_TX_EMPTY};
            bins rx_full_seen   = {`COV_INT_RX_FULL};
            bins tx_ovf_seen    = {`COV_INT_TX_OVF};
            bins w1c_clear_seen = {`COV_INT_W1C_CLEAR};
            bins pass_seen      = {`COV_INT_PASS};
        }

        cp_interrupt_id : coverpoint cv_interrupt_id {
            bins tx_empty = {0};
            bins rx_full  = {1};
            bins tx_ovf   = {2};
            bins rx_ovf   = {3};
            bins done     = {4};
        }

        cp_interrupt_action : coverpoint cv_interrupt_action {
            bins asserted = {1};
            bins checked  = {2};
            bins cleared  = {3};
            bins masked   = {4};
            bins raced    = {5};
        }

        cp_reg_addr : coverpoint cv_reg_addr {
            bins ctrl     = {APB_CTRL};
            bins status   = {APB_STATUS};
            bins tx_data  = {APB_TX_DATA};
            bins rx_data  = {APB_RX_DATA};
            bins clk_div  = {APB_CLK_DIV};
            bins ss_ctrl  = {APB_SS_CTRL};
            bins int_en   = {APB_INT_EN};
            bins int_stat = {APB_INT_STAT};
        }

        cp_reg_access : coverpoint cv_reg_access {
            bins write = {1};
            bins read  = {2};
        }

        cp_fifo_rx : coverpoint cv_rx_occ {
            bins empty = {0};
            bins one   = {1};
            bins mid   = {[2:7]};
            bins full  = {8};
        }

        cp_fifo_tx : coverpoint cv_tx_occ {
            bins empty = {0};
            bins one   = {1};
            bins full  = {8};
        }
    endgroup

    covergroup cg_reg_access;
        option.per_instance = 1;
        option.name = "cg_reg_access";

        cp_phase : coverpoint cv_phase {
            bins reset_seen    = {`COV_REG_RESET};
            bins rw_seen       = {`COV_REG_RW};
            bins tx_wo_seen    = {`COV_REG_TX_WO};
            bins rx_empty_seen = {`COV_REG_RX_EMPTY};
            bins reserved_seen = {`COV_REG_RESERVED};
            bins w1c_seen      = {`COV_REG_W1C};
            bins flush_seen    = {`COV_REG_FLUSH};
            bins pass_seen     = {`COV_REG_PASS};
        }

        cp_reg_addr : coverpoint cv_reg_addr {
            bins ctrl     = {APB_CTRL};
            bins status   = {APB_STATUS};
            bins tx_data  = {APB_TX_DATA};
            bins rx_data  = {APB_RX_DATA};
            bins clk_div  = {APB_CLK_DIV};
            bins ss_ctrl  = {APB_SS_CTRL};
            bins int_en   = {APB_INT_EN};
            bins int_stat = {APB_INT_STAT};
            bins delay    = {APB_DELAY};
            bins reserved = {[8'h24:8'hFF]};
        }

        cp_reg_access : coverpoint cv_reg_access {
            bins write = {1};
            bins read  = {2};
            bins reset = {3};
        }

        cp_error_kind : coverpoint cv_error_kind {
            bins none_or_other  = {0};
            bins reserved       = {1};
            bins rx_empty       = {2};
            bins tx_full_write  = {5};
        }

        cp_status_tx_ovf : coverpoint cv_tx_ovf_seen { bins seen = {1}; }
        cp_status_rx_empty : coverpoint cv_rx_empty_seen { bins seen = {1}; }
    endgroup

   

    covergroup cg_w1c_race;
        option.per_instance = 1;
        option.name = "cg_w1c_race";

        cp_phase : coverpoint cv_phase {
            bins reset_seen         = {`COV_W1C_RESET};
            bins config_seen        = {`COV_W1C_CONFIG};
            bins cal_done_seen      = {`COV_W1C_CAL_DONE};
            bins race_done_seen     = {`COV_W1C_RACE_DONE};
            bins cal_tx_empty_seen  = {`COV_W1C_CAL_TX_EMPTY};
            bins race_tx_empty_seen = {`COV_W1C_RACE_TX_EMPTY};
            bins cal_rx_seen        = {`COV_W1C_CAL_RX};
            bins race_rx_full_seen  = {`COV_W1C_RACE_RX_FULL};
            bins race_rx_ovf_seen   = {`COV_W1C_RACE_RX_OVF};
            bins pass_seen          = {`COV_W1C_PASS};
        }

        cp_interrupt_id : coverpoint cv_interrupt_id {
            bins tx_empty = {0};
            bins rx_full  = {1};
            bins tx_ovf   = {2};
            bins rx_ovf   = {3};
            bins done     = {4};
        }

        cp_interrupt_action : coverpoint cv_interrupt_action {
            bins asserted = {1};
            bins checked  = {2};
            bins cleared  = {3};
            bins masked   = {4};
            bins raced    = {5};
        }

        cp_reg_addr : coverpoint cv_reg_addr {
            bins tx_data  = {APB_TX_DATA};
            bins rx_data  = {APB_RX_DATA};
            bins int_stat = {APB_INT_STAT};
            bins int_en   = {APB_INT_EN};
            bins ctrl     = {APB_CTRL};
            bins ss_ctrl  = {APB_SS_CTRL};
        }

        cp_reg_access : coverpoint cv_reg_access {
            bins write = {1};
            bins read  = {2};
        }

        cp_rx_occ : coverpoint cv_rx_occ {
            bins empty = {0};
            bins one   = {1};
            bins mid   = {[2:7]};
            bins full  = {8};
        }
    endgroup

function new();
    if (!$value$plusargs("TESTNAME=%s", cov_testname) &&
        !$value$plusargs("UVM_TESTNAME=%s", cov_testname)) begin
        cov_testname = "sanity_test";
    end

    cv_mode             = 2'b00;
    cv_lsb_first        = 1'b0;
    cv_width            = 2'b00;
    cv_loopback         = 1'b0;
    cv_clk_div          = 16'd0;
    cv_delay            = 8'd0;
    cv_reg_addr         = APB_CTRL;
    cv_reg_access       = 0;
    cv_phase            = `COV_SAN_RESET;
    cv_ss_state         = 0;
    cv_tx_occ           = 0;
    cv_rx_occ           = 0;
    cv_transfer_count   = 1;
    cv_interrupt_id     = 4;
    cv_interrupt_action = 0;
    cv_error_kind       = 0;
    cv_tx_ovf_seen      = 1'b0;
    cv_rx_ovf_seen      = 1'b0;
    cv_tx_full_seen     = 1'b0;
    cv_rx_empty_seen    = 1'b0;

    // ------------------------------------------------------------
    // Single-test runs
    // ------------------------------------------------------------
    if (cov_testname == "sanity_test") begin
        cg_sanity = new();
    end
    else if (cov_testname == "randomized_sanity_test") begin
        cg_randomized = new();
    end
    else if (cov_testname == "clk_div_corner_test") begin
        cg_randomized = new();
    end
    else if (cov_testname == "fifo_stress_test") begin
        cg_fifo_stress = new();
    end
    else if (cov_testname == "delay_transfer_test") begin
        cg_fifo_stress = new();
    end
    else if (cov_testname == "error_injection_test") begin
        cg_error_injection = new();
    end
    else if (cov_testname == "mode_coverage_test") begin
        cg_mode_coverage = new();
    end
    else if (cov_testname == "width_coverage_test") begin
        cg_width_coverage = new();
    end
    else if (cov_testname == "interrupt_test") begin
        cg_interrupt = new();
    end
    else if (cov_testname == "reg_access_test") begin
        cg_reg_access = new();
    end
    else if (cov_testname == "w1c_race_test") begin
        cg_w1c_race = new();
    end

    // ------------------------------------------------------------
    // Combined all-tests run
    // Add every possible name you may use for the combined test.
    // Your log shows "Whole_test", so it must be here.
    // ------------------------------------------------------------
    else if (
        cov_testname == "all_tests"  ||
        cov_testname == "whole_test" ||
        cov_testname == "Whole_test"
    ) begin
        cg_sanity          = new();
        cg_randomized      = new();
        cg_fifo_stress     = new();
        cg_error_injection = new();
        cg_mode_coverage   = new();
        cg_width_coverage  = new();
        cg_interrupt       = new();
        cg_reg_access      = new();
        cg_w1c_race        = new();
    end

    // ------------------------------------------------------------
    // Safety fallback:
    // Instead of creating only randomized, create everything.
    // This prevents the exact problem you are seeing.
    // ------------------------------------------------------------
    else begin
        $display("[COVERAGE_WARNING] Unknown TESTNAME=%s, enabling all covergroups",
                 cov_testname);

        cg_sanity          = new();
        cg_randomized      = new();
        cg_fifo_stress     = new();
        cg_error_injection = new();
        cg_mode_coverage   = new();
        cg_width_coverage  = new();
        cg_interrupt       = new();
        cg_reg_access      = new();
        cg_w1c_race        = new();
    end

    $display("[COVERAGE_INFO] coverage collector active for TESTNAME=%s", cov_testname);

    if (cg_sanity          != null) $display("[COVERAGE_INFO] cg_sanity active");
    if (cg_randomized      != null) $display("[COVERAGE_INFO] cg_randomized active");
    if (cg_fifo_stress     != null) $display("[COVERAGE_INFO] cg_fifo_stress active");
    if (cg_error_injection != null) $display("[COVERAGE_INFO] cg_error_injection active");
    if (cg_mode_coverage   != null) $display("[COVERAGE_INFO] cg_mode_coverage active");
    if (cg_width_coverage  != null) $display("[COVERAGE_INFO] cg_width_coverage active");
    if (cg_interrupt       != null) $display("[COVERAGE_INFO] cg_interrupt active");
    if (cg_reg_access      != null) $display("[COVERAGE_INFO] cg_reg_access active");
    if (cg_w1c_race        != null) $display("[COVERAGE_INFO] cg_w1c_race active");
endfunction

    task automatic sample_active();
        begin
            if (cg_sanity != null)
                cg_sanity.sample();
            if (cg_randomized != null)
                cg_randomized.sample();
            if (cg_fifo_stress != null)
                cg_fifo_stress.sample();
            if (cg_error_injection != null)
                cg_error_injection.sample();
            if (cg_mode_coverage != null)
                cg_mode_coverage.sample();
            if (cg_width_coverage != null)
                cg_width_coverage.sample();
            if (cg_interrupt != null)
                cg_interrupt.sample();
            if (cg_reg_access != null)
                cg_reg_access.sample();
            if (cg_w1c_race != null)
                cg_w1c_race.sample();
        end
    endtask

    task sample_sanity_phase(input int phase);
        begin
            cv_phase = phase;
            sample_active();
        end
    endtask

    task sample_fifo_phase(input int phase);
        begin
            cv_phase = phase;
            sample_active();
        end
    endtask

    task sample_error_phase(input int phase);
        begin
            cv_phase = phase;
            sample_active();
        end
    endtask

    task sample_interrupt_phase(input int phase);
        begin
            cv_phase = phase;
            sample_active();
        end
    endtask

    task sample_reg_phase(input int phase);
        begin
            cv_phase = phase;
            sample_active();
        end
    endtask


    task sample_w1c_phase(input int phase);
        begin
            cv_phase = phase;
            sample_active();
        end
    endtask

    task sample_sanity_ss(input int ss_state);
        begin
            cv_ss_state = ss_state;
            sample_active();
        end
    endtask

    task sample_config(input bit [1:0] mode,
                       input bit       lsb_first,
                       input bit [1:0] width);
        begin
            cv_mode      = mode;
            cv_lsb_first = lsb_first;
            cv_width     = width;
            sample_active();
        end
    endtask

    task sample_config_full(input bit [1:0] mode,
                            input bit       lsb_first,
                            input bit [1:0] width,
                            input bit       loopback);
        begin
            cv_mode      = mode;
            cv_lsb_first = lsb_first;
            cv_width     = width;
            cv_loopback  = loopback;
            sample_active();
        end
    endtask

    task sample_clk_div(input bit [15:0] clk_div);
        begin
            cv_clk_div = clk_div;
            sample_active();
        end
    endtask

    task sample_delay(input bit [7:0] delay_value);
        begin
            cv_delay = delay_value;
            sample_active();
        end
    endtask

    task sample_fifo(input int tx_occ,
                     input int rx_occ);
        begin
            cv_tx_occ = tx_occ;
            cv_rx_occ = rx_occ;
            sample_active();
        end
    endtask

    task sample_interrupt(input int interrupt_id,
                          input bit asserted,
                          input bit cleared,
                          input bit masked,
                          input bit irq);
        begin
            cv_interrupt_id = interrupt_id;

            if (masked)
                cv_interrupt_action = 4;
            else if (asserted && cleared)
                cv_interrupt_action = 5;
            else if (asserted)
                cv_interrupt_action = 1;
            else if (cleared)
                cv_interrupt_action = 3;
            else
                cv_interrupt_action = 2;

            sample_active();
        end
    endtask

    task sample_register_access(input bit [7:0] addr,
                                input bit       is_write,
                                input bit       is_read);
        begin
            cv_reg_addr = addr;

            if (is_write)
                cv_reg_access = 1;
            else if (is_read)
                cv_reg_access = 2;
            else
                cv_reg_access = 0;

            sample_active();
        end
    endtask

    task sample_register_reset(input bit [7:0] addr);
        begin
            cv_reg_addr   = addr;
            cv_reg_access = 3;
            sample_active();
        end
    endtask

    task sample_apb_response(input bit [7:0] addr,
                             input bit       pready,
                             input bit       pslverr);
        begin
            cv_reg_addr = addr;
            sample_active();
        end
    endtask

    task sample_error_case(input bit tx_full_write,
                           input bit rx_empty_read,
                           input bit rx_full_overflow,
                           input bit illegal_width,
                           input bit reserved_access);
        begin
            if (reserved_access)
                cv_error_kind = 1;
            else if (rx_empty_read)
                cv_error_kind = 2;
            else if (illegal_width)
                cv_error_kind = 4;
            else if (tx_full_write)
                cv_error_kind = 5;
            else if (rx_full_overflow)
                cv_error_kind = 6;
            else
                cv_error_kind = 0;

            if (tx_full_write)
                cv_tx_ovf_seen = 1'b1;

            if (rx_empty_read)
                cv_rx_empty_seen = 1'b1;

            if (rx_full_overflow)
                cv_rx_ovf_seen = 1'b1;

            sample_active();
        end
    endtask

    task sample_tx_disabled_case();
        begin
            cv_error_kind = 3;
            sample_active();
        end
    endtask

    task sample_status_flags(input bit tx_full,
                             input bit tx_ovf,
                             input bit rx_empty,
                             input bit rx_ovf);
        begin
            cv_tx_full_seen  = tx_full;
            cv_tx_ovf_seen   = tx_ovf;
            cv_rx_empty_seen = rx_empty;
            cv_rx_ovf_seen   = rx_ovf;
            sample_active();
        end
    endtask

    task sample_ss(input bit [3:0] ss_en,
                   input bit [3:0] ss_val,
                   input bit [3:0] ss_n);
        begin
            if (ss_n == 4'b1110)
                cv_ss_state = 1;
            else if (ss_n == 4'b1111)
                cv_ss_state = 0;

            sample_active();
        end
    endtask

    task sample_transfer(input bit [1:0] mode,
                         input bit       lsb_first,
                         input bit [1:0] width,
                         input int       transfer_count);
        begin
            cv_mode           = mode;
            cv_lsb_first      = lsb_first;
            cv_width          = width;
            cv_transfer_count = transfer_count;
            sample_active();
        end
    endtask

    task sample_loopback(input bit [1:0] mode,
                         input bit [1:0] width,
                         input bit       lsb_first);
        begin
            cv_mode      = mode;
            cv_width     = width;
            cv_lsb_first = lsb_first;
            cv_loopback  = 1'b1;
            sample_active();
        end
    endtask

    task sample_transfer_scenario(input bit [1:0]  mode,
                                  input bit        lsb_first,
                                  input bit [1:0]  width,
                                  input bit        loopback,
                                  input bit [15:0] clk_div,
                                  input bit [7:0]  delay_cfg,
                                  input bit [3:0]  ss_en,
                                  input bit [3:0]  ss_val,
                                  input bit [3:0]  ss_n,
                                  input int        tx_occ,
                                  input int        rx_occ,
                                  input int        transfer_count);
        begin
            cv_mode           = mode;
            cv_lsb_first      = lsb_first;
            cv_width          = width;
            cv_loopback       = loopback;
            cv_clk_div        = clk_div;
            cv_delay          = delay_cfg;
            cv_tx_occ         = tx_occ;
            cv_rx_occ         = rx_occ;
            cv_transfer_count = transfer_count;

            if (ss_n == 4'b1110)
                cv_ss_state = 1;
            else if (ss_n == 4'b1111)
                cv_ss_state = 0;

            sample_active();
        end
    endtask

    function real get_inst_coverage();
        begin
            if (cg_sanity != null)
                get_inst_coverage = cg_sanity.get_inst_coverage();
            else if (cg_randomized != null)
                get_inst_coverage = cg_randomized.get_inst_coverage();
            else if (cg_fifo_stress != null)
                get_inst_coverage = cg_fifo_stress.get_inst_coverage();
            else if (cg_error_injection != null)
                get_inst_coverage = cg_error_injection.get_inst_coverage();
            else if (cg_mode_coverage != null)
                get_inst_coverage = cg_mode_coverage.get_inst_coverage();
            else if (cg_width_coverage != null)
                get_inst_coverage = cg_width_coverage.get_inst_coverage();
            else if (cg_interrupt != null)
                get_inst_coverage = cg_interrupt.get_inst_coverage();
            else if (cg_reg_access != null)
                get_inst_coverage = cg_reg_access.get_inst_coverage();
            else if (cg_w1c_race != null)
                get_inst_coverage = cg_w1c_race.get_inst_coverage();
            else
                get_inst_coverage = 0.0;
        end
    endfunction

endclass

`endif 