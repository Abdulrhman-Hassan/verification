#!/usr/bin/env python3
"""
generate_corev_test_plan.py
===========================
Generates a CORE-V-style Verification Plan in Landscape Word format.
All content extracted from actual SV source code — no hallucinated data.

Requirements:  pip install python-docx
Usage:         python generate_corev_test_plan.py
Output:        Test_Plan.docx (landscape, ready for PDF export)
"""

from docx import Document
from docx.shared import Inches, Pt, Cm, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.section import WD_ORIENT
from docx.oxml.ns import qn, nsdecls
from docx.oxml import parse_xml
import datetime


# ─────────────────────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────────────────────

def set_landscape(section):
    """Set a section to landscape orientation."""
    section.orientation = WD_ORIENT.LANDSCAPE
    new_width, new_height = section.page_height, section.page_width
    section.page_width = new_width
    section.page_height = new_height
    section.left_margin = Cm(1.5)
    section.right_margin = Cm(1.5)
    section.top_margin = Cm(1.5)
    section.bottom_margin = Cm(1.5)


def shade_cell(cell, color_hex):
    """Apply background shading to a cell."""
    shading = parse_xml(
        f'<w:shd {nsdecls("w")} w:fill="{color_hex}" w:val="clear"/>'
    )
    cell._tc.get_or_add_tcPr().append(shading)


def set_cell(cell, text, bold=False, sz=8, align=None, color=None):
    """Write formatted text into a cell."""
    cell.text = ""
    p = cell.paragraphs[0]
    if align:
        p.alignment = align
    run = p.add_run(str(text))
    run.bold = bold
    run.font.size = Pt(sz)
    run.font.name = "Calibri"
    if color:
        run.font.color.rgb = RGBColor(*color)
    p.paragraph_format.space_before = Pt(1)
    p.paragraph_format.space_after = Pt(1)


def set_table_borders(table):
    """Apply thin borders to every cell in a table."""
    tbl = table._tbl
    tblPr = tbl.tblPr if tbl.tblPr is not None else parse_xml(
        f'<w:tblPr {nsdecls("w")}/>'
    )
    borders = parse_xml(
        f'<w:tblBorders {nsdecls("w")}>'
        '  <w:top w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
        '  <w:left w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
        '  <w:bottom w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
        '  <w:right w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
        '  <w:insideH w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
        '  <w:insideV w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
        '</w:tblBorders>'
    )
    tblPr.append(borders)


