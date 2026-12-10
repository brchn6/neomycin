# examples

`pBR322.gb` is GenBank accession **J01749** — the complete sequence of
cloning vector pBR322, with GenBank's own feature annotation (50 features,
35 of them named). Fetched from NCBI:

```bash
curl "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=nuccore&id=J01749&rettype=gb&retmode=text" -o pBR322.gb
```

It is here so `-g` has something to rain out of the box:

```bash
./build/dnamatrix -g examples/pBR322.gb
```

Sequence data in GenBank records is public. Nothing else in this repository
is a sequence file, and nothing in it came from a lab notebook.
