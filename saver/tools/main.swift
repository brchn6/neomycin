// Part of neomycin (dnamatrix), a fork of cmatrix.
// Copyright (C) 2026 Michael Sedbon
// Licensed under the GNU General Public License v3 or later; see COPYING.
//
// Offscreen harness: drives the engine and writes PNG frames, so the saver's
// rendering can be checked without taking over the screen.
//
//   render_frames <out-dir> <frames> [width] [height] [percent] [max]
//                 [theme] [sequence-file]

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
let outDir = args.count > 1 ? args[1] : "/tmp/dnamatrix-frames"
let frames = args.count > 2 ? Int(args[2]) ?? 12 : 12
let width = args.count > 3 ? Int(args[3]) ?? 1440 : 1440
let height = args.count > 4 ? Int(args[4]) ?? 900 : 900
var settings = EngineSettings()
if args.count > 5, let p = Int(args[5]) { settings.motifPercent = p }
if args.count > 6, let m = Int(args[6]) { settings.motifMax = m }
if args.count > 7, let t = dnaTheme(named: args[7]) { settings.theme = t }
if args.count > 8 {
    settings.plasmid = try PlasmidReader.load(args[8])
    let pl = settings.plasmid!
    FileHandle.standardError.write(
        "sequence \(pl.name): \(pl.seq.count) bp, \(pl.features.count) features\n"
            .data(using: .utf8)!)
}

/// What a label is allowed to say, and the bases it must be sitting on.
let labelTable: [(name: String, seq: [UInt8])] = {
    if let pl = settings.plasmid {
        return pl.features.map {
            ($0.name, Array(pl.seq[$0.start...$0.end]))
        }
    }
    return dnaMotifs.map { ($0.name, $0.seq) }
}()

try? FileManager.default.createDirectory(atPath: outDir,
                                         withIntermediateDirectories: true)

let size = CGSize(width: width, height: height)
let renderer = GridRenderer(size: size, fontSize: max(8, (size.height / 60).rounded()))
let engine = RainEngine(cols: renderer.cols, rows: renderer.rows, settings: settings)
FileHandle.standardError.write(
    "grid \(renderer.cols)x\(renderer.rows), cell \(renderer.cellWidth)x\(renderer.cellHeight)\n"
        .data(using: .utf8)!)

var exact = 0, partial = 0, wrong = 0, obscured = 0
let cs = CGColorSpaceCreateDeviceRGB()
for f in 0..<frames {
    engine.step()
    guard let ctx = CGContext(data: nil, width: width, height: height,
                              bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { fatalError("no context") }
    renderer.draw(engine.display, in: ctx, size: size,
                  background: engine.settings.theme.background)

    // Report what is on screen, so correctness can be checked as text too.
    var labels: [String] = []
    for r in 0..<renderer.rows {
        var line = ""
        for c in 0..<renderer.cols {
            let s = engine.display[r * renderer.cols + c].scalar
            line.append(s == 0 ? " " : String(Character(Unicode.Scalar(s)!)))
        }
        if let m = line.range(of: "[├┤]─ ?[^│]+", options: .regularExpression) {
            labels.append("row \(r): \(line[m])")
        }
    }
    print("frame \(f): " + (labels.isEmpty ? "(no callouts)" : labels.joined(separator: " | ")))

    // Check that every label tells the truth about its column: read the
    // bases next to each callout and compare with the motif table.
    var grid: [[Character]] = []
    for r in 0..<renderer.rows {
        var line: [Character] = []
        for c in 0..<renderer.cols {
            let s = engine.display[r * renderer.cols + c].scalar
            line.append(s == 0 ? " " : Character(Unicode.Scalar(s)!))
        }
        grid.append(line)
    }
    for r in 0..<renderer.rows {
        for c in 0..<renderer.cols where grid[r][c] == "\u{251c}" || grid[r][c] == "\u{2524}" {
            let right = grid[r][c] == "\u{251c}"
            var text = ""
            var k = c + 2
            if right {
                while k < renderer.cols, grid[r][k] != "\u{2502}", k - c < 40 {
                    text.append(grid[r][k]); k += 1
                }
            } else {
                var j = c - 3
                while j >= 0, grid[r][j] != "\u{2502}", c - j < 40 {
                    text = String(grid[r][j]) + text; j -= 1
                }
            }
            // The rain continues right after the label, so match the longest
            // motif name that sits at the start (or end) of what was read.
            let clipped = text.contains("\u{2026}")
            let stripped = text.trimmingCharacters(in: CharacterSet(charactersIn: " \u{2026}\u{2500}"))
            let candidates = labelTable.filter {
                right ? stripped.hasPrefix($0.name) : stripped.hasSuffix($0.name)
            }
            guard let motif = candidates.max(by: { $0.name.count < $1.name.count }) else {
                print("  !! label did not match anything: \(stripped.debugDescription)")
                wrong += 1
                continue
            }
            let name = motif.name
            let col = right ? c - 1 : c + 1
            var top = r, bot = r
            let bars: Set<Character> = ["\u{2502}", "\u{256e}", "\u{256f}", "\u{256d}", "\u{2570}",
                                        "\u{251c}", "\u{2524}"]
            while top > 0, bars.contains(grid[top - 1][c]) { top -= 1 }
            while bot < renderer.rows - 1, bars.contains(grid[bot + 1][c]) { bot += 1 }
            let seen = String(grid[top...bot].map { $0[col] })
            if let pl = settings.plasmid {
                // Bracket runs of neighbouring features can touch, and a
                // file may name several spans the same thing, so check the
                // property that actually matters: the bases on screen occur
                // in the file, and a feature of that name covers them.
                // Another label's line can cross this column; those cells
                // are not bases and cannot be checked either way.
                guard seen.allSatisfy({ "ACGTN".contains($0) }) else {
                    obscured += 1
                    continue
                }
                let seenBytes = Array(seen.utf8)
                let hay = pl.seq + pl.seq            // the rain wraps round
                var found = false
                var from = 0
                while !found, from + seenBytes.count <= hay.count {
                    guard let at = (from...(hay.count - seenBytes.count)).first(where: { i in
                        Array(hay[i..<(i + seenBytes.count)]) == seenBytes
                    }) else { break }
                    let lo = at % pl.seq.count
                    let hi = lo + seenBytes.count - 1
                    found = pl.features.contains {
                        $0.name == name && $0.start <= hi && $0.end >= lo
                    }
                    from = at + 1
                }
                if found {
                    if clipped { partial += 1 } else { exact += 1 }
                } else {
                    wrong += 1
                    print("  !! \(name) labelled bases it does not cover: \(seen)")
                }
                continue
            }
            let want = String(decoding: motif.seq, as: UTF8.self)
            if clipped {
                if want.contains(seen) { partial += 1 }
                else { wrong += 1; print("  !! BAD PARTIAL \(name): \(seen) not in \(want)") }
            } else {
                if seen == want { exact += 1 }
                else { wrong += 1; print("  !! BAD FULL \(name): \(seen) != \(want)") }
            }
        }
    }

    if let img = ctx.makeImage() {
        let url = URL(fileURLWithPath: outDir)
            .appendingPathComponent(String(format: "frame%03d.png", f))
        if let dst = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dst, img, nil)
            CGImageDestinationFinalize(dst)
        }
    }
}

print("labels checked -> complete exact: \(exact), clipped substrings: \(partial), "
      + "wrong: \(wrong), crossed by another label so unverifiable: \(obscured)")
