/*
 * CPC Plus / GX4000 hardware scrolling demonstration
 * by Dave Moore for CPCTeleraNext.
 *
 * Code released to the Public Domain.
 *
 * This is to demonstrate near-endless eight-direction hardware scrolling with a
 * stationary mixed-mode HUD, using a single C file and no stored tilemap,
 * graphic assets or custom assembly. In short, most of what you need for a
 * basic scrolling CPC Plus / GX4000 game. Written in C, with no assembly!
 *
 * The grid is generated from world coordinates. CRTC coarse movement and ASIC
 * fine movement do the scrolling; the CPU draws only the incoming rows and
 * columns. The screen uses the following geometry, and I have used 64 bytes per
 * scanline to make things easier.
 *
 *   Lines   0-215:  Mode 0 scrolling playfield, 128 x 216 pixels nominally.
 *                    SSCR bit 7 masks the first four Mode 0 pixels.
 *   Lines 216-223:  Eight-line black separator for raster changes.
 *   Lines 224-247:  Mode 1 stationary HUD, 256 x 24 pixels.
 *   Lines 248-311:  Vertical border and sync (standard PAL frame assumed).
 *
 * Now for some details on the timings.According to the documentation, a
 * standard PAL CPC frame has 312 scanlines of 64 microseconds each, or 19.968
 * ms (hence we get the stand\rd 50 frames per second). At 4 MHz a scanline is
 * 256 Z80 clock periods; actual instructions are affected by memory contention
 * and library overhead. Line numbers below refer to the CRTC frame counter, not
 * the monitor's VSYNC origin.
 *
 *  Line     Time (ms)     Event
 *     0       0.000       Start of Mode 0 playfield
 *   215      13.760       First SPLT comparison; new address on next line
 *   216      13.824       Separator begins; PRI requests HUD interrupt
 *   223      14.272       Second SPLT comparison
 *   224      14.336       Stable Mode 1 HUD begins
 *   248      15.872       Displayed region ends
 *   250      16.000       PRI requests Mode 0 restoration interrupt
 *   264      16.896       VSYNC begins (R7=33, R9=7)
 *   312      19.968       Next CRTC frame begins
 *
 * The actual CPU interrupt occurs within the designated scanline and the
 * CPCTelera wrapper adds a tiny bit of latency (as we're in C and not in ASM).
 * The first interrupt must finish the HUD changes before the second split. The
 * separator provides a nominal eight scanlines (512 us) for this transition.
 * The two interrupts are deliberately away from displayed text. The second
 * interrupt restores Mode 0 even if the foreground loop has missed a frame. No
 * raster timing is busy-waited inside the interrupt handler.
 *
 * The foreground loop performs the following sequence each frame:
 *
 *  1. Scan keys and calculate the next world position.
 *  2. Before VSYNC, prepare incoming vertical scanlines at the OLD X origin
 *     and (if needed) the incoming right column at the NEW Y origin.
 *  3. Wait for the start of VSYNC. Commit both coarse CRTC and fine ASIC
 *     offsets together, before the next visible frame begins.
 *  4. If a coarse move left occurred, regenerate its masked first column.
 *     Update changed coordinate glyphs in the separate HUD buffer.
 *  5. The raster handler independently switches display mode, address and
 *     palette at the designated lines. Repeat.
 *
 * At the default scroll speeds, a vertical move writes 128 bytes; a coarse
 * horizontal move writes 432 bytes (aligned Y) or 448 bytes (unaligned Y).
 * A diagonal coarse move therefore writes at most 576 playfield bytes,
 * plus up to seven bytes per changed HUD glyph. Fine horizontal movement
 * alone writes no playfield bytes. These are byte counts, not cycle counts.
 *
 * Memory map of this demo:
 *
 * 0x0000-0x3FFF:  Code/state/stack as allocated by the project. The demo has
 *                  been run from 0x1000;
 * 0x4000-0x7FFF:  ASIC memory when paged in. For ease of access, it is
 *                  kept mapped after setup. Do NOT place active
 *                  code, stack or program data here.
 * 0x8000-0xBFFF:  HUD bank. Exactly 2048 display bytes are used, but they
 *                  are scattered across eight raster planes, not contiguous
 *                  (not ideal!).
 * 0xC000-0xFFFF:  Entire 16 KiB circular playfield buffer. The displayed
 *                  216 scanlines use 13824 bytes at any one time; the
 *                  remaining 2560 bytes are headroom for edge regeneration.
 *
 * HUD: 32 total scanlines x 64 bytes = 2048 bytes, including the separator
 *      (512 bytes). The 24 HUD scanlines themselves use 1536 bytes.
 *
 * The actual areas used by the HUD are 0x8000-0x80FF, 0x8800-0x88FF,
 * 0x9000-0x90FF, 0x9800-0x98FF, 0xA000-0xA0FF, 0xA800-0xA8FF, 0xB000-0xB0FF and
 * 0xB800-0xB8FF. Each range contains 64 separator bytes and 192 HUD bytes.
 * Other bytes in this bank are not touched by the HUD renderer
 *
 * No extra RAM bank, dynamic allocation, screen copy, or tilemap is required.
 * Raster times assume the normal PAL CRTC total (R0=63, R4=38, R5=0).
 */

