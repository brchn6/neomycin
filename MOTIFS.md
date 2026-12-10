# dnamatrix motif table

The motif table lives in [dna_motifs.h](dna_motifs.h). This file documents what is
in it and, more importantly, how much you can trust it.

## ⚠ Provenance warning — read this before reusing any sequence

**Every sequence in `dna_motifs.h` was written from the model's memory and has not
been verified against a sequence database, a vector map, or a primary publication.**
That is acceptable for a screensaver and is *not* acceptable for a cloning design.

This conflicts with the lab's verify-before-citing rule (`CLAUDE.md`), so nothing here
is presented as a citation. If you want to use this table as a reference — or want the
screensaver to be correct — the sequences need checking one by one against the sources
named in the "check against" column below. Ask and that can be done as a separate pass.

Known specific caveats:

- **Consensus vs. instance.** `sigma70 -35 box` / `-10 box` are consensus hexamers, not
  sequences from any particular promoter. Real promoters deviate.
- **Tag sequences are codon choices, not facts.** `6xHis`, `FLAG`, `Strep-tag II` encode
  a defined peptide, but the DNA shown is one common codon usage among many.
- **`bla (AmpR) 5' end` and `aph (KanR) 5' end`** are the starts of genes as they appear
  in widely used vectors; allele differences between vectors are real and the exact
  bases here are the least reliable entries in the table.
- **Restriction sites are palindromes or short words.** A 6 bp site turning up in the
  rain means six bases lined up, nothing more — it is not evidence of anything.
- **Orientation.** Everything is written 5′→3′ on one strand. The screensaver does not
  look for reverse complements, so a motif only ever appears in the sense given.

## Table

