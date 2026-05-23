// =============================================================================
// ref_model.sv  (SV-only full reference model)
// -----------------------------------------------------------------------------
// Plain SystemVerilog reference model for the APB-SPI Master project.
//
// Divided into:
//   1. spi_regfile_ref_model
//      - APB register file
//      - TX/RX FIFOs
//      - STATUS
//      - INT_EN / INT_STAT / IRQ
//      - SS_n
//      - PREADY / PSLVERR / PRDATA
//
//   2. spi_core_ref_model
//      - SPI transfer prediction
//      - mode / width / bit-order
//      - loopback behavior
//      - expected MOSI sequence
//      - expected RX word
//      - SCLK idle / divider expectations
//
//   3. spi_ref_model
//      - Top-level scoreboard/reference wrapper used by tests.
// =============================================================================

`ifndef SPI_REF_MODEL_SV
`define SPI_REF_MODEL_SV

`define SPI_FIFO_DEPTH 8

// Register offsets
`define APB_CTRL      8'h00
`define APB_STATUS    8'h04
`define APB_TX_DATA   8'h08
`define APB_RX_DATA   8'h0C
`define APB_CLK_DIV   8'h10
`define APB_SS_CTRL   8'h14
`define APB_INT_EN    8'h18
`define APB_INT_STAT  8'h1C
`define APB_DELAY     8'h20