#include <cpctelera.h>

/*
 * Display pitch is in BYTES, not pixels. Mode 0 has 2 pixels/byte;
 * Mode 1 has 4 pixels/byte. A CRTC character address selects two bytes.
 * Both display regions share R1 and consequently the same byte pitch.
 */
#define SCREEN_BYTES 64u
#define SCREEN_HEIGHT 216u /* Playfield only */
#define DISPLAY_HEIGHT 248u
#define HUD_HEIGHT (DISPLAY_HEIGHT - SCREEN_HEIGHT)
#define HUD_BASE 0x8000u
#define HUD_CRTC 0x2000u
#define HUD_SPLIT_LINE (SCREEN_HEIGHT - 1u)
#define HUD_SEPARATOR_HEIGHT 8u
#define HUD_FIXED_SPLIT_LINE (SCREEN_HEIGHT + HUD_SEPARATOR_HEIGHT - 1u)

/*
 * Restart at the second character row of the HUD buffer, after the blank
 * separator, now with SSCR already zero.
 */
#define HUD_FIXED_CRTC (HUD_CRTC + SCREEN_BYTES / 2u)
#define HUD_IRQ_LINE SCREEN_HEIGHT
#define RESTORE_IRQ_LINE 250u
#define HUD_TEXT_Y 16u
#define HUD_TEXT_X 13u
#define HUD_TEXT_LEN 19u

/*
 * ASIC memory-mapped registers, accessible only when its page is mapped.
 *
 * SSA is the secondary CRTC word address, stored HIGH byte first.
 * The 12-bit palette registers are little-endian (0GRB); a u16 store is
 * appropriate for palette data but not for the SSA high/low register pair.
 * Volatile prevents the compiler removing or coalescing register accesses.
 */
#define ASIC_PRI (*(volatile u8 *)0x6800u)
#define ASIC_SPLT (*(volatile u8 *)0x6801u)
#define ASIC_SSA_HI (*(volatile u8 *)0x6802u)
#define ASIC_SSA_LO (*(volatile u8 *)0x6803u)
#define ASIC_SSCR (*(volatile u8 *)0x6804u)
#define ASIC_PEN1 (*(volatile u16 *)0x6402u)
#define ASIC_PEN2 (*(volatile u16 *)0x6404u)
#define ASIC_PEN3 (*(volatile u16 *)0x6406u)
#define SCREEN_CHARS (SCREEN_BYTES / 2u)
#define SCREEN_ROWS (SCREEN_HEIGHT / 8u)

/*
 * Scroll distance per frame while a cursor key is held. Mode 0 pixels are twice
 * as wide as a scanline is tall. 1 horizontal pixel and 2 scanlines give
 * matching apparent speeds.Options of 2u and 4u for both axes are also valid,
 * but 1x2 gives the most fluid motion I think.
 */
#define SCROLL_X_STEP 1u
#define SCROLL_Y_STEP 2u

/*
 * Note that horizontal steps must divide the four-pixel CRTC character exactly.
 * This keeps coarse transitions aligned with the masked character. Vertical
 * steps are limited to eight scanlines to bound edge work.
 */
#if SCROLL_X_STEP != 1u && SCROLL_X_STEP != 2u && SCROLL_X_STEP != 4u
#error SCROLL_X_STEP must be 1, 2 or 4
#endif
#if SCROLL_Y_STEP < 1u || SCROLL_Y_STEP > 8u
#error SCROLL_Y_STEP must be between 1 and 8
#endif

/* Mode 0: two pixels per byte, eight pixels by sixteen scanlines per cell. */
#define CELL_BYTES 4u
#define CELL_HEIGHT 16u

