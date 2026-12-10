/*
    dna_motifs.h — synbio motif table and highlight palette for dnamatrix

    Part of dnamatrix, a fork of cmatrix (GPL-3.0-or-later).

    !! SEQUENCE PROVENANCE !!
    The sequences below were written from the model's memory and are NOT
    verified against a sequence database. See MOTIFS.md. They are fine for a
    screensaver; do not copy them into a cloning design without checking them
    against the primary source (REBASE, iGEM Registry, the vector's GenBank
    record).
*/

#ifndef DNA_MOTIFS_H
#define DNA_MOTIFS_H

/* ------------------------------------------------------------------ *
 *  Palette — one colour per functional class.
 *  fg256 is used when the terminal has >= 256 colours, otherwise the
 *  8-colour fallback.
 * ------------------------------------------------------------------ */

enum dna_class {
    CL_PROMOTER = 0,
    CL_OPERATOR,
    CL_RBS,
    CL_CDS,
    CL_TAG,
    CL_TERMINATOR,
    CL_RECOMB,
    CL_ORI,
    CL_MARKER,
    CL_RE,
    DNA_CLASS_N
};

typedef struct {
    const char *label;   /* shown by -i */
    int fg256;           /* xterm-256 colour index */
    int fg8;             /* COLOR_* fallback, filled in at runtime */
} dna_palette_entry;

/* fg8 values are patched in main() because COLOR_* are not constants
   we can rely on before curses.h is included; order matches enum above. */
static dna_palette_entry dna_palette[DNA_CLASS_N] = {
    { "promoter",            208, 0 },  /* orange     */
    { "operator",            213, 0 },  /* pink       */
    { "RBS / translation",   220, 0 },  /* gold       */
    { "CDS / RNA",            51, 0 },  /* bright cyan*/
    { "peptide tag",         183, 0 },  /* lavender   */
    { "terminator",          203, 0 },  /* red        */
    { "recombinase site",    170, 0 },  /* orchid     */
    { "origin",              141, 0 },  /* purple     */
    { "selection marker",     39, 0 },  /* azure      */
    { "restriction / scar",  252, 0 }   /* light grey */
};

/* ------------------------------------------------------------------ *
 *  Motifs
 * ------------------------------------------------------------------ */

typedef struct {
    const char *name;    /* drawn in the callout box */
    const char *seq;     /* A/C/G/T only, 5' -> 3'   */
    int cls;             /* enum dna_class           */
} dna_motif;

