/*
    dna_plasmid.h — rain your own sequence instead of the built-in motifs.

    Part of neomycin (dnamatrix), a fork of cmatrix (GPL-3.0-or-later).
    Copyright (C) 2026 Michael Sedbon

    Reads a FASTA or GenBank file. In plasmid mode every strand falls
    through consecutive bases of that sequence, so what rains down the
    screen really is the plasmid, and a strand crossing an annotated
    feature lights it up and names it.

    Two sources of labels, annotations first:

      * features from the file's FEATURES table (GenBank only), and
      * exact matches of the built-in motif table anywhere in the
        sequence, which is what gives a bare FASTA file its labels.

    Where they overlap the annotation wins, and where two annotations
    overlap the shorter one wins, so an EcoRI site inside a CDS does not
    hide the CDS and the CDS does not hide a promoter inside it.

    Nothing here verifies anything: a feature is called whatever the file
    calls it, and a scanned hit is an exact string match, not a
    prediction. Joined and complement locations are reduced to their
    first..last span, which is right for ordinary plasmid features and
    wrong for a spliced gene — it will say so when it does that.
*/

#ifndef DNA_PLASMID_H
#define DNA_PLASMID_H

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "dna_motifs.h"

#define DNA_FEAT_NAME 38
#define DNA_FEAT_MAX_LEN 30000   /* mpos is a short; skip anything longer */

typedef struct {
    char name[DNA_FEAT_NAME + 1];
    long start;          /* 0-based, inclusive */
    long end;            /* 0-based, inclusive */
    int cls;             /* dna_class, for the colour */
    int annotated;       /* 1 from the file, 0 scanned from the motif table */
} dna_feature;

static char *plasmid_seq = NULL;      /* uppercase, no line breaks */
static long plasmid_len = 0;
static char plasmid_name[64] = "";
static dna_feature *plasmid_feat = NULL;
static int plasmid_feat_n = 0;
static int *plasmid_at = NULL;        /* per base: feature index, or -1 */
static int plasmid_joined = 0;        /* locations we flattened */

/* GenBank feature key -> the class whose colour it gets. */
static int dna_feature_class(const char *type) {
    struct { const char *key; int cls; } map[] = {
        { "promoter",     CL_PROMOTER },
        { "regulatory",   CL_PROMOTER },
        { "terminator",   CL_TERMINATOR },
        { "RBS",          CL_RBS },
        { "CDS",          CL_CDS },
        { "gene",         CL_CDS },
        { "mRNA",         CL_CDS },
        { "ncRNA",        CL_CDS },
        { "tRNA",         CL_CDS },
        { "rRNA",         CL_CDS },
        { "protein_bind", CL_OPERATOR },
        { "misc_binding", CL_OPERATOR },
        { "operator",     CL_OPERATOR },
        { "rep_origin",   CL_ORI },
        { "oriT",         CL_ORI },
        { "sig_peptide",  CL_TAG },
        { "mat_peptide",  CL_TAG },
        { "misc_recomb",  CL_RECOMB },
        { "LTR",          CL_RECOMB },
        { "primer_bind",  CL_RE },
        { "misc_feature", CL_MARKER }
    };
    size_t i;

    for (i = 0; i < sizeof(map) / sizeof(map[0]); i++) {
        if (strcmp(type, map[i].key) == 0) {
            return map[i].cls;
        }
    }
    return CL_MARKER;
}

static void plasmid_add(const char *name, long start, long end, int cls,
                        int annotated) {
    static int cap = 0;
    dna_feature *f;

    /* The FEATURES table comes before ORIGIN, so the length is still
       unknown here: anything past the end is dropped afterwards. */
    if (start < 0 || end < start) {
        return;
    }
    if (plasmid_len > 0 && end >= plasmid_len) {
        return;
    }
    if (end - start + 1 > DNA_FEAT_MAX_LEN) {
        return;
    }
    if (end - start + 1 < 4) {
        return;   /* a 1 bp marker would be labelled off a single base */
    }
    if (plasmid_feat_n >= 30000) {
        return;   /* the cell's feature index is a short */
    }
    if (plasmid_feat_n >= cap) {
        int want = cap ? cap * 2 : 64;
        dna_feature *grown = (dna_feature *)
            realloc(plasmid_feat, (size_t) want * sizeof(dna_feature));
        if (grown == NULL) {
            return;
        }
        plasmid_feat = grown;
        cap = want;
    }
    f = &plasmid_feat[plasmid_feat_n++];
    memset(f, 0, sizeof(*f));
    strncpy(f->name, name, DNA_FEAT_NAME);
    f->name[DNA_FEAT_NAME] = '\0';
    /* /note is often a sentence. Cut it at a word, with an ASCII ellipsis
       so the callout's width is still its printed width. */
    if (strlen(name) > 30) {
        int cut = 27;
        while (cut > 12 && f->name[cut] != ' ') {
            cut--;
        }
        if (f->name[cut] != ' ') {
            cut = 27;
        }
        f->name[cut] = '\0';
        strcat(f->name, "...");
    }
    f->start = start;
    f->end = end;
    f->cls = cls;
    f->annotated = annotated;
}