#define VIDEO_BASE 0xC000u
#define CRTC_BASE 0x3000u
#define CRTC_RING_MASK 0x03FFu

/*
 * Scroll state and coordinate units:
 *
 * g_world_char : coarse X in CRTC words (4 Mode 0 pixels per word).
 * g_world_y    : Y in individual scanlines.
 * g_delay      : rightwards fine delay, expressed in Mode 0 pixels.
 *
 * Logical camera X = 4*g_world_char - g_delay; the hardware masks the
 * first character so the first visible pixel is four pixels further in.
 * Unsigned arithmetic deliberately wraps. These world values are NOT
 * the same as the physical circular VRAM address. The HUD displays signed
 * interpretations of the coordinates; this is a finite wrapping world.
 *
 * g_playfield_sscr caches the correct playfield value while the ISR
 * temporarily clears SSCR for the HUD. g_hud_phase selects the next
 * interrupt (0 = HUD entry, 1 = restore playfield).
 */
static u16 g_world_char = 0;
static u16 g_world_y = 0; /* Vertical position in scanlines. */
static u8 g_delay = 0;
static volatile u8 g_playfield_sscr = ASIC_SCROLL_HIDE_BORDER;
static volatile u8 g_hud_phase = 0;
static char g_hud_previous[HUD_TEXT_LEN];

/*
 * Display tiles in a nice Sea Green palette. Pen 0 is the outline, pens 1-14
 * are shades and pen 15 is the highlight.
 */
static const u16 g_palette[16] = {cpctm_asicColor(0, 0, 0),
    cpctm_asicColor(2, 4, 4), cpctm_asicColor(2, 5, 5),
    cpctm_asicColor(3, 5, 5), cpctm_asicColor(3, 6, 6),
    cpctm_asicColor(4, 6, 6), cpctm_asicColor(4, 7, 7),
    cpctm_asicColor(5, 7, 7), cpctm_asicColor(5, 8, 8),
    cpctm_asicColor(6, 8, 8), cpctm_asicColor(6, 9, 9),
    cpctm_asicColor(7, 9, 9), cpctm_asicColor(7, 10, 10),
    cpctm_asicColor(8, 10, 10), cpctm_asicColor(8, 11, 11),
    cpctm_asicColor(9, 12, 12)};

/*
 * Deterministic procedural cell colour. The same world cell always gets
 * the same pen, regardless of viewport direction or physical VRAM offset.
 * This is a lightweight repeating pattern, not a random-number stream.
 * The full grid uses no tilemap RAM. Pens 0 and 15 are reserved for edges.
 */
static u8 grid_pen(u16 cell_x, u16 cell_y) {

    /* Could get rid of multiply here by using shifts */
    u16 hash = (cell_x * 13u) ^ (cell_y * 29u);

    hash ^= hash >> 4;
    u8 pen = (u8)(hash & 15u);

    if (pen == 0u)
        return 1u;

    if (pen == 15u)
        return 14u;

    return pen;
}

/*
 * Generate two Mode 0 pixels from absolute world coordinates.
 *
 * x is in video bytes, y in scanlines. One cell = 4 bytes x 16 scanlines.
 * Local row 0 is black, row 1 is highlighted; the first pixel of the first byte
 * is black, forming the vertical grid line. The remaining pixels use the
 * deterministic fill pen. cpct_px2byteM0 performs the CPC's non-linear Mode 0
 * pixel packing.
 */
static u8 grid_byte(u16 x, u16 y) {

    u8 local_x = (u8)(x & (CELL_BYTES - 1u));
    u8 local_y = (u8)(y & (CELL_HEIGHT - 1u));

    if (local_y == 0u)
        return 0u;

    u8 pen = local_y == 1u ? 15u : grid_pen(x >> 2, y >> 4);

    if (local_x == 0u)
        return cpct_px2byteM0(0u, pen);

    return cpct_px2byteM0(pen, pen);
}

/*
 * Address the unscrolled display at initialisation.
 *
 * CPC video RAM consists of eight 2 KiB raster planes. The low 3 bits
 * of Y choose the raster plane (offset 0x800 * raster); Y/8 selects the
 * character row, with a 64-byte stride in that plane.
 *
 * CPU address = 0xC000 + (Y & 7)*2048 + (Y/8)*64 + byte_x.
 * Multiplication becomes shifts because both strides are powers of two.
 * cpct_getScreenPtr assumes the conventional 80-byte pitch, so it must
 * not be used for this custom display.
 */