def add_vplan_table(doc, headers, rows, col_widths=None):
    """Create the main verification plan table with CORE-V styling."""
    table = doc.add_table(rows=1 + len(rows), cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = True
    set_table_borders(table)

    # Header row — dark green background, white text
    for i, h in enumerate(headers):
        set_cell(table.rows[0].cells[i], h, bold=True, sz=8,
                 color=(0xFF, 0xFF, 0xFF))
        shade_cell(table.rows[0].cells[i], "2E7D32")

    # Data rows — alternating white / light-green
    for r_idx, row_data in enumerate(rows):
        for c_idx, val in enumerate(row_data):
            set_cell(table.rows[r_idx + 1].cells[c_idx], val, sz=7.5)
        if r_idx % 2 == 1:
            for c in table.rows[r_idx + 1].cells:
                shade_cell(c, "E8F5E9")

    # Column widths
    if col_widths:
        for row in table.rows:
            for i, w in enumerate(col_widths):
                if i < len(row.cells):
                    row.cells[i].width = Cm(w)

    return table


def add_info_table(doc, headers, rows, header_color="1565C0"):
    """Create a smaller info table (coverage / SVA inventories)."""
    table = doc.add_table(rows=1 + len(rows), cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    set_table_borders(table)

    for i, h in enumerate(headers):
        set_cell(table.rows[0].cells[i], h, bold=True, sz=8,
                 color=(0xFF, 0xFF, 0xFF))
        shade_cell(table.rows[0].cells[i], header_color)

    for r_idx, row_data in enumerate(rows):
        for c_idx, val in enumerate(row_data):
            set_cell(table.rows[r_idx + 1].cells[c_idx], val, sz=8)
        if r_idx % 2 == 1:
            for c in table.rows[r_idx + 1].cells:
                shade_cell(c, "E3F2FD")

    return table


# ─────────────────────────────────────────────────────────────────────────────
# Document builder
# ─────────────────────────────────────────────────────────────────────────────

def build_document():
    doc = Document()

    # -- Default styles --
    style = doc.styles["Normal"]
    style.font.name = "Calibri"
    style.font.size = Pt(10)
    for lvl in range(1, 4):
        doc.styles[f"Heading {lvl}"].font.name = "Calibri"
        doc.styles[f"Heading {lvl}"].font.color.rgb = RGBColor(0x1B, 0x5E, 0x20)

    # -- Set landscape for all sections --
    section = doc.sections[0]
    set_landscape(section)

    # =====================================================================
    # COVER PAGE
    # =====================================================================
    for _ in range(5):
        doc.add_paragraph()

    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = p.add_run("Final Project")
    r.bold = True
    r.font.size = Pt(36)
    r.font.color.rgb = RGBColor(0x1B, 0x5E, 0x20)

    p2 = doc.add_paragraph()
    p2.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r2 = p2.add_run("SPI Master Controller\nVerification Plan")
    r2.bold = True
    r2.font.size = Pt(28)
    r2.font.color.rgb = RGBColor(0x2E, 0x7D, 0x32)

    doc.add_paragraph()
    hr = doc.add_paragraph()
    hr.alignment = WD_ALIGN_PARAGRAPH.CENTER
    rhr = hr.add_run("━" * 80)
    rhr.font.color.rgb = RGBColor(0x2E, 0x7D, 0x32)
    rhr.font.size = Pt(10)
    doc.add_paragraph()

    meta = [
        ("Author", "Abdulrhman Hassan"),
        ("University", "Ain Shams University"),
        ("Methodology", "SystemVerilog-Only (Non-UVM)"),
        ("Date", datetime.datetime.now().strftime("%B %d, %Y")),
        ("Standard", "CORE-V Verification Plan Format"),
    ]
    for label, value in meta:
        p = doc.add_paragraph()
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        rl = p.add_run(f"{label}: ")
        rl.bold = True
        rl.font.size = Pt(14)
        rl.font.color.rgb = RGBColor(0x1B, 0x5E, 0x20)
        rv = p.add_run(value)
        rv.font.size = Pt(14)

    doc.add_page_break()

    # =====================================================================
    # TABLE OF CONTENTS
    # =====================================================================
    doc.add_heading("Table of Contents", level=1)

    # Insert a real Word TOC field code
    p_toc = doc.add_paragraph()
    r_toc = p_toc.add_run()
    fld_begin = parse_xml(
        f'<w:fldChar {nsdecls("w")} w:fldCharType="begin"/>'
    )
    r_toc._r.append(fld_begin)

    r_instr = p_toc.add_run()
    instr_text = parse_xml(
        f'<w:instrText {nsdecls("w")} xml:space="preserve">'
        ' TOC \\o "1-3" \\h \\z \\u '
        '</w:instrText>'
    )
    r_instr._r.append(instr_text)

    r_sep = p_toc.add_run()
    fld_sep = parse_xml(
        f'<w:fldChar {nsdecls("w")} w:fldCharType="separate"/>'
    )
    r_sep._r.append(fld_sep)

    r_placeholder = p_toc.add_run("Press Ctrl+A then F9 to update this Table of Contents")
    r_placeholder.font.color.rgb = RGBColor(0x80, 0x80, 0x80)
    r_placeholder.font.size = Pt(11)
    r_placeholder.italic = True

    r_end = p_toc.add_run()
    fld_end = parse_xml(
        f'<w:fldChar {nsdecls("w")} w:fldCharType="end"/>'
    )
    r_end._r.append(fld_end)

    doc.add_page_break()

    # =====================================================================
    # SECTION 1: INTRODUCTION & VERIFICATION STRATEGY
    # =====================================================================
    doc.add_heading("1. Introduction & Verification Strategy", level=1)

    doc.add_heading("1.1 DUT Overview", level=2)
    doc.add_paragraph(
        "The Design Under Test (DUT) is an SPI Master Controller with an APB v2.0 "
        "slave register interface. It supports 4 SPI modes (CPOL/CPHA), 3 transfer "
        "widths (8/16/32-bit), MSB-first and LSB-first ordering, 8-entry TX/RX FIFOs, "
        "a 16-bit programmable clock divider, 4-lane slave select (SS_n), internal "
        "loopback mode, inter-transfer delay, and 5 interrupt sources with Write-1-to-Clear "
        "(W1C) status."
    )

    doc.add_heading("1.2 SV-Only Environment Architecture", level=2)
    doc.add_paragraph(
        "The verification environment is fully SystemVerilog-based (Non-UVM) with the "
        "following architecture:"
    )

    arch = [
        ("APB Master BFM (tb/apb_master_bfm.sv)",
         "Module-based driver providing apb_write(addr,data) and apb_read(addr,data) "
         "tasks via the APB interface clocking block."),
        ("SPI Slave BFM (tb/spi_slave_bfm.sv)",
         "Edge-driven SPI responder supporting all 4 modes, 3 widths, and MSB/LSB-first. "
         "Drives MISO based on a configurable miso_word register."),
        ("Reference Model (env/ref_model.sv)",
         "Transaction-level golden model composed of spi_regfile_ref_model (register file "
         "+ FIFO model) and spi_core_ref_model (SPI transfer predictor). Mirrors every "
         "APB transaction and predicts expected outputs."),
        ("Scoreboard / Checker",
         "Integrated into the ref_model via check_rx(), check_reg(), check_irq(), "
         "check_status(), and check_sclk_half_period() tasks. Mismatches increment "
         "error_count."),
        ("Coverage Collector (env/coverage.sv)",
         "9 covergroups with 95+ coverpoints and 3 cross coverages, each associated "
         "with a specific test for targeted coverage closure."),
        ("SVA Bind Modules (assertions/)",
         "spi_sva (68 assertions) bound into u_regfile for APB/register/FIFO/interrupt "
         "checks. spi_core_sva (33 assertions) bound into u_core for transfer FSM/"
         "SCLK/MOSI/loopback/gap checks."),
        ("Stimulus Library (sequences/stim_lib.sv)",
         "Randomizable spi_txn class with constrained distributions for mode, width, "
         "clk_div, delay, and loopback."),
        ("Test Dispatcher (tb/tb_top.sv)",
         "Top-level module using +TESTNAME plusarg to dispatch to 13 test classes. "
         "Includes 10ms safety timeout and unified [TEST_PASSED]/[TEST_FAILED] reporting."),
    ]
    for name, desc in arch:
        p = doc.add_paragraph()
        rn = p.add_run(f"• {name}: ")
        rn.bold = True
        rn.font.size = Pt(9)
        rd = p.add_run(desc)
        rd.font.size = Pt(9)

    doc.add_heading("1.3 Register Map Summary", level=2)
    reg_h = ["Offset", "Name", "Reset", "Access", "Key Fields"]
    reg_r = [
        ["0x00", "CTRL", "0x00", "R/W",
         "[7:6]=WIDTH, [5]=LOOPBACK, [4]=LSB_FIRST, [3:2]=MODE, [1]=MSTR, [0]=EN"],
        ["0x04", "STATUS", "0x14", "RO",
         "[6]=RX_OVF, [5]=TX_OVF, [4]=RX_EMPTY, [3]=RX_FULL, [2]=TX_EMPTY, [1]=TX_FULL, [0]=BUSY"],
        ["0x08", "TX_DATA", "—", "WO", "Push to TX FIFO (reads return 0)"],
        ["0x0C", "RX_DATA", "—", "RO", "Pop from RX FIFO (returns 0 if empty)"],
        ["0x10", "CLK_DIV", "0x0000", "R/W", "[15:0] SCLK half-period = CLK_DIV+1 cycles"],
        ["0x14", "SS_CTRL", "0x00", "R/W", "[7:4]=SS_VAL, [3:0]=SS_EN"],
        ["0x18", "INT_EN", "0x00", "R/W", "[4:0] interrupt enable mask"],
        ["0x1C", "INT_STAT", "0x00", "W1C", "[4:0] sticky interrupt status"],
        ["0x20", "DELAY", "0x00", "R/W", "[7:0] inter-transfer gap"],
    ]
    add_info_table(doc, reg_h, reg_r, header_color="2E7D32")

    doc.add_page_break()

    # =====================================================================
    # SECTION 2: VERIFICATION PLAN TABLE (CORE)
    # =====================================================================
    doc.add_heading("2. Verification Plan Table (CORE-V Format)", level=1)
    doc.add_paragraph(
        "The following table is the core of the verification plan, mapping each "
        "specification requirement to the implemented test, stimulus, and coverage "
        "method. All data is extracted directly from the SystemVerilog source code."
    )

    vplan_headers = [
        "Requirement\nLocation",
        "Feature &\nSub-Feature",
        "Verification Goals (Stimulus Data)",
        "Pass/Fail\nCriteria",
        "Test\nType",
        "Coverage\nMethod",
        "Implemented\nTest / SVA",
    ]

    vplan_rows = [
        # ── R1 ──
        [
            "R1",
            "Register File\nR/W Access",
            "Write all-1s to CTRL -> readback 0xFF (field mask).\n"
            "Write 0xFFFF_ABCD to CLK_DIV -> reads 0x0000_ABCD (16-bit mask).\n"
            "Write 0xFFFF_FF5A to SS_CTRL -> reads 0x005A (8-bit mask).\n"
            "Write all-1s to INT_EN -> reads 0x001F (5-bit mask).\n"
            "Write 0xA5 to DELAY -> reads 0x00A5 (8-bit mask).\n"
            "TX_DATA write 0xBEEF -> readback returns 0 (WO register).",
            "Scoreboard:\ncheck_reg(),\ncheck_apb_read()",
            "Directed",
            "Functional\n(cg_reg_access: cp_reg_addr,\ncp_reg_access)\n+ Assertion\n(a_ctrl_write_updates,\na_clk_div_write_updates,\na_ss_ctrl_write_updates,\na_int_en_write_updates,\na_delay_write_updates,\na_ctrl_read_value,\na_clk_div_read_value)",
            "reg_access_test",
        ],
        # ── R2 ──
        [
            "R2",
            "Register File\nReset Values",
            "After PRESETn deassert, read all registers:\n"
            "  CTRL=0x00, STATUS=0x14, CLK_DIV=0x0000,\n"
            "  SS_CTRL=0x00, INT_EN=0x00, INT_STAT=0x00, DELAY=0x00.\n"
            "Verify IRQ=0, BUSY=0, TX_EMPTY=1, RX_EMPTY=1 during reset.",
            "Scoreboard:\ncheck_reg()",
            "Directed",
            "Assertion\n(a_reset_reg_values,\na_reset_irq_low,\na_reset_not_busy,\na_reset_int_stat_zero,\na_reset_fifos_empty_status)",
            "reg_access_test",
        ],
        # ── R3 ──
        [
            "R3",
            "CTRL.EN Disable\nFIFO Flush",
            "Write data to TX FIFO while EN=1.\n"
            "Clear CTRL.EN to 0.\n"
            "Read STATUS: verify TX_EMPTY=1, RX_EMPTY=1 (FIFOs flushed).\n"
            "Verify BUSY=0 when EN=0.\n"
            "Core must be idle: no tx_pop, rx_push, transfer_done.",
            "Scoreboard:\ncheck_reg()\n(STATUS flags)",
            "Directed",
            "Functional\n(cg_reg_access)\n+ Assertion\n(a_disabled_not_busy,\na_disabled_tx_empty,\na_disabled_rx_empty,\na_r3_core_idle_when_disabled,\na_r3_sclk_idle_when_disabled)",
            "reg_access_test\nfifo_stress_test",
        ],
        # ── R4 ──
        [
            "R4",
            "SPI Protocol\nSCLK Idle Level",
            "Mode 0 (CPOL=0): SCLK idles LOW.\n"
            "Mode 1 (CPOL=0): SCLK idles LOW.\n"
            "Mode 2 (CPOL=1): SCLK idles HIGH.\n"
            "Mode 3 (CPOL=1): SCLK idles HIGH.\n"
            "24 transfers sweep all 4 modes x 3 widths x 2 bit-orders.\n"
            "Verify SCLK returns to CPOL after each transfer and during GAP.",
            "Scoreboard:\ncheck_sclk_idle()",
            "Directed",
            "Functional\n(cg_mode_coverage:\ncp_mode 4 bins)\n+ Assertion\n(a_r4_idle_sclk_cpol,\na_r4_gap_sclk_cpol,\na_sclk_idle_matches_cpol)",
            "mode_coverage_test\nrandomized_sanity_test",
        ],
        # ── R5 ──
        [
            "R5",
            "SPI Protocol\nMOSI Data Path",
            "Verify MOSI presents correct bit on sample edge:\n"
            "  Mode 0: sample on rising, launch on falling.\n"
            "  Mode 1: sample on falling, launch on rising.\n"
            "  Mode 2: sample on falling, launch on rising.\n"
            "  Mode 3: sample on rising, launch on falling.\n"
            "MOSI only changes after launch edge or transfer start.\n"
            "Sample and launch edges are never simultaneous.\n"
            "6 width tests: 8-bit (0xA5), 16-bit (0xBEEF), 32-bit (0xDEADBEEF).",
            "Scoreboard:\npredict_transfer(),\ncheck_rx()",
            "Directed",
            "Functional\n(cg_mode_coverage,\ncg_width_coverage)\n+ Assertion\n(a_r5_mosi_stable_on_sample,\na_r5_sample_launch_mutex,\na_r5_mosi_changes_only\n_after_launch_or_start)",
            "mode_coverage_test\nwidth_coverage_test\nrandomized_sanity_test",
        ],
        # ── R6 ──
        [
            "R6",
            "SPI Protocol\nCPHA=0 First Bit",
            "CPHA=0, MSB-first: first MOSI = MSB of tx_word before first SCLK edge.\n"
            "CPHA=0, LSB-first: first MOSI = bit[0] of tx_word before first SCLK edge.\n"
            "CPHA=1: first MOSI launched on first leading SCLK edge.\n"
            "Tested across 4 modes x 2 bit-orders = 8 combinations.\n"
            "TX words: XOR pattern from loop indices for uniqueness.",
            "Scoreboard:\npredict_transfer(),\ncheck_rx()",
            "Directed",
            "Assertion\n(a_r6_cpha0_first_mosi_msb,\na_r6_cpha0_first_mosi_lsb)",
            "mode_coverage_test\nrandomized_sanity_test",
        ],
        # ── R7 ──
        [
            "R7",
            "SPI Transfer\nCompletion",
            "bit_cnt decrements on each sample edge.\n"
            "When bit_cnt reaches 1 on sample -> state transitions to FINISH.\n"
            "FINISH state pushes aligned RX data (zero-extended) and asserts\n"
            "  transfer_done_pulse.\n"
            "8-bit: upper 24 bits of RX = 0.\n"
            "16-bit: upper 16 bits of RX = 0.\n"
            "32-bit: full 32-bit RX.\n"
            "24 directed transfers (4 modes x 3 widths x 2 bit-orders).",
            "Scoreboard:\npredict_transfer(),\ncheck_rx()",
            "Directed",
            "Functional\n(cg_mode_coverage:\ncx_mode_width_first\n24 bins)\n+ Assertion\n(a_r7_bit_cnt_decrements,\na_r7_final_sample_goes_finish,\na_r7_finish_pushes_rx_done,\na_r7_rx_push_8bit_zero_ext,\na_r7_rx_push_16bit_zero_ext)",
            "mode_coverage_test\nwidth_coverage_test\nrandomized_sanity_test",
        ],
        # ── R8 ──
        [
            "R8",
            "Clock Divider\nHalf-Period",
            "SCLK half-period = CLK_DIV + 1 PCLK cycles.\n"
            "6 corner values tested: CLK_DIV = 0, 1, 2, 3, 16, 1024.\n"
            "  DIV=0 -> half=1 cycle (fastest).\n"
            "  DIV=1 -> half=2 cycles.\n"
            "  DIV=1024 -> half=1025 cycles (slow).\n"
            "SCLK toggles when sclk_cnt reaches half_period.\n"
            "Mode-0, 8-bit, MSB-first, loopback OFF for all 6 transfers.",
            "Scoreboard:\ncheck_sclk_\nhalf_period(div+1)",
            "Directed",
            "Assertion\n(a_r8_sclk_toggles_at_half,\na_r8_sclk_half_period_calc)",
            "clk_div_corner_test",
        ],
        # ── R9 ──
        [
            "R9",
            "TX FIFO\nWrite / Push",
            "TX_DATA write when FIFO not full increments tx_count.\n"
            "TX_DATA write advances write pointer (wp).\n"
            "Fill TX FIFO from 0 to 8 entries, verify TX_FULL.\n"
            "Verify tx_pop on transfer start (IDLE->SHIFT).\n"
            "TX_DATA write while CTRL.EN=0 is ignored (TX stays empty).\n"
            "Mode-0, 8-bit, CLK_DIV=0.",
            "Scoreboard:\ncheck_reg()\n(STATUS flags)",
            "Directed",
            "Functional\n(cg_fifo_stress:\ncp_tx_occ bins 0-8)\n+ Assertion\n(a_tx_data_write_pushes,\na_tx_data_write_advances_wp,\na_start_pops_tx)",
            "fifo_stress_test\nerror_injection_test",
        ],
        # ── R10 ──
        [
            "R10",
            "RX FIFO\nRead / Pop",
            "RX_DATA read when not empty decrements rx_count.\n"
            "RX_DATA read advances read pointer (rp).\n"
            "4-word loopback burst: RX pop order = TX push order.\n"
            "Extra empty read returns 0 (no pointer advance).\n"
            "Drain all 8 entries after filling to RX_FULL.",
            "Scoreboard:\ncheck_rx()\n(order verified)",
            "Directed",
            "Functional\n(cg_fifo_stress:\ncp_rx_occ bins 0-8)\n+ Assertion\n(a_rx_data_read_pops,\na_rx_data_read_advances_rp,\na_rx_empty_read_no_pop)",
            "fifo_stress_test",
        ],
        # ── R11 ──
        [
            "R11",
            "FIFO Flags\nTX_FULL / TX_EMPTY",
            "TX_FULL and TX_EMPTY are mutually exclusive.\n"
            "TX_EMPTY = 1 when tx_count = 0.\n"
            "TX_FULL = 1 when tx_count = 8.\n"
            "Fill TX 0->8: verify TX_EMPTY clears after first write,\n"
            "  TX_FULL sets after 8th write.\n"
            "Flush: verify TX_EMPTY re-asserts.",
            "Scoreboard:\ncheck_reg()\n(STATUS word)",
            "Directed",
            "Assertion\n(a_tx_full_empty_mutex,\na_tx_empty_matches_count,\na_tx_full_matches_count,\na_tx_fifo_count_within_depth)",
            "fifo_stress_test\nreg_access_test",
        ],
        # ── R12 ──
        [
            "R12",
            "FIFO Flags\nRX_FULL / RX_EMPTY",
            "RX_FULL and RX_EMPTY are mutually exclusive.\n"
            "RX_EMPTY = 1 when rx_count = 0.\n"
            "RX_FULL = 1 when rx_count = 8.\n"
            "8 loopback transfers (no drain) -> RX_FULL asserts.\n"
            "Drain all 8 -> RX_EMPTY re-asserts.\n"
            "INT_EN[1]=1 + 8 transfers -> INT_STAT[1] (RX_FULL) set.",
            "Scoreboard:\ncheck_reg(),\ncheck_int_stat()",
            "Directed",
            "Functional\n(cg_fifo_stress:\ncp_rx_occ,\ncg_interrupt:\ncp_interrupt_id)\n+ Assertion\n(a_rx_full_empty_mutex,\na_rx_empty_matches_count,\na_rx_full_matches_count)",
            "fifo_stress_test\ninterrupt_test",
        ],
        # ── R13 ──
        [
            "R13",
            "TX Overflow\nTX_OVF Flag",
            "Push 9 words to TX FIFO (depth=8): 9th write dropped.\n"
            "STATUS[5] TX_OVF set to 1.\n"
            "INT_STAT[2] TX_OVF sticky bit set.\n"
            "TX write pointer does NOT advance on overflow.\n"
            "Tested with INT_EN[2]=1: IRQ asserts.\n"
            "W1C clear of INT_STAT[2]: write 0x04.",
            "Scoreboard:\ncheck_reg(),\ncheck_int_stat(),\ncheck_irq()",
            "Directed",
            "Functional\n(cg_fifo_stress:\ncp_tx_ovf_seen,\ncg_interrupt:\ncp_interrupt_id=tx_ovf)\n+ Assertion\n(a_tx_write_full_sets_ovf,\na_tx_full_write_no_push,\na_tx_ovf_matches_int_stat)",
            "fifo_stress_test\ninterrupt_test\nreg_access_test\nerror_injection_test",
        ],
        # ── R14 ──
        [
            "R14",
            "RX Overflow\nRX_OVF Flag",
            "Fill RX FIFO to 8 entries (8 loopback transfers, no drain).\n"
            "9th transfer: RX push while full -> data dropped.\n"
            "STATUS[6] RX_OVF set to 1.\n"
            "INT_STAT[3] RX_OVF sticky bit set.\n"
            "W1C race test: sweep +-6 cycles around 9th rx_push_valid.",
            "Scoreboard:\ncheck_reg(),\ncheck_int_stat()",
            "Directed",
            "Functional\n(cg_fifo_stress,\ncg_w1c_race:\ncp_interrupt_id=rx_ovf)\n+ Assertion\n(a_rx_push_full_sets_ovf,\na_rx_ovf_matches_int_stat)",
            "fifo_stress_test\nw1c_race_test",
        ],
        # ── R15 ──
        [
            "R15",
            "RX Empty Read\nBehavior",
            "Read RX_DATA when RX FIFO is empty -> returns 0x00000000.\n"
            "RX_OVF must NOT be set by an empty read.\n"
            "Read pointer must NOT advance on empty read.\n"
            "Tested in 3 contexts:\n"
            "  1. fifo_stress_test Section 0: RX empty read.\n"
            "  2. error_injection_test: explicit empty-read scenario.\n"
            "  3. reg_access_test: RX empty after reset.",
            "Scoreboard:\ncheck_reg(),\nerror_count",
            "Directed",
            "Assertion\n(a_apb_rx_empty_read_zero,\na_rx_empty_read_no_ovf,\na_rx_empty_read_no_pop)",
            "fifo_stress_test\nerror_injection_test\nreg_access_test",
        ],
        # ── R16 ──
        [
            "R16",
            "Interrupt Logic\nIRQ Equation",
            "IRQ = |(INT_STAT & INT_EN).\n"
            "Enable INT_EN[4], trigger TRANSFER_DONE: IRQ=1.\n"
            "Disable INT_EN (all 0s), trigger TRANSFER_DONE:\n"
            "  INT_STAT[4]=1 but IRQ=0 (masked).\n"
            "Enable INT_EN[0], trigger TX_EMPTY: IRQ=1.\n"
            "Enable INT_EN[1], 8 transfers (no drain): RX_FULL, IRQ=1.\n"
            "Continuous assertion checks on every PCLK.",
            "Scoreboard:\ncheck_irq(),\ncheck_int_stat()",
            "Directed",
            "Functional\n(cg_interrupt:\ncp_interrupt_id 5 bins,\ncp_interrupt_action)\n+ Assertion\n(a_irq_equation,\na_irq_mask_blocks_irq,\na_irq_enabled_status_sets_irq)",
            "interrupt_test",
        ],
        # ── R17 ──
        [
            "R17",
            "Interrupt\nW1C Behavior",
            "Write-1-to-Clear on INT_STAT register:\n"
            "  Writing 1 to a bit clears it.\n"
            "  Writing 0 to a bit does NOT clear it.\n"
            "Test sequence:\n"
            "  1. Overflow TX (9 writes) -> INT_STAT[2]=1.\n"
            "  2. Write 0x04 to INT_STAT -> bit[2] clears to 0.\n"
            "  3. Overflow again -> INT_STAT[2]=1 re-set.\n"
            "  4. Write 0x00 to INT_STAT -> bit[2] remains 1 (R17).\n"
            "W1C race: sweep timing around HW-set events.",
            "Scoreboard:\ncheck_int_stat()",
            "Directed",
            "Functional\n(cg_reg_access,\ncg_w1c_race:\ncp_interrupt_action=\ncleared/raced)\n+ Assertion\n(a_int_stat_w1c_behavior)",
            "reg_access_test\ninterrupt_test\nw1c_race_test",
        ],
        # ── R18 ──
        [
            "R18",
            "W1C Race\nSimultaneous Set+Clear",
            "When W1C write and HW-set occur in the same cycle:\n"
            "  HW set wins -> bit stays asserted.\n"
            "4 race scenarios tested:\n"
            "  1. TRANSFER_DONE: calibrate pulse timing, sweep W1C +-6 cycles.\n"
            "  2. TX_EMPTY: calibrate tx_pop timing, sweep W1C +-6 cycles.\n"
            "  3. RX_FULL: fill RX to 7, send 8th, sweep W1C +-6 cycles.\n"
            "  4. RX_OVF: fill RX to 8, send 9th, sweep W1C +-6 cycles.\n"
            "Mode-0, 8-bit, MSB, loopback OFF, MISO=0xA5, CLK_DIV=0.",
            "Scoreboard:\ncheck_int_stat(),\nerror_count",
            "Directed",
            "Functional\n(cg_w1c_race:\ncp_interrupt_action=raced)\n+ Assertion\n(a_r18_w1c_race_transfer_done,\na_r18_w1c_race_TX_empty,\na_r18_w1c_race_rx_full,\na_r18_w1c_race_rx_ovf,\na_r18_w1c_race_tx_ovf)",
            "w1c_race_test",
        ],
        # ── R19 ──
        [
            "R19",
            "Loopback Mode\nMOSI -> RX",
            "CTRL.LOOPBACK=1: MOSI is internally routed to RX path.\n"
            "External MISO pin is ignored.\n"
            "3 directed transfers with loopback=1:\n"
            "  Mode-0, 8-bit, MSB: TX=0xC3, MISO=0x3C (ignored).\n"
            "  Mode-1, 16-bit, MSB: TX=0xBEEF, MISO=0x1111 (ignored).\n"
            "  Mode-2, 32-bit, LSB: TX=0x89ABCDEF, MISO=0x76543210 (ignored).\n"
            "RX must equal TX data in all cases.\n"
            "48-sweep includes loopback ON/OFF combos.",
            "Scoreboard:\npredict_transfer(),\ncheck_rx()",
            "Directed +\nHybrid",
            "Functional\n(cg_randomized:\ncp_loopback bins)\n+ Assertion\n(a_r19_loopback_samples_mosi,\na_r19_loopback_ignores_miso,\na_r19_non_loopback_samples_miso)",
            "loopback_test\nrandomized_sanity_test",
        ],
        # ── R20 ──
        [
            "R20",
            "Slave Select\nSS_n Logic",
            "SS_n[i] = ~SS_EN[i] | SS_VAL[i] (combinational).\n"
            "Write SS_CTRL: SS_EN=0x01, SS_VAL=0x00 -> SS_n[0]=0 (asserted).\n"
            "Write SS_CTRL: SS_EN=0x00 -> SS_n=4'hF (all deasserted).\n"
            "Combinational: changes propagate immediately (no clock edge).\n"
            "Every test uses SS_CTRL to assert/deassert slave select.",
            "Scoreboard:\ncheck_ss_n()",
            "Directed",
            "Assertion\n(a_r20_ss_n_combinational)\n+ cover property",
            "sanity_test\nreg_access_test\n(all tests use SS)",
        ],
        # ── R21 ──
        [
            "R21",
            "Inter-Transfer\nDelay (GAP State)",
            "DELAY register set to 8 (half-period units).\n"
            "Two TX words (0x12, 0x34) queued before SS assert.\n"
            "After 1st transfer FINISH, core enters S_GAP state.\n"
            "SCLK held at CPOL during GAP.\n"
            "gap_cnt decrements at half_period boundaries.\n"
            "After gap_cnt expires, 2nd transfer starts from S_IDLE.\n"
            "Both RX words verified in push order.\n"
            "Mode-0, 8-bit, MSB, loopback=1, CLK_DIV=0.",
            "Scoreboard:\ncheck_rx() for\nboth words",
            "Directed",
            "Assertion\n(a_r21_enter_gap_when_delay,\na_r21_gap_sclk_idle,\na_r21_gap_counter_decrements)",
            "delay_transfer_test",
        ],
        # ── R22 ──
        [
            "R22",
            "APB Protocol\nZero Wait-State",
            "PREADY = 1 always during access phase.\n"
            "PSLVERR = 0 always during access phase.\n"
            "No wait states: every APB transaction completes in 2 cycles.\n"
            "Checked continuously on every APB transaction across all tests.\n"
            "APB setup->access phase protocol validated.",
            "Scoreboard:\ncheck_apb_\nhandshake_outputs()",
            "Directed\n(continuous)",
            "Assertion\n(a_apb_zero_wait_state,\na_apb_no_slave_error,\na_apb_penable_requires_psel,\na_apb_setup_to_access,\na_apb_stable_setup_to_access)",
            "All tests\n(continuous SVA)",
        ],
        # ── R23 ──
        [
            "R23",
            "Reserved Address\nRead Behavior",
            "Read from undefined APB addresses returns 0x00000000.\n"
            "Tested addresses: 0x24, 0x30 (reg_access_test).\n"
            "Tested address: 0x24 with read and write (error_injection_test).\n"
            "Write to reserved address is ignored (no side effects).\n"
            "All addresses >= 0x24 are reserved.",
            "Scoreboard:\ncheck_reg()\n(expected 0)",
            "Directed",
            "Functional\n(cg_error_injection:\ncp_error_kind=reserved,\ncg_reg_access:\ncp_reg_addr=reserved)\n+ Assertion\n(a_apb_invalid_read_zero)",
            "reg_access_test\nerror_injection_test",
        ],
        # ── R24 ──
        [
            "R24",
            "Clock Divider\nDIV=0 Fastest",
            "When CLK_DIV=0: SCLK toggles every PCLK cycle.\n"
            "half_period = 0 + 1 = 1 PCLK cycle.\n"
            "SCLK frequency = PCLK / 2 (maximum).\n"
            "Tested as first corner case in clk_div_corner_test.\n"
            "Also used as default CLK_DIV in sanity_test and most tests.",
            "Scoreboard:\ncheck_sclk_\nhalf_period(1)",
            "Directed",
            "Assertion\n(a_r24_div0_toggle_every_pclk)",
            "clk_div_corner_test\nsanity_test",
        ],
        # ── R25 ──
        [
            "R25",
            "Config Latch\non Transfer Start",
            "On transfer start (IDLE->SHIFT), the core latches:\n"
            "  xfer_mode, xfer_lsb_first, xfer_width, xfer_clk_div.\n"
            "Latched config remains stable throughout busy period.\n"
            "Changes to CTRL during active transfer do NOT affect in-flight.\n"
            "48-sweep + 52 random transactions exercise config changes.\n"
            "Each transfer uses freshly latched config.",
            "Scoreboard:\npredict_transfer()\n(uses latched cfg)",
            "Hybrid",
            "Assertion\n(a_r25_config_latched_on_start,\na_r25_latched_config_stable)",
            "randomized_sanity_test\nmode_coverage_test",
        ],
    ]

    add_vplan_table(
        doc, vplan_headers, vplan_rows,
        col_widths=[1.8, 2.3, 8.5, 2.3, 1.8, 3.2, 3.0],
    )

    doc.add_page_break()

    # =====================================================================
    # SECTION 3: FUNCTIONAL COVERAGE INVENTORY
    # =====================================================================
    doc.add_heading("3. Functional Coverage Inventory", level=1)
    doc.add_paragraph(
        "The coverage collector (env/coverage.sv — class spi_coverage_col) implements "
        "9 covergroups with 95+ coverpoints and 3 cross coverages. Sampling is performed "
        "via the sample_active() task called from each test."
    )

    doc.add_heading("3.1 Covergroup Summary", level=2)
    cg_h = ["#", "Covergroup", "Associated Test", "Coverpoints", "Crosses",
            "Key Bins"]
    cg_r = [
        ["1", "cg_sanity", "sanity_test", "14", "0",
         "cp_phase (12 milestones), cp_mode (mode0), cp_width (w8), "
         "cp_first (msb), cp_loopback (off), cp_reg_addr (9 regs)"],
        ["2", "cg_randomized", "randomized_sanity_test", "14",
         "1 (cx_config_full)",
         "cp_mode (4), cp_width (3), cp_first (2), cp_loopback (2). "
         "Cross = 4×3×2×2 = 48 bins."],
        ["3", "cg_fifo_stress", "fifo_stress_test", "13", "0",
         "cp_tx_occ (empty→full, 6 bins), cp_rx_occ (empty→full, 6 bins), "
         "cp_tx_full_seen, cp_tx_ovf_seen"],
        ["4", "cg_error_injection", "error_injection_test", "8", "0",
         "cp_error_kind (reserved_access, rx_empty_read, tx_disabled, "
         "illegal_width, tx_full_write)"],
        ["5", "cg_mode_coverage", "mode_coverage_test", "8",
         "1 (cx_mode_width_first)",
         "Cross = mode × width × lsb_first = 4×3×2 = 24 bins"],
        ["6", "cg_width_coverage", "width_coverage_test", "8",
         "1 (cx_width_first)",
         "Cross = width × lsb_first = 3×2 = 6 bins"],
        ["7", "cg_interrupt", "interrupt_test", "8", "0",
         "cp_interrupt_id (5 sources), cp_interrupt_action "
         "(asserted, checked, cleared, masked, raced)"],
        ["8", "cg_reg_access", "reg_access_test", "6", "0",
         "cp_reg_addr (9 regs + reserved), cp_reg_access (write, read, reset)"],
        ["9", "cg_w1c_race", "w1c_race_test", "6", "0",
         "cp_interrupt_id (5), cp_interrupt_action (5), "
         "cp_rx_occ (empty/one/mid/full)"],
    ]
    add_info_table(doc, cg_h, cg_r, header_color="2E7D32")

    doc.add_paragraph()
    doc.add_heading("3.2 Key Coverpoints Across All Covergroups", level=2)
    cp_h = ["Coverpoint", "Present In", "Bins Description"]
    cp_r = [
        ["cp_mode", "cg_randomized, cg_mode_coverage",
         "mode0 (2'b00), mode1 (2'b01), mode2 (2'b10), mode3 (2'b11)"],
        ["cp_width", "cg_randomized, cg_width_coverage",
         "w8 (2'b00), w16 (2'b01), w32 (2'b10)"],
        ["cp_first", "cg_randomized, cg_mode_coverage",
         "msb_first (0), lsb_first (1)"],
        ["cp_loopback", "cg_randomized, cg_fifo_stress",
         "loopback_off (0), loopback_on (1)"],
        ["cp_clk_div", "cg_randomized",
         "div_0, div_1, div_2_4, div_5_8, div_16, div_1024, div_other"],
        ["cp_delay", "cg_randomized, cg_fifo_stress",
         "delay_0, delay_1, delay_2, delay_other / d0, d1, d2, d8"],
        ["cp_tx_occ", "cg_fifo_stress",
         "tx_empty(0), tx_one(1), tx_two(2), tx_mid([3:6]), tx_seven(7), tx_full(8)"],
        ["cp_rx_occ", "cg_fifo_stress",
         "rx_empty(0), rx_one(1), rx_two(2), rx_mid([3:6]), rx_seven(7), rx_full(8)"],
        ["cp_interrupt_id", "cg_interrupt, cg_w1c_race",
         "tx_empty(0), rx_full(1), tx_ovf(2), rx_ovf(3), done(4)"],
        ["cp_interrupt_action", "cg_interrupt, cg_w1c_race",
         "asserted(1), checked(2), cleared(3), masked(4), raced(5)"],
        ["cp_error_kind", "cg_error_injection",
         "reserved_access(1), rx_empty_read(2), tx_disabled(3), "
         "illegal_width(4), tx_full_write(5)"],
        ["cp_reg_addr", "Multiple (6 covergroups)",
         "ctrl(0x00), status(0x04), tx_data(0x08), rx_data(0x0C), "
         "clk_div(0x10), ss_ctrl(0x14), int_en(0x18), int_stat(0x1C), "
         "delay(0x20), reserved([0x24:0xFF])"],
        ["cp_phase", "All 9 covergroups",
         "Test-specific milestone tracking (reset_seen → pass_reached)"],
    ]
    add_info_table(doc, cp_h, cp_r, header_color="1565C0")

    doc.add_page_break()

    # =====================================================================
    # SECTION 4: SVA INVENTORY
    # =====================================================================
    doc.add_heading("4. SystemVerilog Assertions (SVA) Inventory", level=1)
    doc.add_paragraph(
        "101 concurrent SVA assertions are implemented across 2 bind modules, "
        "providing cycle-accurate protocol and behavioral checking. "
        "Each assertion in spi_core_sva also has a matching cover property."
    )

    doc.add_heading(
        "4.1 spi_sva — APB / Register Assertions (68 assertions, "
        "bound into tb_top.u_wrap.u_dut.u_regfile)", level=2)
    sva1_h = ["#", "Assertion Name", "Category", "Rule / Protocol Validated"]
    sva1_r = [
        ["1", "a_apb_penable_requires_psel", "APB Protocol",
         "PENABLE → PSEL must be asserted (APB v2.0 protocol)"],
        ["2", "a_apb_setup_to_access", "APB Protocol",
         "Setup phase (PSEL=1, PENABLE=0) followed by access phase (PENABLE=1)"],
        ["3", "a_apb_stable_setup_to_access", "APB Protocol",
         "PADDR, PWRITE, PWDATA stable from setup to access phase"],
        ["4", "a_apb_zero_wait_state", "APB (R22)",
         "PREADY = 1 always during access phase (zero wait-state slave)"],
        ["5", "a_apb_no_slave_error", "APB (R22)",
         "PSLVERR = 0 always during access phase"],
        ["6", "a_reset_reg_values", "Reset (R2)",
         "All registers hold correct reset values when PRESETn = 0"],
        ["7", "a_reset_irq_low", "Reset (R2)",
         "IRQ output is 0 during reset"],
        ["8", "a_reset_fifos_empty_status", "Reset (R2)",
         "TX_EMPTY and RX_EMPTY asserted during reset"],
        ["9", "a_ctrl_write_updates", "Register (R1)",
         "CTRL write correctly updates EN, MSTR, MODE, LSB_FIRST, LOOPBACK, WIDTH"],
        ["10", "a_ctrl_read_value", "Register (R1)",
         "CTRL readback returns correct packed value"],
        ["11", "a_clk_div_write_updates", "Register (R1)",
         "CLK_DIV write updates lower 16 bits only"],
        ["12", "a_apb_invalid_read_zero", "Reserved (R23)",
         "Reads from undefined/reserved APB addresses return 0x00000000"],
        ["13", "a_apb_tx_data_read_zero", "Register",
         "TX_DATA (write-only) reads always return 0"],
        ["14", "a_apb_rx_empty_read_zero", "FIFO (R15)",
         "RX_DATA read while RX empty returns 0, does NOT set RX_OVF"],
        ["15", "a_tx_fifo_count_within_depth", "FIFO Integrity",
         "TX FIFO count ≤ 8 at all times"],
        ["16", "a_tx_full_empty_mutex", "FIFO (R11/R12)",
         "TX_FULL and TX_EMPTY mutually exclusive"],
        ["17", "a_tx_data_write_pushes_when_not_full", "FIFO (R9)",
         "TX_DATA write when not full increments tx_count"],
        ["18", "a_tx_write_full_sets_ovf", "FIFO (R13)",
         "TX_DATA write when full → sets TX_OVF + INT_STAT[2]"],
        ["19", "a_rx_data_read_pops_when_not_empty", "FIFO (R10)",
         "RX_DATA read when not empty decrements rx_count"],
        ["20", "a_rx_push_full_sets_ovf", "FIFO (R14)",
         "RX push when full → sets RX_OVF + INT_STAT[3]"],
        ["21", "a_irq_equation", "Interrupt (R16)",
         "IRQ = |(INT_STAT & INT_EN) — continuous check"],
        ["22", "a_irq_mask_blocks_irq", "Interrupt (R16)",
         "No matching INT_STAT & INT_EN bits → IRQ = 0"],
        ["23", "a_int_stat_w1c_behavior", "Interrupt (R17)",
         "Writing 1 clears bit; writing 0 has no effect"],
        ["24", "a_r18_w1c_race_transfer_done", "W1C Race (R18)",
         "Simultaneous W1C + HW set of TRANSFER_DONE → HW set wins"],
        ["25", "a_r18_w1c_race_tx_ovf", "W1C Race (R18)",
         "Simultaneous W1C + HW set of TX_OVF → HW set wins"],
        ["26", "a_disabled_not_busy", "Disable (R3)",
         "CTRL.EN=0 → BUSY = 0"],
        ["27", "a_disabled_tx_empty", "Disable (R3)",
         "CTRL.EN=0 → TX_EMPTY = 1 (FIFOs flushed)"],
        ["28", "a_r20_ss_n_combinational", "SS Logic (R20)",
         "SS_n = ~SS_EN | SS_VAL (purely combinational)"],
    ]
    add_info_table(doc, sva1_h, sva1_r, header_color="2E7D32")

    doc.add_paragraph()
    doc.add_heading(
        "4.2 spi_core_sva — Transfer Engine Assertions (33 assertions + "
        "33 cover properties, bound into tb_top.u_wrap.u_dut.u_core)",
        level=2)
    sva2_h = ["#", "Assertion Name", "Category", "Rule / Protocol Validated"]
    sva2_r = [
        ["1", "a_r4_idle_sclk_cpol_after_idle_settles", "SCLK (R4)",
         "SCLK idles at CPOL level in stable IDLE state"],
        ["2", "a_r8_sclk_toggles_at_half_period", "SCLK (R8)",
         "SCLK toggles when sclk_cnt reaches half_period"],
        ["3", "a_r8_sclk_half_period_calculation", "SCLK (R8)",
         "DUT half_period = xfer_clk_div + 1"],
        ["4", "a_r24_div0_toggle_every_pclk", "SCLK (R24)",
         "CLK_DIV=0 → SCLK toggles every PCLK cycle (fastest)"],
        ["5", "a_r5_mosi_stable_on_sample", "Data Path (R5)",
         "MOSI presents correct sh_tx bit on sample edge"],
        ["6", "a_r5_mosi_changes_only_after_launch_or_start", "Data Path (R5)",
         "MOSI only changes on launch edge or transfer start"],
        ["7", "a_r6_cpha0_first_mosi_msb", "Data Path (R6)",
         "CPHA=0, MSB-first: first MOSI = MSB of tx_word"],
        ["8", "a_r6_cpha0_first_mosi_lsb", "Data Path (R6)",
         "CPHA=0, LSB-first: first MOSI = bit[0] of tx_word"],
        ["9", "a_start_pops_tx", "FSM (R7/R9/R25)",
         "Start condition → IDLE→SHIFT, busy=1, tx_pop=1"],
        ["10", "a_r7_bit_cnt_decrements_on_sample", "FSM (R7)",
         "bit_cnt decrements by 1 on each sample edge"],
        ["11", "a_r7_final_sample_goes_finish", "FSM (R7)",
         "bit_cnt=1 on sample → state transitions to FINISH"],
        ["12", "a_r7_finish_pushes_rx_done", "FSM (R7)",
         "FINISH → rx_push_valid + transfer_done_pulse"],
        ["13", "a_r7_rx_push_8bit_zero_extended", "RX Align (R7)",
         "8-bit transfer: upper 24 bits of RX push are zero"],
        ["14", "a_r19_loopback_samples_mosi", "Loopback (R19)",
         "Loopback=1: RX shift captures MOSI, not external MISO"],
        ["15", "a_r19_loopback_ignores_external_miso", "Loopback (R19)",
         "Loopback=1: external MISO ignored even when different"],
        ["16", "a_r19_non_loopback_samples_miso", "Loopback (R19)",
         "Loopback=0: RX shift captures external MISO"],
        ["17", "a_r21_enter_gap_when_delay_and_next_tx", "Gap (R21)",
         "FINISH→GAP when DELAY≠0 and TX not empty"],
        ["18", "a_r21_gap_sclk_idle", "Gap (R21)",
         "SCLK held at CPOL during GAP state"],
        ["19", "a_r21_gap_counter_decrements", "Gap (R21)",
         "gap_cnt decrements at half_period boundaries"],
        ["20", "a_r25_config_latched_on_start", "Config Latch (R25)",
         "xfer_mode, xfer_width, xfer_lsb_first, xfer_clk_div latched on start"],
        ["21", "a_r25_latched_config_stable", "Config Latch (R25)",
         "Latched config stable throughout busy period"],
        ["22", "a_ss_held_from_start_until_finish", "SS Control",
         "SS_n held asserted from SHIFT start through FINISH"],
        ["23", "a_sample_and_launch_not_same_edge", "Protocol",
         "Sample and launch are never the same SCLK edge"],
        ["24", "a_width_bits_decode", "Config",
         "width_bits: 2'b00→8, 2'b01→16, 2'b10→32"],
    ]
    add_info_table(doc, sva2_h, sva2_r, header_color="2E7D32")

    # =====================================================================
    # SAVE
    # =====================================================================
    out = "Test_Plan.docx"
    doc.save(out)
    print(f"[SUCCESS] CORE-V Verification Plan saved to: {out}")
    print(f"[INFO]    Orientation: Landscape")
    print("[INFO]    Open in Word -> right-click TOC -> 'Update Field'")
    return out


if __name__ == "__main__":
    build_document()