/* "complement(join(12..34,56..78))" -> 11, 77. Everything but the first
   and last coordinate is dropped; plasmid_joined records that. */
static int plasmid_parse_location(const char *loc, long *start, long *end) {
    long lo = -1, hi = -1;
    const char *p = loc;

    if (strstr(loc, "join") != NULL || strstr(loc, "order") != NULL) {
        plasmid_joined++;
    }
    while (*p) {
        if (isdigit((unsigned char) *p)) {
            long v = strtol(p, (char **) &p, 10);
            if (lo < 0 || v < lo) {
                lo = v;
            }
            if (v > hi) {
                hi = v;
            }
        } else {
            p++;
        }
    }
    if (lo < 1 || hi < lo) {
        return 0;
    }
    *start = lo - 1;             /* GenBank counts from 1 */
    *end = hi - 1;
    return 1;
}

/* Pull a qualifier value: /label="x" or /label=x */
static int plasmid_qualifier(const char *line, const char *key,
                             char *out, size_t n) {
    const char *p = strstr(line, key);
    size_t i = 0;

    if (p == NULL) {
        return 0;
    }
    p += strlen(key);
    if (*p != '=') {
        return 0;
    }
    p++;
    if (*p == '"') {
        p++;
    }
    while (*p && *p != '"' && *p != '\n' && i + 1 < n) {
        out[i++] = *p++;
    }
    out[i] = '\0';
    return i > 0;
}

static char *plasmid_slurp(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    char *buf;
    size_t n, cap = 1 << 16;

    if (f == NULL) {
        return NULL;
    }
    buf = (char *) malloc(cap);
    n = 0;
    while (buf != NULL) {
        size_t got = fread(buf + n, 1, cap - n - 1, f);
        n += got;
        if (n + 1 < cap) {
            break;
        }
        cap *= 2;
        buf = (char *) realloc(buf, cap);
    }
    fclose(f);
    if (buf == NULL) {
        return NULL;
    }
    buf[n] = '\0';
    *len = n;
    return buf;
}

static void plasmid_append_seq(const char *line, long *n, size_t *cap) {
    const char *p;

    for (p = line; *p && *p != '\n'; p++) {
        if (isalpha((unsigned char) *p)) {
            if ((size_t) (*n + 2) > *cap) {
                size_t want = *cap ? *cap * 2 : 4096;
                char *grown = (char *) realloc(plasmid_seq, want);
                if (grown == NULL) {
                    return;
                }
                plasmid_seq = grown;
                *cap = want;
            }
            plasmid_seq[(*n)++] = (char) toupper((unsigned char) *p);
        }
    }
}

/* Build the per-base lookup. Annotations beat scanned hits; between two
   of the same kind the shorter one wins, so the most specific label is
   the one you see. */
static void plasmid_index(void) {
    long i;
    int k;

    plasmid_at = (int *) malloc((size_t) plasmid_len * sizeof(int));
    if (plasmid_at == NULL) {
        return;
    }
    for (i = 0; i < plasmid_len; i++) {
        plasmid_at[i] = -1;
    }
    for (k = 0; k < plasmid_feat_n; k++) {
        dna_feature *f = &plasmid_feat[k];
        long flen = f->end - f->start + 1;

        for (i = f->start; i <= f->end; i++) {
            int cur = plasmid_at[i];

            if (cur < 0) {
                plasmid_at[i] = k;
                continue;
            }
            if (plasmid_feat[cur].annotated != f->annotated) {
                if (f->annotated) {
                    plasmid_at[i] = k;
                }
                continue;
            }
            if (flen < plasmid_feat[cur].end - plasmid_feat[cur].start + 1) {
                plasmid_at[i] = k;
            }
        }
    }
}

/* Exact matches of the built-in motifs, which is what labels a FASTA. */
static void plasmid_scan_motifs(void) {
    int m;

    for (m = 0; m < DNA_MOTIF_N; m++) {
        const char *s = dna_motifs[m].seq;
        long n = (long) strlen(s), i;

        if (n < 4 || n > plasmid_len) {
            continue;   /* 6-mers would carpet the whole sequence */
        }
        for (i = 0; i + n <= plasmid_len; i++) {
            if (memcmp(plasmid_seq + i, s, (size_t) n) == 0) {
                plasmid_add(dna_motifs[m].name, i, i + n - 1,
                            dna_motifs[m].cls, 0);
            }
        }
    }
}