static u8 *screen_line(u8 y) {

    u16 offset = ((u16)(y & 7u) << 11) + ((u16)(y >> 3) << 6);

    return (u8 *)(VIDEO_BASE + offset);
}

/*
 * Full redraw only at startup, before the raster sequence is enabled. Once
 * running, the display is never copied or redrawn as a whole.
 */
static void draw_grid(void) {

    for (u8 y = 0; y < SCREEN_HEIGHT; ++y) {
        u8 *dst = screen_line(y);

        for (u8 x = 0; x < SCREEN_BYTES; ++x)
            *dst++ = grid_byte(x, y);
    }
}

/*
 * Map world coordinates to one of 1024 CRTC word slots.
 *
 * Each 2 KiB plane contains 1024 two-byte words. Each character row advances 32
 * words (64 bytes). A 10-bit mask is therefore equivalent to modulo 1024. The 8
 * raster planes share the same word-slot mapping.
 *
 * CRTC word slot = (world_char + (world_y/8)*32) & 0x03FF.
 * CPU address = 0xC000 | ((world_y & 7)<<11) | (slot<<1).
 *
 * Because the scroll ring is linear, moving one character right causes the
 * entering right character to reuse the outgoing left character of the next
 * character row. The horizontal mask and draw ordering below are essential: the
 * buffer is NOT a conventional 2D array with spare columns on both sides.
 */
static u16 ring_slot(u16 world_char, u16 world_y) {

    return (world_char + ((world_y >> 3) << 5)) & CRTC_RING_MASK;
}

/*
 * Vertical edge renderer, one 64-byte scanline at a time.
 *
 * This is called BEFORE VSYNC using the old horizontal origin, because
 * the entering line is outside the current displayed vertical window.
 * Choosing the old X origin also avoids overwriting the previous screen
 * when a diagonal move crosses a horizontal CRTC word boundary.
 *
 * Optimisation: calculate the pen and packed bytes once per procedural
 * cell, rather than once per video byte. A cell spans two CRTC words.
 * An odd starting world_char may begin halfway through a cell.
 * Recalculate on the first iteration and on each new even word.
 *
 * The 11-bit byte mask wraps within the current 2 KiB raster plane;
 * never let a linear memory pointer carry into the next raster plane.
 */
static void draw_scanline(u16 world_y) {

    u16 world_char = g_world_char;
    u16 slot = ring_slot(world_char, world_y) << 1;
    u16 bank = VIDEO_BASE | ((u16)(world_y & 7u) << 11);
    u8 local_y = (u8)(world_y & 15u);
    u16 cell_y = world_y >> 4;
    u8 solid = 0;
    u8 edge = 0;

    for (u8 column = 0; column < SCREEN_CHARS; ++column) {
        if (column == 0 || !(world_char & 1u)) {
            if (local_y == 0) {
                solid = 0;
                edge = 0;
            } else {
                u8 pen = local_y == 1u
                         ? 15u
                         : grid_pen((world_char &
                                    0x7FFFu) >>
                                    1,
                               cell_y);

                solid = cpct_px2byteM0(pen, pen);
                edge = cpct_px2byteM0(0, pen);
            }
        }

        {
            u8 *dst = (u8 *)(bank | slot);
            dst[0] = (world_char & 1u) ? solid : edge;
            dst[1] = solid;
        }

        slot = (slot + 2u) & 0x07FFu;
        ++world_char;
    }
}

/*
 * Horizontal edge renderer, one CRTC word (4 Mode 0 pixels) wide.
 *
 * Each word contributes two bytes on each of eight raster planes.
 * Y may not be aligned to a character row, hence include both partial
 * rows (27 character rows if aligned, 28 otherwise). This costs 432
 * or 448 byte writes. Drawing complete character rows also keeps the
 * shared diagonal corner correct.
 *
 * A procedural cell is sixteen scanlines high. Its first character row
 * has an outline and highlight; all other rasters repeat the same pair
 * of fill bytes. Generate the two highlights once per column and the
 * fill pair once per character row. Use world Y to select the appearance
 * so the pattern does not change when the camera moves vertically.
 *
 * The word's eight raster addresses differ by 0x800. For the next
 * character row, add 32 words and wrap the 10-bit character slot.
 */
