// Plasmid.swift — read a FASTA or GenBank file and turn it into something
// that can rain: the sequence, plus the spans worth naming.
//
// A port of dna_plasmid.h, which is the version the terminal program uses.
// The two have to agree, because the same file should rain the same way in
// a terminal and on the lock screen.
//
// Deliberately small: this reads what SnapGene, Geneious and GenBank itself
// write, and gives up gracefully on anything else. It is a screen saver, not
// a sequence editor, and nothing here is written back to the file.

import Foundation

struct PlasmidFeature {
    var name: String
    var start: Int          // 0-based, inclusive
    var end: Int            // 0-based, inclusive
    var cls: Int
    var annotated: Bool     // true: from the file. false: our own motif table.
}

struct Plasmid {
    var name: String = ""
    var seq: [UInt8] = []           // A/C/G/T/N, upper case
    var features: [PlasmidFeature] = []
    /// Which feature covers each base, or -1. One winner per base: an
    /// annotation beats a scanned motif, and a shorter span beats a longer
    /// one, so a promoter inside a 3 kb CDS is still the thing you see.
    var at: [Int32] = []
    /// join(...) and complement(...) spans flattened to first..last.
    var flattenedLocations: Int = 0

    var isEmpty: Bool { seq.isEmpty }
}

enum PlasmidError: LocalizedError {
    case unreadable(String)
    case noSequence(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let p):  return "cannot read \(p)"
        case .noSequence(let p):  return "no sequence found in \(p)"
        }
    }
}

/// GenBank feature key -> one of our colour classes. The same map as
/// dna_feature_class() in dna_plasmid.h; the two must agree.
func dnaFeatureClass(_ type: String) -> Int {
    switch type {
    case "promoter", "regulatory":                 return CL.promoter
    case "terminator":                             return CL.terminator
    case "RBS":                                    return CL.rbs
    case "CDS", "gene", "mRNA", "ncRNA", "tRNA", "rRNA":
                                                   return CL.cds
    case "protein_bind", "misc_binding", "operator":
                                                   return CL.operatorSite
    case "rep_origin", "oriT":                     return CL.origin
    case "sig_peptide", "mat_peptide":             return CL.tag
    case "misc_recomb", "LTR":                     return CL.recombinase
    case "primer_bind":                            return CL.restriction
    default:                                       return CL.marker
    }
}

/// The class indices, in the order DNAClass.names lists them.
enum CL {
    static let promoter = 0, operatorSite = 1, rbs = 2, cds = 3, tag = 4
    static let terminator = 5, recombinase = 6, origin = 7
    static let marker = 8, restriction = 9
}

enum PlasmidReader {

    /// A/C/G/T/U/N out of a line, everything else (digits, spaces) dropped.
    static func appendSeq(_ line: String, _ seq: inout [UInt8]) {
        for u in line.utf8 {
            switch u {
            case 0x41, 0x61: seq.append(0x41)               // A
            case 0x43, 0x63: seq.append(0x43)               // C
            case 0x47, 0x67: seq.append(0x47)               // G
            case 0x54, 0x74, 0x55, 0x75: seq.append(0x54)   // T, U
            case 0x4E, 0x6E: seq.append(0x4E)               // N
            default: break
            }
        }
    }

    // MARK: - locations

    /// GenBank locations, flattened: "complement(join(3..5,9..12))" -> 2...11.
    /// A screen saver cannot rain a discontinuous feature in two places at
    /// once, and pretending the span is exact would be a lie, so the count
    /// of flattened locations is reported and shown by -i.
    static func parseLocation(_ raw: String,
                              flattened: inout Int) -> (Int, Int)? {
        var text = raw
        if text.contains("join") || text.contains("order")
            || text.contains("complement") {
            flattened += 1
        }
        text = text.replacingOccurrences(
            of: "[^0-9.,]", with: " ", options: .regularExpression)

        let numbers = text
            .replacingOccurrences(of: "..", with: " ")
            .split(whereSeparator: { $0 == " " || $0 == "," })
            .compactMap { Int($0) }
        guard let lo = numbers.min(), let hi = numbers.max(), lo >= 1 else {
            return nil
        }
        return (lo - 1, hi - 1)
    }

    /// The value of a qualifier line, unquoted.
    static func qualifier(_ line: String, _ key: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix(key + "=") else { return nil }
        var v = String(trimmed.dropFirst(key.count + 1))
        if v.hasPrefix("\"") { v.removeFirst() }
        if v.hasSuffix("\"") { v.removeLast() }
        return v.isEmpty ? nil : v
    }

    // MARK: - building