/*
   Load path as FASTA or GenBank. Returns 1 on success, 0 with a reason
   in err. scan adds built-in motif hits on top of the annotations.
*/
static int plasmid_load(const char *path, int scan, char *err, size_t errn) {
    size_t flen = 0, cap = 0;
    char *text = plasmid_slurp(path, &flen);
    char *line, *next;
    long n = 0;
    int in_features = 0, in_origin = 0;
    char cur_type[32] = "", cur_name[DNA_FEAT_NAME + 1] = "";
    long cur_start = -1, cur_end = -1;
    int have_feature = 0, fasta = 0;

    if (text == NULL) {
        snprintf(err, errn, "cannot read %s", path);
        return 0;
    }

    for (line = text; line != NULL && *line; line = next) {
        next = strchr(line, '\n');
        if (next != NULL) {
            *next = '\0';
            next++;
        }

        if (line[0] == '>') {           /* FASTA header */
            fasta = 1;
            if (plasmid_name[0] == '\0') {
                size_t i = 0;
                const char *p = line + 1;
                while (*p && !isspace((unsigned char) *p)
                       && i + 1 < sizeof(plasmid_name)) {
                    plasmid_name[i++] = *p++;
                }
                plasmid_name[i] = '\0';
            }
            continue;
        }
        if (fasta) {
            plasmid_append_seq(line, &n, &cap);
            continue;
        }

        if (strncmp(line, "LOCUS", 5) == 0) {
            sscanf(line + 5, "%63s", plasmid_name);
            continue;
        }
        if (strncmp(line, "FEATURES", 8) == 0) {
            in_features = 1;
            continue;
        }
        if (strncmp(line, "ORIGIN", 6) == 0) {
            in_features = 0;
            in_origin = 1;
            continue;
        }
        if (strncmp(line, "//", 2) == 0) {
            in_origin = 0;
            continue;
        }

        if (in_origin) {
            plasmid_append_seq(line, &n, &cap);
            continue;
        }

        if (in_features) {
            /* A feature key starts in column 6; qualifiers are deeper. */
            int indent = 0;
            while (line[indent] == ' ') {
                indent++;
            }
            if (indent == 0) {
                in_features = 0;
                continue;
            }
            if (indent <= 5 && line[indent] != '/') {
                char type[32], loc[512];

                if (have_feature && cur_start >= 0) {
                    plasmid_add(cur_name[0] ? cur_name : cur_type,
                                cur_start, cur_end,
                                dna_feature_class(cur_type), 1);
                }
                have_feature = 0;
                cur_name[0] = '\0';
                cur_start = cur_end = -1;
                if (sscanf(line, "%31s %511s", type, loc) == 2) {
                    strncpy(cur_type, type, sizeof(cur_type) - 1);
                    cur_type[sizeof(cur_type) - 1] = '\0';
                    if (strcmp(cur_type, "source") != 0
                        && plasmid_parse_location(loc, &cur_start, &cur_end)) {
                        have_feature = 1;
                    }
                }
                continue;
            }
            if (have_feature && cur_name[0] == '\0') {
                /* First qualifier that names the thing wins. */
                if (!plasmid_qualifier(line, "/label", cur_name, sizeof(cur_name))
                    && !plasmid_qualifier(line, "/gene", cur_name, sizeof(cur_name))
                    && !plasmid_qualifier(line, "/standard_name", cur_name,
                                          sizeof(cur_name))
                    && !plasmid_qualifier(line, "/product", cur_name,
                                          sizeof(cur_name))
                    && !plasmid_qualifier(line, "/note", cur_name, sizeof(cur_name))) {
                    cur_name[0] = '\0';
                }
            }
        }
    }
    if (have_feature && cur_start >= 0) {
        plasmid_add(cur_name[0] ? cur_name : cur_type, cur_start, cur_end,
                    dna_feature_class(cur_type), 1);
    }
    free(text);

    plasmid_len = n;
    if (plasmid_len < 8) {
        snprintf(err, errn, "no sequence found in %s", path);
        return 0;
    }
    plasmid_seq[plasmid_len] = '\0';

    /* Features were added before the length was known. */
    {
        int k, keep = 0;
        for (k = 0; k < plasmid_feat_n; k++) {
            if (plasmid_feat[k].end < plasmid_len) {
                plasmid_feat[keep++] = plasmid_feat[k];
            }
        }
        plasmid_feat_n = keep;
    }

    if (scan) {
        plasmid_scan_motifs();
    }
    plasmid_index();
    return plasmid_at != NULL;
}

#endif /* DNA_PLASMID_H */
