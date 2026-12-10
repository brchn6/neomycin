#!/usr/bin/env python3
# Part of neomycin (dnamatrix), a fork of cmatrix.
# Copyright (C) 2026 Michael Sedbon
# Licensed under the GNU General Public License v3 or later; see COPYING.
"""Generate the saver's Swift tables and the MOTIFS.md table from the C headers.

Writes saver/Sources/Motifs.swift from dna_motifs.h, saver/Sources/Themes.swift
from dna_themes.h, and the table in MOTIFS.md.

The C program and the macOS screen saver must never disagree about a sequence,
so the header is the single source of truth and both the Swift table and the
documented table are generated from it. build.sh runs this on every build.
"""
import pathlib
import re

root = pathlib.Path(__file__).resolve().parents[2]
hdr = (root / "dna_motifs.h").read_text()
thm = (root / "dna_themes.h").read_text()

CUBE = [0, 95, 135, 175, 215, 255]


def xterm_rgb(n):
    if 16 <= n <= 231:
        n -= 16
        return CUBE[n // 36], CUBE[(n % 36) // 6], CUBE[n % 6]
    if 232 <= n <= 255:
        v = 8 + 10 * (n - 232)
        return v, v, v
    raise ValueError(n)


# Where each motif should be checked, since none of them are verified.
# Anything not listed is a restriction enzyme and belongs in REBASE.
SOURCES = {
    "T7 promoter": "pET series vector map / T7 consensus",
    "T3 promoter": "pBluescript vector map",
    "SP6 promoter": "pGEM series vector map",
    "sigma70 -35 box": "*E. coli* promoter consensus (textbook)",
    "sigma70 -10 box": "*E. coli* promoter consensus (textbook)",
    "sigma54 -24 element": "sigma54 promoter consensus (textbook)",
    "TATA box": "eukaryotic core promoter consensus (textbook)",
    "BBa_J23100": "iGEM Registry part page",
    "BBa_J23101": "iGEM Registry part page",
    "BBa_J23106": "iGEM Registry part page",
    "BBa_J23119": "iGEM Registry part page",
    "tac promoter": "pKK223-3 / trc vector map",
    "lambda pR": "phage lambda genome, GenBank",
    "lac operator O1": "*lacZ* regulatory region, GenBank",
    "tet operator tetO1": "Tn10 *tetR*/*tetA* operator region",
    "tet operator tetO2": "Tn10 *tetR*/*tetA* operator region",
    "lambda operator OR1": "phage lambda OR region, GenBank",
    "lux box": "*Vibrio fischeri* lux regulon literature",
    "CAP site (lac)": "*lac* promoter CAP site, GenBank",
    "Shine-Dalgarno core": "16S rRNA anti-SD pairing (textbook)",
    "RBS BBa_B0030": "iGEM Registry part page",
    "RBS BBa_B0032": "iGEM Registry part page",
    "RBS BBa_B0034": "iGEM Registry part page",
    "pET RBS (g10 leader)": "pET series vector map",
    "Kozak sequence": "Kozak consensus (textbook)",
    "avGFP 5' end": "*Aequorea victoria* GFP, GenBank",
    "EGFP/mCherry 5' end": "Clontech/Takara vector map",
    "mRFP1 5' end": "iGEM BBa_E1010 part page",
    "SpCas9 5' end": "*S. pyogenes* cas9, GenBank",
    "sgRNA scaffold 5'": "SpCas9 sgRNA scaffold, published plasmid map",
    "hammerhead core": "hammerhead ribozyme literature",
    "MS2 hairpin": "MS2 coat protein binding site literature",
    "T7 RNAP 5' end": "phage T7 gene 1, GenBank",
    "6xHis tag": "your own expression vector",
    "FLAG tag": "your own expression vector",
    "HA tag": "your own expression vector",
    "Myc tag": "your own expression vector",
    "Strep-tag II": "IBA vector map",
    "TEV protease site": "TEV protease vector map",
    "thrombin site": "pET-28 vector map",
    "SpyTag": "SpyTag/SpyCatcher literature",
    "ssrA degradation tag": "iGEM Registry part page / ssrA literature",
    "(G4S) linker": "representative codons — any flexible linker",
    "T7 terminator": "pET series vector map",
    "T7Te terminator": "iGEM Registry part page",
    "poly(A) signal": "eukaryotic poly(A) consensus (textbook)",
    "loxP": "Cre/lox literature",
    "FRT": "Flp/FRT literature",
    "rox (Dre)": "Dre/rox literature",
    "DnaA box (oriC)": "*E. coli* oriC consensus",
    "yeast ARS consensus": "ARS consensus sequence literature",
    "bla (AmpR) 5' end": "pUC19 GenBank record",
    "aph (KanR) 5' end": "Tn5 / pET-28 GenBank record",
    "cat (CmR) 5' end": "pACYC184 GenBank record",
    "BioBrick prefix": "iGEM assembly standard RFC[10]",
    "BioBrick suffix": "iGEM assembly standard RFC[10]",
    "I-SceI": "homing endonuclease literature",
}

CLASS_DOC = {
    "CL_PROMOTER": "promoter",
    "CL_OPERATOR": "operator",
    "CL_RBS": "RBS",
    "CL_CDS": "CDS/RNA",
    "CL_TAG": "tag",
    "CL_TERMINATOR": "terminator",
    "CL_RECOMB": "recombinase",
    "CL_ORI": "origin",
    "CL_MARKER": "marker",
    "CL_RE": "restriction",
}

classes = re.search(r"enum dna_class \{(.*?)\}", hdr, re.S).group(1)
order = [c for c in re.findall(r"(CL_\w+)", classes) if c != "DNA_CLASS_N"]

pal = re.search(r"dna_palette\[DNA_CLASS_N\] = \{(.*?)\n\};", hdr, re.S).group(1)
pal_rows = re.findall(r'\{\s*"([^"]+)",\s*(\d+),\s*\d+\s*\}', pal)
assert len(pal_rows) == len(order), (len(pal_rows), len(order))

body = hdr.split("static const dna_motif dna_motifs[] = {")[1].split("\n};")[0]
motifs = re.findall(r'\{\s*"([^"]+)",\s*\n?\s*"([ACGT]+)",\s*(CL_\w+)\s*\}', body)
assert motifs, "no motifs parsed"

seen = {}
for name, seq, _ in motifs:
    if seq in seen:
        raise SystemExit("duplicate sequence: %r and %r are both %s"
                         % (seen[seq], name, seq))
    seen[seq] = name

# ---- Swift table -------------------------------------------------------
out = ["// Generated by saver/tools/gen_motifs.py from dna_motifs.h — do not edit.",
       "// Sequences are unverified; see MOTIFS.md.", "",
       "import Foundation", "", "struct DNAMotif {",
       "    let name: String", "    let seq: [UInt8]", "    let cls: Int", "}", "",
       "enum DNAClass {", "    static let names: [String] = ["]
for label, _ in pal_rows:
    out.append('        "%s",' % label)
out += ["    ]", "", "    static let colors: [(Double, Double, Double)] = ["]
for label, code in pal_rows:
    r, g, b = xterm_rgb(int(code))
    out.append("        (%.4f, %.4f, %.4f),   // %s (xterm %s)"
               % (r / 255, g / 255, b / 255, label, code))
out += ["    ]", "}", "", "let dnaMotifs: [DNAMotif] = ["]
for name, seq, cls in motifs:
    out.append('    DNAMotif(name: "%s", seq: Array("%s".utf8), cls: %d),'
               % (name.replace('"', '\\"'), seq, order.index(cls)))
out += ["]", ""]
(root / "saver/Sources/Motifs.swift").write_text("\n".join(out))

# ---- MOTIFS.md table ---------------------------------------------------
doc = root / "MOTIFS.md"
table = ["| Class | Name | Length | Check against |", "|---|---|---|---|"]
for name, seq, cls in motifs:
    table.append("| %s | %s | %d | %s |"
                 % (CLASS_DOC[cls], name.replace("'", "′"), len(seq),
                    SOURCES.get(name, "REBASE")))
md = doc.read_text()
head, rest = md.split("## Table", 1)
tail = "\n\n`./dnamatrix -i` prints" + rest.split("`./dnamatrix -i` prints", 1)[1]
doc.write_text(head + "## Table\n\n" + "\n".join(table) + tail)

# ---- Themes ------------------------------------------------------------
T = {"T_NONE": -1, "T_BLACK": 0, "T_RED": 1, "T_GREEN": 2, "T_YELLOW": 3,
     "T_BLUE": 4, "T_MAGENTA": 5, "T_CYAN": 6, "T_WHITE": 7}


def tok(v):
    if v in T:
        return T[v]
    return int(v, 16) if v.lower().startswith("0x") else int(v)


def swift_rgb(n, fallback=(0.0, 0.0, 0.0)):
    """A theme colour as a Swift tuple; -1 means 'no colour of its own'."""
    if n < 0:
        return "(%.4f, %.4f, %.4f)" % fallback
    r, g, b = xterm_rgb(n)
    return "(%.4f, %.4f, %.4f)" % (r / 255, g / 255, b / 255)


tbody = thm.split("static const dna_theme dna_themes[] = {")[1].rsplit("\n};", 1)[0]
themes = re.findall(r'\{\s*\n?\s*"([^"]+)",\s*"([^"]+)",(.*?)\n    \}', tbody, re.S)
assert themes, "no themes parsed"

tout = ["// Generated by saver/tools/gen_motifs.py from dna_themes.h — do not edit.",
        "", "import Foundation", "", "struct DNATheme {",
        "    let name: String", "    let blurb: String",
        "    let background: (Double, Double, Double)",
        "    let rain: (Double, Double, Double)",
        "    let rainAlt: (Double, Double, Double)?",
        "    let head: (Double, Double, Double)",
        "    let accents: [(Double, Double, Double)]",
        "    /// Extra characters this theme sprinkles into the rain.",
        "    let symbols: [UInt32]",
        "    /// How often, per thousand cells.",
        "    let symbolRate: Int",
        "    /// Percent of strands made entirely of them.",
        "    let symbolStrandRate: Int", "}", "",
        "let dnaThemes: [DNATheme] = ["]
for name, blurb, rest in themes:
    # hex first: "0x2721" would otherwise match the decimal pattern as "0"
    v = [tok(x) for x in re.findall(r"0x[0-9A-Fa-f]+|-?\d+|T_[A-Z]+", rest)]
    bg, _bg8, rain, _r8, alt, _a8, head, _h8, n = v[:9]
    accents = v[9:9 + n]
    # after the two accent arrays: n_symbols, the symbols, the rate
    k = 9 + 2 * n
    n_sym = v[k]
    syms = v[k + 1:k + 1 + n_sym] if n_sym else []
    rate = v[k + 1 + max(1, n_sym)]
    strand_rate = v[k + 2 + max(1, n_sym)]
    # A terminal theme can keep the terminal's own background; a screen
    # saver covers the whole display, so "no background" means black.
    tout.append('    DNATheme(name: "%s", blurb: "%s",' % (name, blurb))
    tout.append("             background: %s," % swift_rgb(bg))
    tout.append("             rain: %s," % swift_rgb(rain, (0.10, 0.90, 0.35)))
    tout.append("             rainAlt: %s,"
                % ("nil" if alt < 0 else swift_rgb(alt)))
    tout.append("             head: %s," % swift_rgb(head, (1.0, 1.0, 1.0)))
    tout.append("             accents: [%s],"
                % ", ".join(swift_rgb(a) for a in accents))
    tout.append("             symbols: [%s],"
                % ", ".join("0x%04X" % x for x in syms))
    tout.append("             symbolRate: %d, symbolStrandRate: %d),"
                % (rate, strand_rate))
tout += ["]", "",
         "func dnaTheme(named name: String) -> DNATheme? {",
         "    if name.caseInsensitiveCompare(\"random\") == .orderedSame {",
         "        return dnaThemes.randomElement()",
         "    }",
         "    return dnaThemes.first {",
         "        $0.name.caseInsensitiveCompare(name) == .orderedSame",
         "    }",
         "}", ""]
(root / "saver/Sources/Themes.swift").write_text("\n".join(tout))

print("wrote %d motifs in %d classes, %d themes (Motifs.swift, Themes.swift, MOTIFS.md)"
      % (len(motifs), len(order), len(themes)))
