/*
    dna_themes.h — colour themes for dnamatrix.

    Part of neomycin (dnamatrix), a fork of cmatrix (GPL-3.0-or-later).
    Copyright (C) 2026 Michael Sedbon

    A theme sets the background, the falling characters, the bright leading
    character, and a list of accent colours. Motif classes take accents in
    order and wrap around, so a theme with four accents still tells a
    promoter from a terminator — it just reuses colours further down the
    list. The default theme gives every class its own colour.

    Colours are xterm-256 indices, with an 8-colour fallback for terminals
    that cannot do better. -1 means "the terminal's own default", which is
    how the rain keeps a transparent background in the default theme.
*/

#ifndef DNA_THEMES_H
#define DNA_THEMES_H

#include "dna_motifs.h"

/* Plain numbers rather than the COLOR_* macros so this header does not
   depend on curses being included first: the order is the ANSI one that
   COLOR_BLACK..COLOR_WHITE already use. */
#define T_BLACK   0
#define T_RED     1
#define T_GREEN   2
#define T_YELLOW  3
#define T_BLUE    4
#define T_MAGENTA 5
#define T_CYAN    6
#define T_WHITE   7
#define T_NONE   (-1)

typedef struct {
    const char *name;
    const char *blurb;
    int bg,       bg8;        /* background                      */
    int rain,     rain8;      /* falling characters              */
    int rain_alt, rain_alt8;  /* every other strand; -1 = as rain */
    int head,     head8;      /* leading character               */
    int n_accents;
    int accents[DNA_CLASS_N];
    int accents8[DNA_CLASS_N];
    /* Characters other than A/C/G/T that this theme sprinkles into the
       rain, as Unicode code points, and how often (per thousand cells).
       Kept inside the BMP on purpose: emoji are double width and would
       tear the grid in half. */
    int n_symbols;
    unsigned int symbols[48];
    int symbol_rate;         /* per thousand cells, sprinkled         */
    int symbol_strand_rate;  /* percent of strands made entirely of   */
                             /* them, where no motif is falling       */
} dna_theme;

static const dna_theme dna_themes[] = {
    {
        "matrix", "green rain, one colour per motif class (default)",
        T_NONE, T_NONE,          /* keep the terminal's background */
        46, T_GREEN,
        T_NONE, T_NONE,
        231, T_WHITE,
        10,
        { 208, 213, 220,  51, 183, 203, 170, 141,  39, 252 },
        { T_YELLOW, T_MAGENTA, T_YELLOW, T_CYAN, T_MAGENTA,
          T_RED, T_MAGENTA, T_BLUE, T_BLUE, T_WHITE },
        0, { 0 }, 0, 0
    },
    {
        "mono", "white on black, accents in greys",
        16, T_BLACK,
        250, T_WHITE,
        T_NONE, T_NONE,
        231, T_WHITE,
        4,
        { 231, 250, 244, 238 },
        { T_WHITE, T_WHITE, T_WHITE, T_WHITE },
        0, { 0 }, 0, 0
    },
    {
        "paper", "black on white, like a printed gel",
        231, T_WHITE,
        238, T_BLACK,
        T_NONE, T_NONE,
        16, T_BLACK,
        6,
        { 124,  54,  94,  23, 130,  58 },
        { T_RED, T_MAGENTA, T_YELLOW, T_BLUE, T_RED, T_GREEN },
        0, { 0 }, 0, 0
    },
    {
        "amber", "amber monochrome, 1970s terminal",
        16, T_BLACK,
        172, T_YELLOW,
        T_NONE, T_NONE,
        229, T_YELLOW,
        4,
        { 214, 229, 166, 94 },
        { T_YELLOW, T_WHITE, T_RED, T_YELLOW },
        0, { 0 }, 0, 0
    },
    {
        "cyberpunk", "cyan rain, magenta heads, neon accents",
        16, T_BLACK,
        51, T_CYAN,
        T_NONE, T_NONE,
        201, T_MAGENTA,
        6,
        { 201,  51, 226, 141, 208,  46 },
        { T_MAGENTA, T_CYAN, T_YELLOW, T_MAGENTA, T_RED, T_GREEN },
        0, { 0 }, 0, 0
    },
    {
        "barbie", "hot pink on pale pink, hearts",
        225, T_WHITE,
        198, T_MAGENTA,
        T_NONE, T_NONE,
        161, T_RED,
        5,
        { 161,  91, 126,  57, 136 },
        { T_MAGENTA, T_MAGENTA, T_RED, T_BLUE, T_YELLOW },
        2, { 0x2665, 0x2764 }, 15, 6
    },
    {
        "christmas", "red and green strands, gold heads, snowflakes",
        16, T_BLACK,
        34, T_GREEN,
        160, T_RED,
        220, T_YELLOW,
        5,
        { 196,  46, 220, 231,  28 },
        { T_RED, T_GREEN, T_YELLOW, T_WHITE, T_GREEN },
        3, { 0x2744, 0x2605, 0x273B }, 18, 7
    },
    {
        "hanukkah", "blue and white, candle gold, Hebrew letters and stars",
        16, T_BLACK,
        33, T_BLUE,
        231, T_WHITE,
        220, T_YELLOW,
        5,
        {  39, 231, 220,  75, 153 },
        { T_BLUE, T_WHITE, T_YELLOW, T_CYAN, T_WHITE },
        42, {
          0x05D0, 0x05D1, 0x05D2, 0x05D3, 0x05D4, 0x05D5, 0x05D6, 0x05D7,
          0x05D8, 0x05D9, 0x05DB, 0x05DC, 0x05DE, 0x05E0, 0x05E1, 0x05E2,
          0x05E4, 0x05E6, 0x05E7, 0x05E8, 0x05E9, 0x05EA, 0x05DA, 0x05DD,
          0x05DF, 0x05E3, 0x05E5, 0x2135, 0x2136, 0x2137, 0x2138, 0x05E0,
          0x05D2, 0x05D4, 0x05E9, 0x2721, 0x2721, 0x2721, 0x2721, 0x2736,
          0x2736, 0x26B9
        }, 16, 30
    },
    {
        "neon", "white rain, acid green heads, neon accents",
        16, T_BLACK,
        231, T_WHITE,
        T_NONE, T_NONE,
        118, T_GREEN,
        5,
        { 118, 201,  87, 226, 165 },
        { T_GREEN, T_MAGENTA, T_CYAN, T_YELLOW, T_MAGENTA },
        0, { 0 }, 0, 0
    },
    {
        "ice", "pale blues on deep navy, the odd snowflake",
        17, T_BLUE,
        45, T_CYAN,
        T_NONE, T_NONE,
        231, T_WHITE,
        5,
        { 231, 123,  87, 111, 159 },
        { T_WHITE, T_CYAN, T_CYAN, T_BLUE, T_WHITE },
        1, { 0x2744 }, 10, 4
    }
};

#define DNA_THEME_N ((int)(sizeof(dna_themes) / sizeof(dna_themes[0])))

#endif /* DNA_THEMES_H */