static void draw_column(u16 world_char, u16 top_y) {

    u16 world_x = (u16)(world_char << 1);
    u16 start_y = top_y & 0xFFF8u;
    u16 slot = ring_slot(world_char, start_y);
    u8 rows = SCREEN_ROWS + ((top_y & 7u) != 0u);
    u8 hi0 = grid_byte(world_x, 1u);
    u8 hi1 = grid_byte((u16)(world_x + 1u), 1u);

    for (u8 row = 0; row < rows; ++row) {

        u16 y = (u16)(start_y + ((u16)row << 3));
        u8 b0 = grid_byte(world_x, (u16)(y + 2u));
        u8 b1 = grid_byte((u16)(world_x + 1u), (u16)(y + 2u));
        u16 addr = VIDEO_BASE + (slot << 1);
        u8 raster = 0;
        u8 *dst;

        /* Use the world row, rather than its screen-relative index. */
        if (!(y & 8u)) {

            dst = (u8 *)addr;
            dst[0] = 0;
            dst[1] = 0;
            addr += 0x0800u;

            dst = (u8 *)addr;
            dst[0] = hi0;
            dst[1] = hi1;
            addr += 0x0800u;

            raster = 2;
        }

        while (raster < 8u) {

            dst = (u8 *)addr;
            dst[0] = b0;
            dst[1] = b1;
            addr += 0x0800u;
            ++raster;
        }

        slot = (slot + SCREEN_CHARS) & CRTC_RING_MASK;
    }
}

/*
 * Wee original 4x7 bitmap font at native Mode 1 resolution. 0-9, X, Y, colon,
 * plus, minus and space. For drawinng the world coordinates.
 */
static const u8 g_font[16][7] = {
    {6, 9, 9, 9, 9, 9, 6},      /* 0 */
    {2, 6, 2, 2, 2, 2, 7},      /* 1 */
    {6, 9, 1, 2, 4, 8, 15},      /* 2 */
    {14, 1, 1, 6, 1, 1, 14},  /* 3 */
    {2, 6, 10, 10, 15, 2, 2}, /* 4 */
    {15, 8, 8, 14, 1, 1, 14}, /* 5 */
    {6, 8, 8, 14, 9, 9, 6},      /* 6 */
    {15, 1, 2, 2, 4, 4, 4},      /* 7 */
    {6, 9, 9, 6, 9, 9, 6},      /* 8 */
    {6, 9, 9, 7, 1, 1, 6},      /* 9*/
    {9, 9, 6, 6, 6, 9, 9},      /* X */
    {9, 9, 6, 2, 2, 2, 2},      /* Y */
    {0, 2, 2, 0, 2, 2, 0},      /* : */
    {0, 2, 2, 7, 2, 2, 0},      /* + */
    {0, 0, 0, 7, 0, 0, 0},      /* - */
    {0, 0, 0, 0, 0, 0, 0}      /* space */
};

/*
 * The fixed HUD uses the same interleaved raster layout as the
 * playfield but has its own bank at 0x8000 and no circular offset.
 * Here y is relative to the FIRST split, not the global screen line.
 * y=0..7 is the blank separator; y=8..31 is the actual HUD.
 */
static u8 *hud_line(u8 y) {

    return (u8 *)(HUD_BASE + ((u16)(y & 7u) << 11) + ((u16)(y >> 3) << 6));
}

/*
 * Map the minimal ASCII subset to the 16 glyphs (112 constant bytes).
 * Unexpected characters are mapped to the blank glyph.
 */
static u8 hud_font_index(char c) {

    if (c >= '0' && c <= '9')
        return (u8)(c - '0');

    switch (c) {
    case 'X':
        return 10u;
    case 'Y':
        return 11u;
    case ':':
        return 12u;
    case '+':
        return 13u;
    case '-':
        return 14u;
    default:
        return 15u;
    }
}

/*
 * A 4x7 glyph occupies one Mode 1 byte on each of seven scanlines.
 * A second, pre-cleared byte between glyphs gives an 8-pixel character
 * advance. Only seven bytes need rewriting when a character changes.
 * The font uses three palette pens for a vertical colour gradient.
 */