static const dna_motif dna_motifs[] = {
    /* --- phage / sigma-70 / eukaryotic promoters ------------------ */
    { "T7 promoter",          "TAATACGACTCACTATAG",               CL_PROMOTER },
    { "T3 promoter",          "AATTAACCCTCACTAAAG",               CL_PROMOTER },
    { "SP6 promoter",         "ATTTAGGTGACACTATAG",               CL_PROMOTER },
    { "sigma70 -35 box",      "TTGACA",                           CL_PROMOTER },
    { "sigma70 -10 box",      "TATAAT",                           CL_PROMOTER },
    { "TATA box",             "TATAAA",                           CL_PROMOTER },
    { "BBa_J23100",           "TTGACGGCTAGCTCAGTCCTAGGTACAGTGCTAGC", CL_PROMOTER },
    { "BBa_J23119",           "TTGACAGCTAGCTCAGTCCTAGGTATAATGCTAGC", CL_PROMOTER },
    { "tac promoter",         "TTGACAATTAATCATCGGCTCGTATAATG",    CL_PROMOTER },
    { "BBa_J23101",           "TTTACAGCTAGCTCAGTCCTAGGTATTATGCTAGC", CL_PROMOTER },
    { "BBa_J23106",           "TTTACGGCTAGCTCAGTCCTAGGTATAGTGCTAGC", CL_PROMOTER },
    { "sigma54 -24 element",  "TGGCACG",                          CL_PROMOTER },
    { "lambda pR",
      "TAACACCGTGCGTGTTGACTATTTTACCTCTGGCGGTGATAATGGTTGC",         CL_PROMOTER },

    /* --- operators ------------------------------------------------ */
    { "lac operator O1",      "AATTGTGAGCGGATAACAATT",            CL_OPERATOR },
    { "tet operator tetO2",   "TCCCTATCAGTGATAGAGA",              CL_OPERATOR },
    { "CAP site (lac)",       "TGTGAGTTAGCTCACT",                 CL_OPERATOR },
    { "tet operator tetO1",   "ACTCTATCATTGATAGAGT",              CL_OPERATOR },
    { "lambda operator OR1",  "TATCACCGCCAGTGGTA",                CL_OPERATOR },
    { "lux box",              "ACCTGTAGGATCGTACAGGT",             CL_OPERATOR },

    /* --- translation initiation ----------------------------------- */
    { "Shine-Dalgarno core",  "AGGAGG",                           CL_RBS },
    { "RBS BBa_B0034",        "AAAGAGGAGAAA",                     CL_RBS },
    { "Kozak sequence",       "GCCACCATGG",                       CL_RBS },
    { "RBS BBa_B0030",        "ATTAAAGAGGAGAAA",                  CL_RBS },
    { "RBS BBa_B0032",        "TCACACAGGAAAG",                    CL_RBS },
    { "pET RBS (g10 leader)", "AAGGAGATATACAT",                   CL_RBS },

    /* --- coding / RNA parts --------------------------------------- */
    { "avGFP 5' end",         "ATGAGTAAAGGAGAAGAACTTTTC",         CL_CDS },
    { "EGFP/mCherry 5' end",  "ATGGTGAGCAAGGGCGAGGAG",            CL_CDS },
    { "mRFP1 5' end",         "ATGGCTTCCTCCGAAGACGTT",            CL_CDS },
    { "SpCas9 5' end",        "ATGGATAAGAAATACTCAATAGGCTTAGAT",   CL_CDS },
    { "sgRNA scaffold 5'",    "GTTTTAGAGCTAGAAATAGCAAG",          CL_CDS },
    { "hammerhead core",      "CTGATGAGTCCGTGAGGACGAAAC",         CL_CDS },
    { "MS2 hairpin",          "ACATGAGGATTACCCATGT",              CL_CDS },
    { "T7 RNAP 5' end",       "ATGAACACGATTAACATCGCTAAG",         CL_CDS },

    /* --- peptide tags and cleavage sites -------------------------- */
    { "6xHis tag",            "CACCACCACCACCACCAC",               CL_TAG },
    { "FLAG tag",             "GACTACAAAGACGATGACGACAAG",         CL_TAG },
    { "Strep-tag II",         "TGGAGCCACCCGCAGTTCGAAAAA",         CL_TAG },
    { "HA tag",               "TACCCATACGATGTTCCAGATTACGCT",      CL_TAG },
    { "Myc tag",              "GAACAAAAACTCATCTCAGAAGAGGATCTG",   CL_TAG },
    { "TEV protease site",    "GAAAACCTGTATTTTCAGGGC",            CL_TAG },
    { "thrombin site",        "CTGGTGCCGCGCGGCAGC",               CL_TAG },
    { "SpyTag",               "GCTCACATCGTTATGGTTGACGCTTACAAACCGACCAAG", CL_TAG },
    { "ssrA degradation tag", "GCAGCAAACGACGAAAACTACGCTTTAGCAGCT", CL_TAG },
    { "(G4S) linker",         "GGTGGCGGTGGCTCT",                  CL_TAG },

    /* --- terminators ---------------------------------------------- */
    { "T7 terminator",
      "CTAGCATAACCCCTTGGGGCCTCTAAACGGGTCTTGAGGGGTTTTTTG",          CL_TERMINATOR },
    { "T7Te terminator",      "TCACACTGGCTCACCTTCGGGTGGGCCTTTCTGC", CL_TERMINATOR },
    { "poly(A) signal",       "AATAAA",                           CL_TERMINATOR },

    /* --- recombinase sites ---------------------------------------- */
    { "loxP",                 "ATAACTTCGTATAATGTATGCTATACGAAGTTAT", CL_RECOMB },
    { "FRT",                  "GAAGTTCCTATTCTCTAGAAAGTATAGGAACTTC", CL_RECOMB },
    { "rox (Dre)",            "TAACTTTAAATAATGCCAATTATTTAAAGTTA", CL_RECOMB },

    /* --- replication ---------------------------------------------- */
    { "DnaA box (oriC)",      "TTATCCACA",                        CL_ORI },
    { "yeast ARS consensus",  "TTTTATGTTTA",                      CL_ORI },

    /* --- markers (representative vector sequence) ----------------- */
    { "bla (AmpR) 5' end",    "ATGAGTATTCAACATTTCCGTGTCGCCCTT",   CL_MARKER },
    { "aph (KanR) 5' end",    "ATGAGCCATATTCAACGGGAAACGTC",       CL_MARKER },
    { "cat (CmR) 5' end",     "ATGGAGAAAAAAATCACTGGATATACC",      CL_MARKER },

    /* --- cloning sites / scars ------------------------------------ */
    { "BioBrick prefix",      "GAATTCGCGGCCGCTTCTAG",             CL_RE },
    { "BioBrick suffix",      "TACTAGTAGCGGCCGCTGCAG",            CL_RE },
    { "EcoRI",                "GAATTC",                           CL_RE },
    { "BamHI",                "GGATCC",                           CL_RE },
    { "HindIII",              "AAGCTT",                           CL_RE },
    { "XbaI",                 "TCTAGA",                           CL_RE },
    { "SpeI",                 "ACTAGT",                           CL_RE },
    { "PstI",                 "CTGCAG",                           CL_RE },
    { "SalI",                 "GTCGAC",                           CL_RE },
    { "XhoI",                 "CTCGAG",                           CL_RE },
    { "NdeI",                 "CATATG",                           CL_RE },
    { "NcoI",                 "CCATGG",                           CL_RE },
    { "KpnI",                 "GGTACC",                           CL_RE },
    { "BglII",                "AGATCT",                           CL_RE },
    { "NotI",                 "GCGGCCGC",                         CL_RE },
    { "BsaI",                 "GGTCTC",                           CL_RE },
    { "BsmBI",                "CGTCTC",                           CL_RE },
    { "BbsI",                 "GAAGAC",                           CL_RE },
    { "SapI",                 "GCTCTTC",                          CL_RE },
    { "I-SceI",               "TAGGGATAACAGGGTAAT",               CL_RE },
    { "SmaI",                 "CCCGGG",                           CL_RE },
    { "SacI",                 "GAGCTC",                           CL_RE },
    { "SacII",                "CCGCGG",                           CL_RE },
    { "EcoRV",                "GATATC",                           CL_RE },
    { "PvuII",                "CAGCTG",                           CL_RE },
    { "NheI",                 "GCTAGC",                           CL_RE },
    { "SphI",                 "GCATGC",                           CL_RE },
    { "MluI",                 "ACGCGT",                           CL_RE },
    { "ApaI",                 "GGGCCC",                           CL_RE },
    { "AatII",                "GACGTC",                           CL_RE },
    { "AvrII",                "CCTAGG",                           CL_RE },
    { "AgeI",                 "ACCGGT",                           CL_RE },
    { "ClaI",                 "ATCGAT",                           CL_RE },
    { "AflII",                "CTTAAG",                           CL_RE },
    { "BsrGI",                "TGTACA",                           CL_RE },
    { "NsiI",                 "ATGCAT",                           CL_RE },
    { "StuI",                 "AGGCCT",                           CL_RE },
    { "ScaI",                 "AGTACT",                           CL_RE },
    { "DraI",                 "TTTAAA",                           CL_RE },
    { "SnaBI",                "TACGTA",                           CL_RE },
    { "NruI",                 "TCGCGA",                           CL_RE },
    { "BspEI",                "TCCGGA",                           CL_RE },
    { "EagI",                 "CGGCCG",                           CL_RE },
    { "BstBI",                "TTCGAA",                           CL_RE },
    { "BtgZI",                "GCGATG",                           CL_RE },
    { "AarI",                 "CACCTGC",                          CL_RE },
    { "AscI",                 "GGCGCGCC",                         CL_RE },
    { "PacI",                 "TTAATTAA",                         CL_RE },
    { "FseI",                 "GGCCGGCC",                         CL_RE },
    { "PmeI",                 "GTTTAAAC",                         CL_RE },
    { "SbfI",                 "CCTGCAGG",                         CL_RE }
};

#define DNA_MOTIF_N ((int)(sizeof(dna_motifs) / sizeof(dna_motifs[0])))

#endif /* DNA_MOTIFS_H */