    private static func add(_ p: inout Plasmid, name: String,
                            start: Int, end: Int, cls: Int, annotated: Bool) {
        // The FEATURES table comes before ORIGIN, so the length is still
        // unknown here; anything past the end is dropped once it is known.
        guard start >= 0, end >= start else { return }
        guard end - start + 1 >= 4 else { return }   // a 1 bp marker would
                                                     // be named off one base
        guard end - start + 1 <= 30_000 else { return }
        guard p.features.count < 30_000 else { return }

        // /note is often a whole sentence. Cut it at a word, the same way
        // dna_plasmid.h does, so both read a file identically.
        var label = name
        if label.count > 30 {
            let chars = Array(label)
            var cut = 27
            while cut > 12 && chars[cut] != " " { cut -= 1 }
            if chars[cut] != " " { cut = 27 }
            label = String(chars[0..<cut]) + "..."
        }
        p.features.append(PlasmidFeature(name: label, start: start, end: end,
                                         cls: cls, annotated: annotated))
    }

    // MARK: - reading

    static func load(_ path: String, scanMotifs: Bool = true) throws -> Plasmid {
        guard let raw = try? String(contentsOfFile: path, encoding: .utf8) else {
            throw PlasmidError.unreadable(path)
        }
        var p = Plasmid()
        var inFeatures = false, inOrigin = false, fasta = false
        var cur: (name: String, key: String, start: Int, end: Int, cls: Int)?
        var seq: [UInt8] = []

        func flushFeature() {
            if let f = cur {
                add(&p, name: f.name.isEmpty ? f.key : f.name,
                    start: f.start, end: f.end, cls: f.cls, annotated: true)
            }
            cur = nil
        }

        for line in raw.split(separator: "\n", omittingEmptySubsequences: false) {
            let text = String(line)

            if text.hasPrefix(">") {                       // FASTA header
                fasta = true
                if p.name.isEmpty {
                    p.name = String(text.dropFirst()
                        .split(separator: " ").first ?? "")
                }
                continue
            }
            if fasta { appendSeq(text, &seq); continue }
            if text.hasPrefix("LOCUS") {
                let parts = text.split(separator: " ", omittingEmptySubsequences: true)
                if parts.count > 1 { p.name = String(parts[1]) }
                continue
            }
            if text.hasPrefix("FEATURES") { inFeatures = true; continue }
            if text.hasPrefix("ORIGIN") {
                flushFeature(); inFeatures = false; inOrigin = true; continue
            }
            if text.hasPrefix("//") { inOrigin = false; continue }

            if inFeatures {
                let indent = text.prefix(while: { $0 == " " }).count
                if indent == 0 { flushFeature(); inFeatures = false; continue }

                let body = text.trimmingCharacters(in: .whitespaces)
                if indent <= 5 && !body.hasPrefix("/") {
                    flushFeature()
                    let parts = body.split(separator: " ",
                                           maxSplits: 1,
                                           omittingEmptySubsequences: true)
                    guard parts.count == 2,
                          let span = parseLocation(String(parts[1]),
                                                   flattened: &p.flattenedLocations)
                    else { continue }
                    let key = String(parts[0])
                    if key == "source" { continue }   // spans the whole file
                    cur = (name: "", key: key, start: span.0, end: span.1,
                           cls: dnaFeatureClass(key))
                } else if cur != nil && cur!.name.isEmpty {
                    // Prefer a short identifier over prose.
                    for key in ["/label", "/gene", "/standard_name",
                                "/product", "/note"] {
                        if let v = qualifier(body, key) { cur!.name = v; break }
                    }
                }
                continue
            }

            if inOrigin { appendSeq(text, &seq) }
        }
        flushFeature()

        guard seq.count >= 8 else { throw PlasmidError.noSequence(path) }
        p.seq = seq
        if p.name.isEmpty { p.name = (path as NSString).lastPathComponent }

        // features that ran past the end are dropped now the length is known
        p.features.removeAll { $0.end >= seq.count }
        if scanMotifs { scan(&p) }
        index(&p)
        return p
    }

    /// Exact occurrences of the built-in parts, so an unannotated FASTA
    /// still lights up and an annotated file gains what it never had.
    private static func scan(_ p: inout Plasmid) {
        let n = p.seq.count
        guard n > 0 else { return }
        for (_, m) in dnaMotifs.enumerated() {
            let pat = m.seq
            guard pat.count >= 6, pat.count <= n else { continue }
            var i = 0
            while i + pat.count <= n {
                var hit = true
                for k in 0..<pat.count where p.seq[i + k] != pat[k] {
                    hit = false; break
                }
                if hit {
                    add(&p, name: m.name, start: i, end: i + pat.count - 1,
                        cls: m.cls, annotated: false)
                    i += pat.count
                } else {
                    i += 1
                }
            }
        }
    }

    /// One winner per base: annotations first, then the shorter span.
    private static func index(_ p: inout Plasmid) {
        p.at = [Int32](repeating: -1, count: p.seq.count)
        for (i, f) in p.features.enumerated() {
            for b in f.start...min(f.end, p.seq.count - 1) {
                let cur = p.at[b]
                if cur < 0 {
                    p.at[b] = Int32(i)
                    continue
                }
                let other = p.features[Int(cur)]
                if f.annotated != other.annotated {
                    if f.annotated { p.at[b] = Int32(i) }
                } else if (f.end - f.start) < (other.end - other.start) {
                    p.at[b] = Int32(i)
                }
            }
        }
    }
}