static void hud_draw_char(u8 column, char c) {

    const u8 *glyph = g_font[hud_font_index(c)];
    u8 x = HUD_TEXT_X + (column << 1);

    /*
     * A three-band vertical gradient, using all three Mode 1 text inks.
     * Pen 1: high nibble; pen 2: low nibble; pen 3: both nibbles.
     */
    for (u8 row = 0; row < 7u; ++row) {

        u8 pattern = glyph[row];
        u8 packed;

        if (row < 2u)
            packed = (u8)(pattern << 4); /* yellow */
        else if (row < 5u)
            packed = pattern; /* orange */
        else
            packed = (u8)((pattern << 4) | pattern); /* red */

        hud_line(HUD_TEXT_Y + row)[x] = packed;
    }
}

/*
 * Signed fixed-width decimal output: a sign plus six digits.
 * Repeated subtraction of powers of ten avoids any Z80 software
 * division. A 32-bit number accommodates the full signed X range
 * (coarse word converted to Mode 0 pixels), and signed Y scanlines.
 * Every string has fixed width, eliminating text repositioning.
 */
static void hud_number(char *out, i32 value) {

    static const u32 place[6] = {
        100000UL, 10000UL, 1000UL, 100UL, 10UL, 1UL};

    *out++ = value < 0 ? '-' : '+';
    u32 magnitude = value < 0 ? (u32)(-value) : (u32)value;

    for (u8 i = 0; i < 6u; ++i) {
        u8 digit = 0;
        while (magnitude >= place[i]) {
            magnitude -= place[i];
            ++digit;
        }
        *out++ = (char)('0' + digit);
    }
}

/*
 * Format 19 characters: X:+000000 Y:+000000. Compare with the cached
 * previous string. The 19-byte cache avoids repainting unchanged glyphs:
 * even a complete string update touches only 19*7 = 133 bitmap bytes.
 * This runs in the foreground after VSYNC, never in the raster ISR.
 */
static void draw_hud(void) {

    char text[HUD_TEXT_LEN];

    /* Again, a shift here would be nice */
    i32 x = (i32)(i16)g_world_char * 4L - g_delay;
    i32 y = (i32)(i16)g_world_y;

    text[0] = 'X';
    text[1] = ':';
    hud_number(text + 2, x);
    text[9] = ' ';
    text[10] = 'Y';
    text[11] = ':';
    hud_number(text + 12, y);

    for (u8 i = 0; i < HUD_TEXT_LEN; ++i) {
        if (text[i] != g_hud_previous[i]) {
            hud_draw_char(i, text[i]);
            g_hud_previous[i] = text[i];
        }
    }
}

/*
 * Mixed-mode double-split raster handler.

 * Do not perform any rendering,
 * keyboard scans or slow calculations here. The ASIC is permanently
 * connected while the handler is installed.
 *
 * First IRQ (PRI=216): the first SPLT=215 has selected HUD_CRTC, but
 * vertical fine scroll was still active at that split. Clear SSCR, then
 * program SPLT=223 and SSA=0x2020 (one character row beyond HUD_CRTC).
 * Thus the definitive split is applied with zero fine scroll and begins
 * at the expected position in the HUD's second character row. Set the
 * three gradient pens and Mode 1 during the blank separator.
 *
 * Second IRQ (PRI=250): the displayed HUD has finished. Restore Mode 0,
 * playfield palette and cached SSCR; reset SSA and SPLT for next frame.
 * Program PRI=216 again. This two-phase interrupt sequence maintains
 * the display even during foreground idling or a missed movement frame.
 *
 * The CPCTelera interrupt wrapper preserves the normal CPU registers.
 * Execution time of the handler has not been cycle-profiled; the 8-line
 * separator is intentionally generous. The split changes source at the
 * END of the programmed line, not its start.
 */
static void raster_interrupt(void) {

    if (g_hud_phase == 0u) {

        ASIC_SSCR = 0;

        /* Definitive fixed HUD start, effective from scanline 224. */
        ASIC_SSA_HI = (u8)(HUD_FIXED_CRTC >> 8);
        ASIC_SSA_LO = (u8)HUD_FIXED_CRTC;
        ASIC_SPLT = HUD_FIXED_SPLIT_LINE;

        ASIC_PEN1 = cpctm_asicColor(15, 15, 0); /* Yellow */
        ASIC_PEN2 = cpctm_asicColor(15, 7, 0);    /* Orange */
        ASIC_PEN3 = cpctm_asicColor(15, 0, 0);    /* Red */
        cpct_setVideoMode(1);
        ASIC_PRI = RESTORE_IRQ_LINE;
        g_hud_phase = 1;
    } else {

        cpct_setVideoMode(0);
        ASIC_PEN1 = g_palette[1];
        ASIC_PEN2 = g_palette[2];
        ASIC_PEN3 = g_palette[3];
        ASIC_SSCR = g_playfield_sscr;

        /* Restore first split, effective after line 215 next frame. */
        ASIC_SSA_HI = (u8)(HUD_CRTC >> 8);
        ASIC_SSA_LO = (u8)HUD_CRTC;
        ASIC_SPLT = HUD_SPLIT_LINE;

        ASIC_PRI = HUD_IRQ_LINE;
        g_hud_phase = 0;
    }
}

