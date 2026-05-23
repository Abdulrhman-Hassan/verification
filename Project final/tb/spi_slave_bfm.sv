// =============================================================================
// spi_slave_bfm.sv  (SV-only)
// -----------------------------------------------------------------------------
// SPI slave responder.
// Edge-driven by SCLK so MISO changes on the correct launch edge.
// =============================================================================

`ifndef SPI_SLAVE_BFM_SV
`define SPI_SLAVE_BFM_SV
`timescale 1ns/1ps

module spi_slave_bfm (
    spi_if spi,

    input  logic [1:0]  mode,        // {CPOL, CPHA}
    input  logic [1:0]  width,       // 00=8-bit, 01=16-bit, 10=32-bit
    input  logic        lsb_first,   // 0=MSB-first, 1=LSB-first
    input  logic [31:0] miso_word
);

    int bit_count;
    int bit_pos;
    int bits_driven;

    wire cpha   = mode[0];
    wire ss_act = (spi.ss_n != 4'hF);

    function automatic int get_bit_count(input logic [1:0] width_f);
        begin
            case (width_f)
                2'b00: get_bit_count = 8;
                2'b01: get_bit_count = 16;
                2'b10: get_bit_count = 32;
                default: get_bit_count = 8;
            endcase
        end
    endfunction

    function automatic int get_first_bit_pos(
        input logic [1:0] width_f,
        input logic       lsb_first_f
    );
        int nbits;
        begin
            nbits = get_bit_count(width_f);

            if (lsb_first_f)
                get_first_bit_pos = 0;
            else
                get_first_bit_pos = nbits - 1;
        end
    endfunction

    function automatic int get_next_bit_pos(
        input int         current_pos,
        input logic [1:0] width_f,
        input logic       lsb_first_f
    );
        int nbits;
        begin
            nbits = get_bit_count(width_f);

            if (lsb_first_f) begin
                if (current_pos == nbits - 1)
                    get_next_bit_pos = 0;
                else
                    get_next_bit_pos = current_pos + 1;
            end
            else begin
                if (current_pos == 0)
                    get_next_bit_pos = nbits - 1;
                else
                    get_next_bit_pos = current_pos - 1;
            end
        end
    endfunction

    task automatic preload_first_bit;
        int first_pos;
        begin
            bit_count = get_bit_count(width);
            first_pos = get_first_bit_pos(width, lsb_first);
            bit_pos   = first_pos;

            // For CPHA=0, first bit must already be valid before first sample edge.
            // For CPHA=1, this is harmless because first launch edge drives it again.
            spi.miso = miso_word[first_pos];

            if (cpha == 1'b0)
                bits_driven = 1;
            else
                bits_driven = 0;
        end
    endtask

    task automatic drive_next_bit;
        int next_pos;
        begin
            if (!ss_act)
                return;

            if (bits_driven == 0) begin
                bit_pos = get_first_bit_pos(width, lsb_first);
                spi.miso = miso_word[bit_pos];
                bits_driven = 1;
            end
            else if (bits_driven < bit_count) begin
                next_pos = get_next_bit_pos(bit_pos, width, lsb_first);
                bit_pos = next_pos;
                spi.miso = miso_word[next_pos];
                bits_driven = bits_driven + 1;
            end
        end
    endtask

    initial begin
        spi.miso     = 1'b0;
        bit_count    = 8;
        bit_pos      = 7;
        bits_driven  = 0;
    end

    always @(spi.ss_n or mode or width or lsb_first or miso_word) begin
        preload_first_bit();
    end

    // Mode 0: launch falling, sample rising
    // Mode 1: launch rising,  sample falling
    // Mode 2: launch rising,  sample falling
    // Mode 3: launch falling, sample rising

    always @(posedge spi.sclk) begin
        if (ss_act) begin
            if (mode == 2'b01 || mode == 2'b10)
                drive_next_bit();
        end
    end

    always @(negedge spi.sclk) begin
        if (ss_act) begin
            if (mode == 2'b00 || mode == 2'b11)
                drive_next_bit();
        end
    end

endmodule

`endif // SPI_SLAVE_BFM_SV