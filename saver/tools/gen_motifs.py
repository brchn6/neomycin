#!/usr/bin/env python3
# Part of neomycin (dnamatrix), a fork of cmatrix.
# Copyright (C) 2026 Michael Sedbon
# Licensed under the GNU General Public License v3 or later; see COPYING.
"""Generate saver/Sources/Motifs.swift and the MOTIFS.md table from dna_motifs.h.

The C program and the macOS screen saver must never disagree about a sequence,
so the header is the single source of truth and both the Swift table and the
documented table are generated from it. build.sh runs this on every build.
"""
import pathlib
import re

root = pathlib.Path(__file__).resolve().parents[2]
hdr = (root / "dna_motifs.h").read_text()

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

print("wrote %d motifs in %d classes (Motifs.swift + MOTIFS.md)"
      % (len(motifs), len(order)))
