// =============================================================================
// stim_lib.sv  (SV-only starter scaffold)
// -----------------------------------------------------------------------------
// Reusable randomisable transaction classes. Tests `new` these, call
// `randomize()`, and drive the resulting fields through the APB master BFM.
//
// NOTE: The scaffold only defines a single spi_txn class; students should
// add per-test variants as their coverage goals require.
// =============================================================================
/*
`ifndef SPI_STIM_LIB_SV
`define SPI_STIM_LIB_SV

class spi_txn;
    rand bit [1:0]  mode;       // {CPOL, CPHA}
    rand bit        lsb_first;
    rand bit [1:0]  width;      // 00=8, 01=16, 10=32
    rand bit [15:0] clk_div;
    rand bit [7:0]  delay_cfg;
    rand bit [31:0] tx_data;
    rand bit        loopback;

    constraint c_width_legal  { width inside {[0:2]}; }
    constraint c_clk_div_sane { clk_div inside {[0:2048]}; }
    constraint c_delay_sane   { delay_cfg inside {[0:31]}; }

    function string sprint();
        return $sformatf("mode=%0d lsb=%0b width=%0d div=%0d delay=%0d tx=0x%08h lb=%0b",
                         mode, lsb_first, width, clk_div, delay_cfg, tx_data, loopback);
    endfunction
endclass

`endif // SPI_STIM_LIB_SV


*/
// =============================================================================
// stim_lib.sv  (SV-only)
// -----------------------------------------------------------------------------
// Reusable randomizable transaction classes.
// Tests `new` these, call randomize(), optionally add inline constraints,
// and drive the resulting fields through the APB master BFM.
// =============================================================================

`ifndef SPI_STIM_LIB_SV
`define SPI_STIM_LIB_SV

class spi_txn;

    rand bit [1:0]  mode;        // {CPOL, CPHA}
    rand bit        lsb_first;
    rand bit [1:0]  width;       // 00=8, 01=16, 10=32, 11=reserved/illegal
    rand bit [15:0] clk_div;
    rand bit [7:0]  delay_cfg;
    rand bit [31:0] tx_data;
    rand bit [31:0] miso_data;
    rand bit        loopback;

    // ------------------------------------------------------------
    // Default legal transaction constraints
    // ------------------------------------------------------------
    constraint c_width_legal {
        width inside {2'b00, 2'b01, 2'b10};
    }

    // Weighted SPI modes. All modes reachable.
    constraint c_mode_dist {
        mode dist {
            2'b00 := 25,
            2'b01 := 25,
            2'b10 := 25,
            2'b11 := 25
        };
    }

    // MSB/LSB should both appear.
    constraint c_first_dist {
        lsb_first dist {
            1'b0 := 50,
            1'b1 := 50
        };
    }

    // Width distribution. All legal widths appear.
    constraint c_width_dist {
        width dist {
            2'b00 := 35,    // 8-bit
            2'b01 := 30,    // 16-bit
            2'b10 := 35     // 32-bit
        };
    }

    // CLK_DIV coverage:
    // Required corners: 0, 1, 2, 3, 255, 1024, 65535
    // plus full-range random values.
    constraint c_clk_div_sane { clk_div inside {[0:2048]}; }
    // DELAY coverage:
    // Required bins: 0, 1, large >=128
    constraint c_delay_dist {
        delay_cfg dist {
            8'd0          := 35,
            8'd1          := 25,
            [8'd2:8'd31]  := 20,
            [8'd32:8'd127] := 10,
            [8'd128:8'd255] := 10
        };
    }

    // Loopback both on/off.
    constraint c_loopback_dist {
        loopback dist {
            1'b0 := 60,
            1'b1 := 40
        };
    }

    function string sprint();
        return $sformatf(
            "mode=%0d lsb=%0b width=%0d div=%0d delay=%0d tx=0x%08h miso=0x%08h lb=%0b",
            mode,
            lsb_first,
            width,
            clk_div,
            delay_cfg,
            tx_data,
            miso_data,
            loopback
        );
    endfunction

endclass


// -----------------------------------------------------------------------------
// Optional negative transaction class.
// Use only in error_injection_test if you want WIDTH=2'b11.
// Do NOT use this in normal randomized tests because your regfile SVA has
// a_ctrl_width_not_reserved_when_enabled.
// -----------------------------------------------------------------------------
class spi_illegal_width_txn extends spi_txn;

    constraint c_width_illegal {
        width == 2'b11;
    }

endclass

`endif // SPI_STIM_LIB_SV