| Class | Name | Length | Check against |
|---|---|---|---|
| promoter | T7 promoter | 18 | pET series vector map / T7 consensus |
| promoter | T3 promoter | 18 | pBluescript vector map |
| promoter | SP6 promoter | 18 | pGEM series vector map |
| promoter | sigma70 -35 box | 6 | *E. coli* promoter consensus (textbook) |
| promoter | sigma70 -10 box | 6 | *E. coli* promoter consensus (textbook) |
| promoter | TATA box | 6 | eukaryotic core promoter consensus (textbook) |
| promoter | BBa_J23100 | 35 | iGEM Registry part page |
| promoter | BBa_J23119 | 35 | iGEM Registry part page |
| promoter | tac promoter | 29 | pKK223-3 / trc vector map |
| promoter | BBa_J23101 | 35 | iGEM Registry part page |
| promoter | BBa_J23106 | 35 | iGEM Registry part page |
| promoter | sigma54 -24 element | 7 | sigma54 promoter consensus (textbook) |
| promoter | lambda pR | 49 | phage lambda genome, GenBank |
| operator | lac operator O1 | 21 | *lacZ* regulatory region, GenBank |
| operator | tet operator tetO2 | 19 | Tn10 *tetR*/*tetA* operator region |
| operator | CAP site (lac) | 16 | *lac* promoter CAP site, GenBank |
| operator | tet operator tetO1 | 19 | Tn10 *tetR*/*tetA* operator region |
| operator | lambda operator OR1 | 17 | phage lambda OR region, GenBank |
| operator | lux box | 20 | *Vibrio fischeri* lux regulon literature |
| RBS | Shine-Dalgarno core | 6 | 16S rRNA anti-SD pairing (textbook) |
| RBS | RBS BBa_B0034 | 12 | iGEM Registry part page |
| RBS | Kozak sequence | 10 | Kozak consensus (textbook) |
| RBS | RBS BBa_B0030 | 15 | iGEM Registry part page |
| RBS | RBS BBa_B0032 | 13 | iGEM Registry part page |
| RBS | pET RBS (g10 leader) | 14 | pET series vector map |
| CDS/RNA | avGFP 5′ end | 24 | *Aequorea victoria* GFP, GenBank |
| CDS/RNA | EGFP/mCherry 5′ end | 21 | Clontech/Takara vector map |
| CDS/RNA | mRFP1 5′ end | 21 | iGEM BBa_E1010 part page |
| CDS/RNA | SpCas9 5′ end | 30 | *S. pyogenes* cas9, GenBank |
| CDS/RNA | sgRNA scaffold 5′ | 23 | SpCas9 sgRNA scaffold, published plasmid map |
| CDS/RNA | hammerhead core | 24 | hammerhead ribozyme literature |
| CDS/RNA | MS2 hairpin | 19 | MS2 coat protein binding site literature |
| CDS/RNA | T7 RNAP 5′ end | 24 | phage T7 gene 1, GenBank |
| tag | 6xHis tag | 18 | your own expression vector |
| tag | FLAG tag | 24 | your own expression vector |
| tag | Strep-tag II | 24 | IBA vector map |
| tag | HA tag | 27 | your own expression vector |
| tag | Myc tag | 30 | your own expression vector |
| tag | TEV protease site | 21 | TEV protease vector map |
| tag | thrombin site | 18 | pET-28 vector map |
| tag | SpyTag | 39 | SpyTag/SpyCatcher literature |
| tag | ssrA degradation tag | 33 | iGEM Registry part page / ssrA literature |
| tag | (G4S) linker | 15 | representative codons — any flexible linker |
| terminator | T7 terminator | 48 | pET series vector map |
| terminator | T7Te terminator | 34 | iGEM Registry part page |
| terminator | poly(A) signal | 6 | eukaryotic poly(A) consensus (textbook) |
| recombinase | loxP | 34 | Cre/lox literature |
| recombinase | FRT | 34 | Flp/FRT literature |
| recombinase | rox (Dre) | 32 | Dre/rox literature |
| origin | DnaA box (oriC) | 9 | *E. coli* oriC consensus |
| origin | yeast ARS consensus | 11 | ARS consensus sequence literature |
| marker | bla (AmpR) 5′ end | 30 | pUC19 GenBank record |
| marker | aph (KanR) 5′ end | 26 | Tn5 / pET-28 GenBank record |
| marker | cat (CmR) 5′ end | 27 | pACYC184 GenBank record |
| restriction | BioBrick prefix | 20 | iGEM assembly standard RFC[10] |
| restriction | BioBrick suffix | 21 | iGEM assembly standard RFC[10] |
| restriction | EcoRI | 6 | REBASE |
| restriction | BamHI | 6 | REBASE |
| restriction | HindIII | 6 | REBASE |
| restriction | XbaI | 6 | REBASE |
| restriction | SpeI | 6 | REBASE |
| restriction | PstI | 6 | REBASE |
| restriction | SalI | 6 | REBASE |
| restriction | XhoI | 6 | REBASE |
| restriction | NdeI | 6 | REBASE |
| restriction | NcoI | 6 | REBASE |
| restriction | KpnI | 6 | REBASE |
| restriction | BglII | 6 | REBASE |
| restriction | NotI | 8 | REBASE |
| restriction | BsaI | 6 | REBASE |
| restriction | BsmBI | 6 | REBASE |
| restriction | BbsI | 6 | REBASE |
| restriction | SapI | 7 | REBASE |
| restriction | I-SceI | 18 | homing endonuclease literature |
| restriction | SmaI | 6 | REBASE |
| restriction | SacI | 6 | REBASE |
| restriction | SacII | 6 | REBASE |
| restriction | EcoRV | 6 | REBASE |
| restriction | PvuII | 6 | REBASE |
| restriction | NheI | 6 | REBASE |
| restriction | SphI | 6 | REBASE |
| restriction | MluI | 6 | REBASE |
| restriction | ApaI | 6 | REBASE |
| restriction | AatII | 6 | REBASE |
| restriction | AvrII | 6 | REBASE |
| restriction | AgeI | 6 | REBASE |
| restriction | ClaI | 6 | REBASE |
| restriction | AflII | 6 | REBASE |
| restriction | BsrGI | 6 | REBASE |
| restriction | NsiI | 6 | REBASE |
| restriction | StuI | 6 | REBASE |
| restriction | ScaI | 6 | REBASE |
| restriction | DraI | 6 | REBASE |
| restriction | SnaBI | 6 | REBASE |
| restriction | NruI | 6 | REBASE |
| restriction | BspEI | 6 | REBASE |
| restriction | EagI | 6 | REBASE |
| restriction | BstBI | 6 | REBASE |
| restriction | BtgZI | 6 | REBASE |
| restriction | AarI | 7 | REBASE |
| restriction | AscI | 8 | REBASE |
| restriction | PacI | 8 | REBASE |
| restriction | FseI | 8 | REBASE |
| restriction | PmeI | 8 | REBASE |
| restriction | SbfI | 8 | REBASE |

`./dnamatrix -i` prints the same list from the binary, in colour, with the sequences.

## Palette

One colour per class, so a highlight tells you what kind of part it is before you
read the label. 256-colour terminals get the first column; 8-colour terminals fall
back to the second.

| Class | xterm-256 | Fallback | Appearance |
|---|---|---|---|
| promoter | 208 | yellow | orange |
| operator | 213 | magenta | pink |
| RBS / translation | 220 | yellow | gold |
| CDS / RNA | 51 | cyan | bright cyan |
| peptide tag | 183 | magenta | lavender |
| terminator | 203 | red | red |
| recombinase site | 170 | magenta | orchid |
| origin | 141 | blue | purple |
| selection marker | 39 | blue | azure |
| restriction / scar | 252 | white | light grey |

## How often each class appears

A motif is chosen by picking a *class* at random and then a motif within it, so the
twenty restriction sites do not drown out the three RBSs — each class gets roughly a
tenth of the hits regardless of how many entries it has. Add ten more enzymes and
enzymes still appear a tenth of the time.

## Adding your own

Add a row to `dna_motifs[]` in [dna_motifs.h](dna_motifs.h) and rebuild — the table is
sized automatically:

```c
{ "my part",  "ACGTACGTAC",  CL_PROMOTER },
```

Constraints: A/C/G/T only (the rain draws the characters literally). A motif is only
ever *chosen* if it fits on screen with two rows to spare, so anything longer than
`LINES - 4` never appears at all — the 48 bp T7 terminator needs a terminal about 52 rows
tall. Once chosen it may of course be partly off screen while it scrolls in or out, and
its label carries an ellipsis while that is true.