// Interrupt bit positions
`define IRQ_TX_EMPTY       0
`define IRQ_RX_FULL        1
`define IRQ_TX_OVF         2
`define IRQ_RX_OVF         3
`define IRQ_TRANSFER_DONE  4

class spi_regfile_ref_model;

    bit        ctrl_en;
    bit        ctrl_mstr;
    bit [1:0]  ctrl_mode;
    bit        ctrl_lsb_first;
    bit        ctrl_loopback;
    bit [1:0]  ctrl_width;

    bit [15:0] clk_div;
    bit [3:0]  ss_en;
    bit [3:0]  ss_val;
    bit [4:0]  int_en;
    bit [4:0]  int_stat;
    bit [7:0]  delay_cfg;

   
    bit [31:0] tx_fifo[$];
    bit [31:0] rx_fifo[$];

 
    bit [31:0] exp_PRDATA;
    bit        exp_PREADY;
    bit        exp_PSLVERR;

    bit        exp_cfg_en;
    bit        exp_cfg_mstr;
    bit [1:0]  exp_cfg_mode;
    bit        exp_cfg_lsb_first;
    bit        exp_cfg_loopback;
    bit [1:0]  exp_cfg_width;
    bit [15:0] exp_cfg_clk_div;
    bit [7:0]  exp_cfg_delay;

    bit [3:0]  exp_SS_n;
    bit [31:0] exp_tx_word;
    bit        exp_tx_empty;
    bit        exp_IRQ;
    bit [31:0] exp_status;

    function new();
        reset();
    endfunction


    task reset();
        ctrl_en        = 1'b0;
        ctrl_mstr      = 1'b0;
        ctrl_mode      = 2'b00;
        ctrl_lsb_first = 1'b0;
        ctrl_loopback  = 1'b0;
        ctrl_width     = 2'b00;

        clk_div        = 16'h0000;
        ss_en          = 4'h0;
        ss_val         = 4'h0;
        int_en         = 5'h00;
        int_stat       = 5'h00;
        delay_cfg      = 8'h00;

        tx_fifo.delete();
        rx_fifo.delete();

        exp_PRDATA     = 32'h0000_0000;
        exp_PREADY     = 1'b1;
        exp_PSLVERR    = 1'b0;

        update_outputs(1'b0);
    endtask

    function automatic int width_bits();
        begin
            case (ctrl_width)
                2'b00: width_bits = 8;
                2'b01: width_bits = 16;
                2'b10: width_bits = 32;
                default: width_bits = 32;
            endcase
        end
    endfunction

    function automatic bit [31:0] mask_by_width(input bit [31:0] data);
        begin
            case (ctrl_width)
                2'b00: mask_by_width = {24'h0, data[7:0]};
                2'b01: mask_by_width = {16'h0, data[15:0]};
                2'b10: mask_by_width = data;
                default: mask_by_width = data;
            endcase
        end
    endfunction

    // ------------------------------------------------------------
    // Register packed values
    // ------------------------------------------------------------
    function automatic bit [31:0] get_ctrl_word();
        begin
            get_ctrl_word = {
                24'h0,
                ctrl_width,
                ctrl_loopback,
                ctrl_lsb_first,
                ctrl_mode,
                ctrl_mstr,
                ctrl_en
            };
        end
    endfunction

    function automatic bit [31:0] get_status_word(input bit busy_in);
        bit tx_full;
        bit tx_empty;
        bit rx_full;
        bit rx_empty;

        begin
            tx_full  = (tx_fifo.size() == `SPI_FIFO_DEPTH);
            tx_empty = (tx_fifo.size() == 0);
            rx_full  = (rx_fifo.size() == `SPI_FIFO_DEPTH);
            rx_empty = (rx_fifo.size() == 0);

            get_status_word = {
                25'h0,
                int_stat[`IRQ_RX_OVF],     // STATUS[6]
                int_stat[`IRQ_TX_OVF],     // STATUS[5]
                rx_empty,                  // STATUS[4]
                rx_full,                   // STATUS[3]
                tx_empty,                  // STATUS[2]
                tx_full,                   // STATUS[1]
                busy_in                    // STATUS[0]
            };
        end
    endfunction

    function automatic bit [31:0] get_ss_ctrl_word();
        begin
            get_ss_ctrl_word = {24'h0, ss_val, ss_en};
        end
    endfunction

    function automatic bit [31:0] get_int_en_word();
        begin
            get_int_en_word = {27'h0, int_en};
        end
    endfunction

    function automatic bit [31:0] get_int_stat_word();
        begin
            get_int_stat_word = {27'h0, int_stat};
        end
    endfunction

    function automatic bit [31:0] get_clk_div_word();
        begin
            get_clk_div_word = {16'h0, clk_div};
        end
    endfunction

    function automatic bit [31:0] get_delay_word();
        begin
            get_delay_word = {24'h0, delay_cfg};
        end
    endfunction

    // ------------------------------------------------------------
    // Update expected continuously-visible outputs
    // ------------------------------------------------------------
    task update_outputs(input bit busy_in);
        exp_cfg_en        = ctrl_en;
        exp_cfg_mstr      = ctrl_mstr;
        exp_cfg_mode      = ctrl_mode;
        exp_cfg_lsb_first = ctrl_lsb_first;
        exp_cfg_loopback  = ctrl_loopback;
        exp_cfg_width     = ctrl_width;
        exp_cfg_clk_div   = clk_div;
        exp_cfg_delay     = delay_cfg;

        // Spec R3 : CTRL.EN=0 forces SS_n high.
        // Spec R20 : SS_n[i] = !SS_EN[i] | SS_VAL[i].
        if (!ctrl_en)
            exp_SS_n = 4'hF;
        else
            exp_SS_n = (~ss_en) | ss_val;

        exp_tx_empty = (tx_fifo.size() == 0);

        if (tx_fifo.size() == 0)
            exp_tx_word = 32'h0000_0000;
        else
            exp_tx_word = tx_fifo[0];

        exp_IRQ    = |(int_stat & int_en);
        exp_status = get_status_word(busy_in);

        exp_PREADY  = 1'b1;
        exp_PSLVERR = 1'b0;
    endtask

    // ------------------------------------------------------------
    // APB write reference behavior
    // ------------------------------------------------------------
    task apb_write(input bit [7:0] addr,
                   input bit [31:0] data,
                   input bit busy_in = 1'b0);

        bit was_enabled;

        begin
            was_enabled = ctrl_en;

            case (addr)

                `APB_CTRL: begin
                    ctrl_width     = data[7:6];
                    ctrl_loopback  = data[5];
                    ctrl_lsb_first = data[4];
                    ctrl_mode      = data[3:2];
                    ctrl_mstr      = data[1];
                    ctrl_en        = data[0];

                    // R3 / access side effect:
                    // CTRL.EN=0 holds FIFOs and shifter reset.
                    if (data[0] == 1'b0) begin
                        tx_fifo.delete();
                        rx_fifo.delete();
                    end
                end

                `APB_CLK_DIV: begin
                    clk_div = data[15:0];
                end

                `APB_SS_CTRL: begin
                    ss_val = data[7:4];
                    ss_en  = data[3:0];
                end

                `APB_INT_EN: begin
                    int_en = data[4:0];
                end

                `APB_INT_STAT: begin
                    // R17: W1C. Writing 1 clears. Writing 0 has no effect.
                    int_stat = int_stat & ~data[4:0];
                end

                `APB_DELAY: begin
                    delay_cfg = data[7:0];
                end

                `APB_TX_DATA: begin
                    // TX_DATA writes while CTRL.EN=0 are ignored.
                    if (ctrl_en) begin
                        if (tx_fifo.size() < `SPI_FIFO_DEPTH) begin
                            tx_fifo.push_back(mask_by_width(data));
                        end
                        else begin
                            // R13: write while full discarded and sets TX_OVF.
                            int_stat[`IRQ_TX_OVF] = 1'b1;
                        end
                    end
                end

                default: begin
                    // R23: reserved writes ignored.
                end

            endcase

            update_outputs(busy_in);
        end
    endtask

    // ------------------------------------------------------------
    // APB read reference behavior
    // ------------------------------------------------------------
    task apb_read(input bit [7:0] addr,
                  output bit [31:0] data,
                  input bit busy_in = 1'b0);

        begin
            case (addr)

                `APB_CTRL: begin
                    data = get_ctrl_word();
                end

                `APB_STATUS: begin
                    data = get_status_word(busy_in);
                end

                `APB_TX_DATA: begin
                    // TX_DATA is write-only.
                    data = 32'h0000_0000;
                end

                `APB_RX_DATA: begin
                    if (rx_fifo.size() == 0) begin
                        // R15: empty read returns 0 and does not set RX_OVF.
                        data = 32'h0000_0000;
                    end
                    else begin
                        data = rx_fifo.pop_front();
                    end
                end

                `APB_CLK_DIV: begin
                    data = get_clk_div_word();
                end

                `APB_SS_CTRL: begin
                    data = get_ss_ctrl_word();
                end

                `APB_INT_EN: begin
                    data = get_int_en_word();
                end

                `APB_INT_STAT: begin
                    data = get_int_stat_word();
                end

                `APB_DELAY: begin
                    data = get_delay_word();
                end

                default: begin
                    // R23: reserved offsets read as zero.
                    data = 32'h0000_0000;
                end

            endcase

            exp_PRDATA = data;
            update_outputs(busy_in);
        end
    endtask

    // ------------------------------------------------------------
    // Core pop from TX FIFO
    // Called when the SPI core starts a new transfer and pops TX.
    // ------------------------------------------------------------
    task core_pop_tx(output bit [31:0] tx_word,
                     output bit        valid,
                     input bit         busy_in = 1'b1);

        begin
            if (tx_fifo.size() == 0) begin
                tx_word = 32'h0000_0000;
                valid   = 1'b0;
            end
            else begin
                tx_word = tx_fifo.pop_front();
                valid   = 1'b1;

                // R16 interrupt source:
                // TX_EMPTY interrupt asserted when TX FIFO becomes empty.
                if (tx_fifo.size() == 0)
                    int_stat[`IRQ_TX_EMPTY] = 1'b1;
            end

            update_outputs(busy_in);
        end
    endtask

    // ------------------------------------------------------------
    // Core push to RX FIFO
    // Called when the SPI core completes a transfer.
    // ------------------------------------------------------------
    task core_push_rx(input bit [31:0] rx_word,
                      input bit        busy_in = 1'b1);

        begin
            if (rx_fifo.size() < `SPI_FIFO_DEPTH) begin
                rx_fifo.push_back(mask_by_width(rx_word));

                // R12: RX_FULL asserts on the 8th received entry.
                if (rx_fifo.size() == `SPI_FIFO_DEPTH)
                    int_stat[`IRQ_RX_FULL] = 1'b1;
            end
            else begin
                // R14: RX overflow discards incoming word.
                int_stat[`IRQ_RX_OVF] = 1'b1;
            end

            update_outputs(busy_in);
        end
    endtask

    // ------------------------------------------------------------
    // Core transfer done event
    // ------------------------------------------------------------
    task core_transfer_done(input bit busy_in = 1'b0);
        begin
            int_stat[`IRQ_TRANSFER_DONE] = 1'b1;
            update_outputs(busy_in);
        end
    endtask

    // ------------------------------------------------------------
    // W1C race helper
    // If software clears a bit in same logical cycle as event sets it,
    // event wins and the bit remains set.
    // ------------------------------------------------------------
    task apply_w1c_with_events(input bit [4:0] w1c_mask,
                               input bit [4:0] event_mask,
                               input bit       busy_in = 1'b0);
        begin
            int_stat = (int_stat & ~w1c_mask) | event_mask;
            update_outputs(busy_in);
        end
    endtask

endclass


// =============================================================================
// 2. SPI-core reference model
// =============================================================================

class spi_core_ref_model;

    // ------------------------------------------------------------
    // Latched transfer configuration
    // ------------------------------------------------------------
    bit        xfer_en;
    bit        xfer_mstr;
    bit [1:0]  xfer_mode;
    bit        xfer_lsb_first;
    bit        xfer_loopback;
    bit [1:0]  xfer_width;
    bit [15:0] xfer_clk_div;
    bit [7:0]  xfer_delay;

    // ------------------------------------------------------------
    // Expected core outputs
    // ------------------------------------------------------------
    bit        exp_busy;
    bit        exp_SCLK;
    bit        exp_MOSI;
    bit        exp_tx_pop;
    bit        exp_rx_push_valid;
    bit [31:0] exp_rx_push_data;
    bit        exp_transfer_done_pulse;

    // ------------------------------------------------------------
    // Expected transfer info
    // ------------------------------------------------------------
    bit [31:0] exp_tx_word;
    bit [31:0] exp_rx_word;
    bit [31:0] exp_mosi_word;

    bit exp_mosi_bits[$];
    bit exp_miso_bits[$];

    int exp_width_bits;
    int exp_half_period_pclk;
    int exp_sclk_cycles;
    int exp_sclk_edges;
    int exp_delay_half_cycles;

    // ------------------------------------------------------------
    // Constructor
    // ------------------------------------------------------------
    function new();
        reset();
    endfunction

    task reset();
        xfer_en              = 1'b0;
        xfer_mstr            = 1'b0;
        xfer_mode            = 2'b00;
        xfer_lsb_first       = 1'b0;
        xfer_loopback        = 1'b0;
        xfer_width           = 2'b00;
        xfer_clk_div         = 16'h0000;
        xfer_delay           = 8'h00;

        exp_busy             = 1'b0;
        exp_SCLK             = 1'b0;
        exp_MOSI             = 1'b0;
        exp_tx_pop           = 1'b0;
        exp_rx_push_valid    = 1'b0;
        exp_rx_push_data     = 32'h0000_0000;
        exp_transfer_done_pulse = 1'b0;

        exp_tx_word          = 32'h0000_0000;
        exp_rx_word          = 32'h0000_0000;
        exp_mosi_word        = 32'h0000_0000;

        exp_mosi_bits.delete();
        exp_miso_bits.delete();

        exp_width_bits        = 8;
        exp_half_period_pclk  = 1;
        exp_sclk_cycles       = 0;
        exp_sclk_edges        = 0;
        exp_delay_half_cycles = 0;
    endtask

    // ------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------
    function automatic int width_to_bits(input bit [1:0] width);
        begin
            case (width)
                2'b00: width_to_bits = 8;
                2'b01: width_to_bits = 16;
                2'b10: width_to_bits = 32;
                default: width_to_bits = 32;
            endcase
        end
    endfunction

    function automatic bit [31:0] mask_by_width(input bit [31:0] data,
                                                 input bit [1:0]  width);
        begin
            case (width)
                2'b00: mask_by_width = {24'h0, data[7:0]};
                2'b01: mask_by_width = {16'h0, data[15:0]};
                2'b10: mask_by_width = data;
                default: mask_by_width = data;
            endcase
        end
    endfunction

    function automatic bit get_bit(input bit [31:0] data,
                                   input int        index,
                                   input bit [1:0]  width,
                                   input bit        lsb_first);
        int nbits;
        begin
            nbits = width_to_bits(width);

            if (lsb_first)
                get_bit = data[index];
            else
                get_bit = data[nbits - 1 - index];
        end
    endfunction

    function automatic bit [31:0] set_rx_bit(input bit [31:0] current,
                                             input int        index,
                                             input bit        value,
                                             input bit [1:0]  width,
                                             input bit        lsb_first);
        int nbits;
        begin
            nbits = width_to_bits(width);
            set_rx_bit = current;

            if (lsb_first)
                set_rx_bit[index] = value;
            else
                set_rx_bit[nbits - 1 - index] = value;
        end
    endfunction

    // ------------------------------------------------------------
    // Latch configuration at transfer start
    // R25: DIV, MODE, WIDTH, LSB_FIRST sampled at transfer start.
    // ------------------------------------------------------------
    task latch_config(input bit        cfg_en,
                      input bit        cfg_mstr,
                      input bit [1:0]  cfg_mode,
                      input bit        cfg_lsb_first,
                      input bit        cfg_loopback,
                      input bit [1:0]  cfg_width,
                      input bit [15:0] cfg_clk_div,
                      input bit [7:0]  cfg_delay);

        begin
            xfer_en        = cfg_en;
            xfer_mstr      = cfg_mstr;
            xfer_mode      = cfg_mode;
            xfer_lsb_first = cfg_lsb_first;
            xfer_loopback  = cfg_loopback;
            xfer_width     = cfg_width;
            xfer_clk_div   = cfg_clk_div;
            xfer_delay     = cfg_delay;

            exp_width_bits        = width_to_bits(cfg_width);
            exp_half_period_pclk  = cfg_clk_div + 1;
            exp_sclk_cycles       = exp_width_bits;
            exp_sclk_edges        = exp_width_bits * 2;
            exp_delay_half_cycles = cfg_delay;
        end
    endtask

    // ------------------------------------------------------------
    // Predict one complete SPI word transfer.
    // This is transaction-level, not cycle-by-cycle.
    // call it when the DUT transfer has completed.
    // ------------------------------------------------------------
    task predict_transfer(input bit [31:0] tx_word,
                          input bit [31:0] miso_word,
                          output bit [31:0] rx_word);

        int i;
        bit mosi_bit;
        bit miso_bit;

        begin
            exp_mosi_bits.delete();
            exp_miso_bits.delete();

            exp_tx_word = mask_by_width(tx_word, xfer_width);
            exp_rx_word = 32'h0000_0000;

            // Expected idle level from CPOL.
            exp_SCLK = xfer_mode[1];

            // Start of transfer.
            exp_busy          = 1'b1;
            exp_tx_pop        = 1'b1;
            exp_rx_push_valid = 1'b0;
            exp_transfer_done_pulse = 1'b0;

            // Build expected MOSI/MISO streams.
            for (i = 0; i < exp_width_bits; i = i + 1) begin

                // R6: MOSI bit order.
                mosi_bit = get_bit(exp_tx_word, i, xfer_width, xfer_lsb_first);
                exp_mosi_bits.push_back(mosi_bit);

                // R19: loopback ignores external MISO.
                if (xfer_loopback)
                    miso_bit = mosi_bit;
                else
                    miso_bit = get_bit(miso_word, i, xfer_width, xfer_lsb_first);

                exp_miso_bits.push_back(miso_bit);

                // Build expected RX word in same bit ordering.
                exp_rx_word = set_rx_bit(exp_rx_word,
                                         i,
                                         miso_bit,
                                         xfer_width,
                                         xfer_lsb_first);
            end

            exp_rx_word = mask_by_width(exp_rx_word, xfer_width);
            rx_word     = exp_rx_word;

            exp_rx_push_data = exp_rx_word;

            // End of transfer.
            exp_tx_pop              = 1'b0;
            exp_rx_push_valid       = 1'b1;
            exp_transfer_done_pulse = 1'b1;
            exp_busy                = 1'b0;
            exp_SCLK                = xfer_mode[1];

            // Last MOSI value expected on line after transfer.
            if (exp_mosi_bits.size() > 0)
                exp_MOSI = exp_mosi_bits[exp_mosi_bits.size() - 1];
            else
                exp_MOSI = 1'b0;
        end
    endtask

    // ------------------------------------------------------------
    // Expected start condition for core
    // ------------------------------------------------------------
    function automatic bit can_start(input bit tx_empty,
                                     input bit [3:0] ss_n_drive);
        begin
            can_start = xfer_en && xfer_mstr && !tx_empty && (ss_n_drive != 4'hF);
        end
    endfunction

    // ------------------------------------------------------------
    // R8 / R24:
    //   SCLK = PCLK / (2 * (DIV + 1))
    //   DIV=0 means half-period = 1 PCLK, not divide-by-zero.
    // ------------------------------------------------------------
    function automatic int expected_half_period();
        begin
            expected_half_period = xfer_clk_div + 1;
        end
    endfunction

    function automatic int expected_full_period();
        begin
            expected_full_period = 2 * (xfer_clk_div + 1);
        end
    endfunction

endclass


// =============================================================================
// 3. Top-level wrapper reference model used by tests
// =============================================================================

class spi_ref_model;

    spi_regfile_ref_model regfile;
    spi_core_ref_model    core;


    int error_count;

    bit [7:0]  pred_rx_byte;
    bit [7:0]  pred_tx_byte;
    bit [31:0] pred_rx_data;
    bit [31:0] pred_tx_data;


    bit        ctrl_en;
    bit        ctrl_mstr;
    bit [1:0]  ctrl_mode;
    bit        ctrl_lsb_first;
    bit        ctrl_loopback;
    bit [1:0]  ctrl_width;
    bit [15:0] clk_div;
    bit [7:0]  delay_cfg;
    bit [4:0]  int_en;
    bit [4:0]  int_stat;

    bit [31:0] tx_fifo[$];
    bit [31:0] rx_fifo[$];

    // Expected outputs from regfile
    bit [31:0] exp_PRDATA;
    bit        exp_PREADY;
    bit        exp_PSLVERR;
    bit [31:0] exp_STATUS;
    bit [3:0]  exp_SS_n;
    bit        exp_IRQ;
    bit [31:0] exp_tx_word;
    bit        exp_tx_empty;

    // Expected outputs from core
    bit        exp_BUSY;
    bit        exp_SCLK;
    bit        exp_MOSI;
    bit        exp_tx_pop;
    bit        exp_rx_push_valid;
    bit [31:0] exp_rx_push_data;
    bit        exp_transfer_done_pulse;

    // Expected SPI information
    bit exp_mosi_bits[$];
    bit exp_miso_bits[$];

    int exp_width_bits;
    int exp_half_period_pclk;
    int exp_sclk_cycles;
    int exp_sclk_edges;
    int exp_delay_half_cycles;

    function new();
        regfile = new();
        core    = new();
        reset();
    endfunction

    task reset();
        error_count  = 0;

        regfile.reset();
        core.reset();

        pred_rx_byte = 8'h00;
        pred_tx_byte = 8'h00;
        pred_rx_data = 32'h0000_0000;
        pred_tx_data = 32'h0000_0000;

        ctrl_en        = 1'b0;
        ctrl_mstr      = 1'b0;
        ctrl_mode      = 2'b00;
        ctrl_lsb_first = 1'b0;
        ctrl_loopback  = 1'b0;
        ctrl_width     = 2'b00;
        clk_div        = 16'h0000;
        delay_cfg      = 8'h00;
        int_en         = 5'h00;
        int_stat       = 5'h00;

        tx_fifo.delete();
        rx_fifo.delete();

        sync_from_submodels();
    endtask

    task sync_to_submodels();
        begin
            regfile.ctrl_en        = ctrl_en;
            regfile.ctrl_mstr      = ctrl_mstr;
            regfile.ctrl_mode      = ctrl_mode;
            regfile.ctrl_lsb_first = ctrl_lsb_first;
            regfile.ctrl_loopback  = ctrl_loopback;
            regfile.ctrl_width     = ctrl_width;
            regfile.clk_div        = clk_div;
            regfile.delay_cfg      = delay_cfg;
            regfile.int_en         = int_en;
            regfile.int_stat       = int_stat;

            if (tx_fifo.size() != 0) begin
                regfile.tx_fifo.delete();
                for (int i = 0; i < tx_fifo.size(); i = i + 1)
                    regfile.tx_fifo.push_back(tx_fifo[i]);
            end

            if (rx_fifo.size() != 0) begin
                regfile.rx_fifo.delete();
                for (int j = 0; j < rx_fifo.size(); j = j + 1)
                    regfile.rx_fifo.push_back(rx_fifo[j]);
            end

            regfile.update_outputs(core.exp_busy);
        end
    endtask
 
    task sync_from_submodels();
        begin
            ctrl_en        = regfile.ctrl_en;
            ctrl_mstr      = regfile.ctrl_mstr;
            ctrl_mode      = regfile.ctrl_mode;
            ctrl_lsb_first = regfile.ctrl_lsb_first;
            ctrl_loopback  = regfile.ctrl_loopback;
            ctrl_width     = regfile.ctrl_width;
            clk_div        = regfile.clk_div;
            delay_cfg      = regfile.delay_cfg;
            int_en         = regfile.int_en;
            int_stat       = regfile.int_stat;

            tx_fifo.delete();
            for (int i = 0; i < regfile.tx_fifo.size(); i = i + 1)
                tx_fifo.push_back(regfile.tx_fifo[i]);

            rx_fifo.delete();
            for (int j = 0; j < regfile.rx_fifo.size(); j = j + 1)
                rx_fifo.push_back(regfile.rx_fifo[j]);

            exp_PRDATA  = regfile.exp_PRDATA;
            exp_PREADY  = regfile.exp_PREADY;
            exp_PSLVERR = regfile.exp_PSLVERR;
            exp_STATUS  = regfile.exp_status;
            exp_SS_n    = regfile.exp_SS_n;
            exp_IRQ     = regfile.exp_IRQ;
            exp_tx_word = regfile.exp_tx_word;
            exp_tx_empty = regfile.exp_tx_empty;

            exp_BUSY    = core.exp_busy;
            exp_SCLK    = core.exp_SCLK;
            exp_MOSI    = core.exp_MOSI;
            exp_tx_pop  = core.exp_tx_pop;
            exp_rx_push_valid = core.exp_rx_push_valid;
            exp_rx_push_data  = core.exp_rx_push_data;
            exp_transfer_done_pulse = core.exp_transfer_done_pulse;

            exp_width_bits        = core.exp_width_bits;
            exp_half_period_pclk  = core.exp_half_period_pclk;
            exp_sclk_cycles       = core.exp_sclk_cycles;
            exp_sclk_edges        = core.exp_sclk_edges;
            exp_delay_half_cycles = core.exp_delay_half_cycles;

            exp_mosi_bits.delete();
            for (int k = 0; k < core.exp_mosi_bits.size(); k = k + 1)
                exp_mosi_bits.push_back(core.exp_mosi_bits[k]);

            exp_miso_bits.delete();
            for (int m = 0; m < core.exp_miso_bits.size(); m = m + 1)
                exp_miso_bits.push_back(core.exp_miso_bits[m]);
        end
    endtask

    function automatic bit [31:0] mask_by_width(input bit [31:0] data);
        begin
            case (ctrl_width)
                2'b00: mask_by_width = {24'h0, data[7:0]};
                2'b01: mask_by_width = {16'h0, data[15:0]};
                2'b10: mask_by_width = data;
                default: mask_by_width = data;
            endcase
        end
    endfunction

    // ------------------------------------------------------------
    // Reference APB write
    // Call this whenever the test writes to the DUT via APB.
    // ------------------------------------------------------------
    task apb_write(input bit [7:0] addr,
                   input bit [31:0] data);
        begin
            sync_to_submodels();
            regfile.apb_write(addr, data, core.exp_busy);
            sync_from_submodels();
        end
    endtask

    // Friendly aliases
    task write_ctrl(input bit [31:0] data);
        apb_write(`APB_CTRL, data);
    endtask

    task write_clk_div(input bit [31:0] data);
        apb_write(`APB_CLK_DIV, data);
    endtask

    task write_ss_ctrl(input bit [31:0] data);
        apb_write(`APB_SS_CTRL, data);
    endtask

    task write_int_en(input bit [31:0] data);
        apb_write(`APB_INT_EN, data);
    endtask

    task write_int_stat(input bit [31:0] data);
        apb_write(`APB_INT_STAT, data);
    endtask

    task write_delay(input bit [31:0] data);
        apb_write(`APB_DELAY, data);
    endtask

    task write_tx_data(input bit [31:0] data);
        apb_write(`APB_TX_DATA, data);
    endtask

    // ------------------------------------------------------------
    // Reference APB read
    // Call this if you want the model to update RX FIFO pop state.
    // ------------------------------------------------------------
    task apb_read(input bit [7:0] addr,
                  output bit [31:0] expected);
        begin
            sync_to_submodels();
            regfile.apb_read(addr, expected, core.exp_busy);
            sync_from_submodels();
        end
    endtask
    task predict_transfer(input bit [31:0] miso_data);

        bit [31:0] tx_word;
        bit [31:0] rx_word;
        bit        tx_valid;

        begin
            sync_to_submodels();

            // Latch core config at transfer start.
            core.latch_config(
                regfile.ctrl_en,
                regfile.ctrl_mstr,
                regfile.ctrl_mode,
                regfile.ctrl_lsb_first,
                regfile.ctrl_loopback,
                regfile.ctrl_width,
                regfile.clk_div,
                regfile.delay_cfg
            );

            // Pop TX word as the real core does at transfer start.
            regfile.core_pop_tx(tx_word, tx_valid, 1'b1);

            if (!tx_valid) begin
                $display("[SCOREBOARD_ERROR] predict_transfer called but expected TX FIFO is empty");
                error_count++;
                sync_from_submodels();
                return;
            end

            pred_tx_data = mask_by_width(tx_word);
            pred_tx_byte = pred_tx_data[7:0];

            // Core predicts SPI transfer.
            core.predict_transfer(tx_word, miso_data, rx_word);

            pred_rx_data = rx_word;
            pred_rx_byte = rx_word[7:0];

            // Push RX into regfile and set transfer done.
            regfile.core_push_rx(rx_word, 1'b1);
            regfile.core_transfer_done(1'b0);

            sync_from_submodels();
        end
    endtask

    // ------------------------------------------------------------
    // Old compatibility predictor
    // This keeps old sanity tests compiling.
    // ------------------------------------------------------------
    task predict_single_byte(input bit [7:0] tx_byte,
                             input bit [7:0] miso_pattern,
                             input bit       loopback);
        begin
            pred_tx_byte = tx_byte;
            pred_rx_byte = loopback ? tx_byte : miso_pattern;

            pred_tx_data = {24'h0, tx_byte};
            pred_rx_data = {24'h0, pred_rx_byte};

            // Also prepare expected RX FIFO for check_rx().
            sync_to_submodels();
            regfile.rx_fifo.push_back(pred_rx_data);
            sync_from_submodels();
        end
    endtask

    // ------------------------------------------------------------
    // Check RX_DATA.
    // This pops the reference RX FIFO, just like an APB RX_DATA read
    // pops the DUT RX FIFO.
    // ------------------------------------------------------------
    task check_rx(input bit [31:0] observed);

        bit [31:0] expected;

        begin
            sync_to_submodels();
            regfile.apb_read(`APB_RX_DATA, expected, core.exp_busy);
            sync_from_submodels();

            if (observed !== expected) begin
                $display("[SCOREBOARD_ERROR] RX_DATA mismatch: expected=0x%08h observed=0x%08h",
                         expected, observed);
                error_count++;
            end
        end
    endtask

    // ------------------------------------------------------------
    // Generic register check
    // ------------------------------------------------------------
    task check_reg(input string name,
                   input bit [31:0] expected,
                   input bit [31:0] observed);
        begin
            if (observed !== expected) begin
                $display("[SCOREBOARD_ERROR] %s mismatch: expected=0x%08h observed=0x%08h",
                         name, expected, observed);
                error_count++;
            end
        end
    endtask

    // ------------------------------------------------------------
    // Check APB read against reference model.
    // when test reads from the DUT and wants the model
    // to generate expected PRDATA.
    // ------------------------------------------------------------
    task check_apb_read(input bit [7:0] addr,
                        input bit [31:0] observed,
                        input string name = "APB_READ");
        bit [31:0] expected;

        begin
            apb_read(addr, expected);

            if (observed !== expected) begin
                $display("[SCOREBOARD_ERROR] %s addr=0x%02h expected=0x%08h observed=0x%08h",
                         name, addr, expected, observed);
                error_count++;
            end
        end
    endtask


    task check_status(input bit [31:0] observed);
        bit [31:0] expected;

        begin
            sync_to_submodels();
            expected = regfile.get_status_word(core.exp_busy);
            sync_from_submodels();

            if (observed !== expected) begin
                $display("[SCOREBOARD_ERROR] STATUS mismatch: expected=0x%08h observed=0x%08h",
                         expected, observed);
                error_count++;
            end
        end
    endtask

    task check_int_stat(input bit [31:0] observed);
        bit [31:0] expected;

        begin
            sync_to_submodels();
            expected = regfile.get_int_stat_word();
            sync_from_submodels();

            if (observed !== expected) begin
                $display("[SCOREBOARD_ERROR] INT_STAT mismatch: expected=0x%08h observed=0x%08h",
                         expected, observed);
                error_count++;
            end
        end
    endtask

    task check_irq(input bit observed);
        begin
            sync_to_submodels();

            if (observed !== regfile.exp_IRQ) begin
                $display("[SCOREBOARD_ERROR] IRQ mismatch: expected=%0b observed=%0b int_stat=%05b int_en=%05b",
                         regfile.exp_IRQ, observed, regfile.int_stat, regfile.int_en);
                error_count++;
            end

            sync_from_submodels();
        end
    endtask

    task check_ss_n(input bit [3:0] observed);
        begin
            sync_to_submodels();

            if (observed !== regfile.exp_SS_n) begin
                $display("[SCOREBOARD_ERROR] SS_n mismatch: expected=%04b observed=%04b",
                         regfile.exp_SS_n, observed);
                error_count++;
            end

            sync_from_submodels();
        end
    endtask

    task check_sclk_idle(input bit observed_sclk);
        bit expected;

        begin
            sync_to_submodels();

            expected = regfile.ctrl_mode[1];

            if (observed_sclk !== expected) begin
                $display("[SCOREBOARD_ERROR] SCLK idle mismatch: expected=%0b observed=%0b mode=%02b",
                         expected, observed_sclk, regfile.ctrl_mode);
                error_count++;
            end

            sync_from_submodels();
        end
    endtask

    // ------------------------------------------------------------
    // Check PREADY / PSLVERR
    // ------------------------------------------------------------
    task check_apb_handshake_outputs(input bit observed_pready,
                                     input bit observed_pslverr);
        begin
            if (observed_pready !== 1'b1) begin
                $display("[SCOREBOARD_ERROR] PREADY mismatch: expected=1 observed=%0b",
                         observed_pready);
                error_count++;
            end

            if (observed_pslverr !== 1'b0) begin
                $display("[SCOREBOARD_ERROR] PSLVERR mismatch: expected=0 observed=%0b",
                         observed_pslverr);
                error_count++;
            end
        end
    endtask

    // ------------------------------------------------------------
    // Check expected SCLK divider result.
    // checks the expected half-period in PCLK cycles.
    // ------------------------------------------------------------
    task check_sclk_half_period(input int observed_half_period);
        int expected_half;

        begin
            sync_to_submodels();
            expected_half = regfile.clk_div + 1;

            if (observed_half_period != expected_half) begin
                $display("[SCOREBOARD_ERROR] SCLK half-period mismatch: expected=%0d observed=%0d clk_div=%0d",
                         expected_half, observed_half_period, regfile.clk_div);
                error_count++;
            end

            sync_from_submodels();
        end
    endtask

endclass

`endif 