/*
 * Commit both axes during VSYNC. R12 and R13 receive a 14-bit CRTC
 * start address based on 0x3000 (the CPU's 0xC000 VRAM bank).
 *
 * SSCR: bit 7 masks the first character; bits 6..4 contain the low
 * three world-Y bits; bits 3..0 are horizontal delay in Mode 2 pixels.
 * One Mode 0 pixel is four Mode 2 pixels, hence g_delay << 2.
 *
 * Write the cached playfield value as well as the hardware register.
 * The raster handler restores this value on every frame, even if the
 * foreground loop does not call apply_scroll because no keys are held.
 */
static void apply_scroll(void) {

    u16 start = CRTC_BASE | ring_slot(g_world_char, g_world_y);
    u8 sscr = (u8)(ASIC_SCROLL_HIDE_BORDER | ((g_world_y & 7u) << 4) |
               (g_delay << 2));

    cpct_setCRTCReg(12, (u8)(start >> 8));
    cpct_setCRTCReg(13, (u8)start);

    g_playfield_sscr = sscr;
    ASIC_SSCR = sscr;
}

/*
 * Prepare both axes then commit the new viewport on the next VSYNC.
 * New state is kept LOCAL until edge generation has completed, so the
 * current CRTC address and raster handler remain valid meanwhile.
 *
 * Right: if delay=0, advance the coarse word and set delay=4-step;
 * otherwise decrease the delay. This gives an effective +step in X.
 * The old first character is fully hidden when delay=0, so its recycled
 * physical slots are safe to overwrite BEFORE VSYNC.
 *
 * Left: if delay=4-step, decrement the coarse word and set delay=0;
 * otherwise increase the delay. This gives an effective -step in X.
 * The entering left column cannot be written before the transition
 * because some recycled slots still belong to the visible old right
 * edge. After the transition the new first character is fully masked,
 * giving time to draw that column before it becomes visible.
 *
 * In a diagonal coarse move, the vertical line is generated at OLD X
 * first; the incoming horizontal column is then drawn at NEW Y. That
 * ordering supplies the previously missing corner without corrupting
 * the old display. Both axes are committed in a single update sequence.
 */
static void scroll_view(i8 dx, i8 dy) {

    u16 next_char = g_world_char;
    u16 next_y = g_world_y;
    u8 next_delay = g_delay;

    /*
     * Prepare every incoming scanline at the OLD horizontal origin.
     * All of these rows are still off-screen.
     */
    if (dy > 0) {

        for (u8 step = 0; step < SCROLL_Y_STEP; ++step) {
            ++next_y;
            draw_scanline((u16)(next_y + SCREEN_HEIGHT - 1u));
        }

    } else if (dy < 0) {

        for (u8 step = 0; step < SCROLL_Y_STEP; ++step) {
            --next_y;
            draw_scanline(next_y);
        }
    }

    /*
     * Compute the new horizontal position. The ASIC delays the image by 0-3
     * Mode 0 pixels, while the CRTC advances in four-pixel steps.
     */
    if (dx > 0) {

        if (next_delay == 0u) {

            ++next_char;
            next_delay = 4u - SCROLL_X_STEP;

            /*
             * The old first character is masked. Prepare the new
             * right column using NEW Y, including the new corner.
             */
            draw_column(
                (u16)(next_char + SCREEN_CHARS - 1u), next_y);
        } else
            next_delay -= SCROLL_X_STEP;

    } else if (dx < 0) {

        if (next_delay == (4u - SCROLL_X_STEP)) {
            --next_char;
            next_delay = 0u;
        } else
            next_delay += SCROLL_X_STEP;
    }

    cpct_waitVSYNCStart();

    if (dx || dy) {

        u8 redraw_left = (dx < 0 && next_char != g_world_char);

        g_world_char = next_char;
        g_world_y = next_y;
        g_delay = next_delay;

        apply_scroll();

        /*
         * The new left character is masked at this transition. Drawing
         * now completes the corner without corrupting the previously
         * visible right edge.
         */
        if (redraw_left)
            draw_column(g_world_char, g_world_y);

        draw_hud();
    }
}

/* Initialisation:
 *
 * normal PAL timing (312 lines) is retained; configure only the displayed
 * width, height, centring and start address. The palette is black while the
 * initial graphics are prepared. No raster interrupt is installed until the two
 * display buffers are ready.
 */
static void initialise(void) {

    g_world_char = 0;
    g_world_y = 0;
    g_delay = 0;
    g_hud_phase = 0;
    g_playfield_sscr = ASIC_SCROLL_HIDE_BORDER;

    cpct_disableFirmware();
    cpct_setVideoMode(0);

    /* Standard CPC timing, with a narrower and slightly shorter display. */
    cpct_waitVSYNCStart();
    cpct_setCRTCReg(1, SCREEN_CHARS);
    cpct_setCRTCReg(2, 42); /* Re-centre the 32-character display. */
    cpct_setCRTCReg(6, DISPLAY_HEIGHT / 8u);
    cpct_setCRTCReg(7, 33);       /* 248-line PAL display. */
    cpct_setCRTCReg(9, 7);       /* Eight scanlines per character row. */
    cpct_setCRTCReg(12, 0x30); /* Video RAM at 0xC000. */
    cpct_setCRTCReg(13, 0x00);

    cpct_asicUnlock();
    cpct_asicPageConnect();

    /*
     * Start in Mode 0 with split/PRI disabled until both buffers are ready.
     */
    ASIC_PRI = 0;
    ASIC_SPLT = 0;
    ASIC_SSCR = ASIC_SCROLL_HIDE_BORDER;

    /* Keep the display black while the initial grid is constructed. */
    for (u8 pen = 0; pen < 16; ++pen)
        cpct_asicSetPalColour(pen, 0);

    cpct_asicSetBorder(0);

    cpct_asicPageDisconnect();

    /*
     * Clear the playfield ring and just the displayed HUD raster areas.
     * The HUD uses 256 bytes in each of eight 2 KB raster banks.
     */
    cpct_memset((void *)VIDEO_BASE, 0, 0x4000);
    for (u8 pen = 0; pen < 8u; ++pen)
        cpct_memset((void *)(HUD_BASE + ((u16)pen << 11)), 0,
            (HUD_HEIGHT / 8u) *
                SCREEN_BYTES); /* Maybe use shift here */
}

/*
 * Entry point at 0x1000. Built for the Plus/GX4000 with the ASIC-enabled
 * CPCTelera branch (obviously). Once set up, the main loop just polls
 * directional keys once per update. Opposite keys cancel each other and
 * perpendicular keys are independent (diagonal movement). No firmware or
 * screen-copy routines are required for this.
 */
void main(void) {

    initialise();
    draw_grid();
    cpct_memset(g_hud_previous, 0, HUD_TEXT_LEN);
    draw_hud();

    /*
     * Start the raster sequence in vertical blank. Keep the ASIC paged
     * thereafter: code, data and stack must stay out of 0x4000-0x7FFF.
     */
    cpct_waitVSYNCStart();
    cpct_asicPageConnect();
    cpct_asicSetPalette(g_palette, 16);

    /* Synchronise the initial CRTC address and cached ASIC scroll state. */
    apply_scroll();

    ASIC_SSA_HI = (u8)(HUD_CRTC >> 8);
    ASIC_SSA_LO = (u8)HUD_CRTC;
    ASIC_SPLT = HUD_SPLIT_LINE;
    ASIC_PRI = HUD_IRQ_LINE;
    cpct_setInterruptHandler(raster_interrupt);

    while (1) {

        i8 horizontal = 0;
        i8 vertical = 0;

        cpct_scanKeyboard_f();

        if (cpct_isKeyPressed(Key_CursorRight) ||
            cpct_isKeyPressed(Joy0_Right))
            ++horizontal;

        if (cpct_isKeyPressed(Key_CursorLeft) ||
            cpct_isKeyPressed(Joy0_Left))
            --horizontal;

        if (cpct_isKeyPressed(Key_CursorDown) ||
            cpct_isKeyPressed(Joy0_Down))
            ++vertical;

        if (cpct_isKeyPressed(Key_CursorUp) ||
            cpct_isKeyPressed(Joy0_Up))
            --vertical;

        scroll_view(horizontal, vertical);
    }
}
