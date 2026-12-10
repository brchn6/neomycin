// Part of neomycin (dnamatrix), a fork of cmatrix.
// Copyright (C) 2026 Michael Sedbon
// Licensed under the GNU General Public License v3 or later; see COPYING.
//
// RainEngine — the dnamatrix rain, motif injection and callout placement.
//
// A port of the C program's scrolling mode: every cell really shifts down one
// row per tick, so a sequence and its whiskers can be followed across the
// screen. Drawing lives in GridRenderer; this file only produces a buffer of
// characters with colours, which makes it testable without a window.

import Foundation

struct DisplayCell {
    /// Unicode scalar to draw; 0 means blank. A scalar rather than a String
    /// so composing a frame allocates nothing.
    var scalar: UInt32 = 0
    var color: (Double, Double, Double) = (0, 0, 0)
    var alpha: Double = 1
    var bold: Bool = false
}

struct EngineSettings {
    var theme: DNATheme = dnaThemes[0]
    var motifPercent: Int = 35   // chance a new strand carries a motif
    var motifMax: Int = 3        // most motifs on screen at once, 0 = no cap
    var labels: Bool = true
    var asynchronous: Bool = true
    /// A sequence to rain instead of the built-in parts. Its own features
    /// are what gets highlighted and named.
    var plasmid: Plasmid? = nil
}

final class RainEngine {
    // Tunables that are not worth exposing.
    private let strandBreakPercent = 8
    private let bases: [UInt32] = Array("ACGT".utf8).map(UInt32.init)

    private(set) var cols: Int
    private(set) var rows: Int
    var settings: EngineSettings

    // One entry per cell, row-major. motif < 0 means plain noise.
    private var ch: [UInt32]
    private var motif: [Int16]
    private var mpos: [Int16]

    // Per column state.
    private var spaces: [Int]
    private var updates: [Int]
    private var queuedMotif: [Int]
    private var queuedPos: [Int]
    private var symbolCol: [Bool]
    /// Where in the loaded sequence each strand is, in plasmid mode.
    private var colPos: [Int]

    private var tick = 0
    private var calloutsLastFrame = 0

    // Scratch, reused every frame.
    private var highlight: [Int]
    private var busy: [Bool]
    private(set) var display: [DisplayCell]

    struct Callout {
        var motif: Int
        var startRow: Int
        var endRow: Int
        var col: Int
        var clipTop: Bool
        var clipBottom: Bool
    }

    init(cols: Int, rows: Int, settings: EngineSettings = EngineSettings()) {
        let w = max(cols, 8), h = max(rows, 8)
        self.cols = w
        self.rows = h
        self.settings = settings
        let n = w * h
        ch = [UInt32](repeating: 0, count: n)
        motif = [Int16](repeating: -1, count: n)
        mpos = [Int16](repeating: 0, count: n)
        spaces = (0..<w).map { _ in Int.random(in: 1...h) }
        updates = (0..<w).map { _ in Int.random(in: 1...3) }
        queuedMotif = [Int](repeating: -1, count: w)
        queuedPos = [Int](repeating: 0, count: w)
        symbolCol = [Bool](repeating: false, count: w)
        colPos = [Int](repeating: 0, count: w)
        highlight = [Int](repeating: -1, count: h)
        busy = [Bool](repeating: false, count: n)
        display = [DisplayCell](repeating: DisplayCell(), count: n)

        // Start with rain already falling rather than an empty screen.
        let warm = settings
        self.settings.motifPercent = 0
        for _ in 0..<(h * 2) { step() }
        self.settings = warm
    }

    func resize(cols: Int, rows: Int) {
        guard cols != self.cols || rows != self.rows else { return }
        let s = settings
        let fresh = RainEngine(cols: cols, rows: rows, settings: s)
        self.cols = fresh.cols; self.rows = fresh.rows
        self.ch = fresh.ch; self.motif = fresh.motif; self.mpos = fresh.mpos
        self.spaces = fresh.spaces; self.updates = fresh.updates
        self.queuedMotif = fresh.queuedMotif; self.queuedPos = fresh.queuedPos
        self.symbolCol = fresh.symbolCol
        self.colPos = fresh.colPos
        self.highlight = fresh.highlight; self.busy = fresh.busy
        self.display = fresh.display
    }

    @inline(__always) private func idx(_ r: Int, _ c: Int) -> Int { r * cols + c }

    // MARK: - motif injection

    /// A strand that is starting may be assigned a motif. Emitted back to
    /// front, because the cell written first ends up deepest once everything
    /// has shifted down — that way it still reads 5' -> 3' downward.
    /// A theme with symbols can send down a whole strand of them where no
    /// sequence is falling. Never over a motif: the labelled stretch has to
    /// stay readable as the sequence it claims to be.
    private func maybeSymbolStrand(_ j: Int) {
        symbolCol[j] = false
        let th = settings.theme
        guard !th.symbols.isEmpty, th.symbolStrandRate > 0,
              queuedMotif[j] < 0 else { return }
        symbolCol[j] = Int.random(in: 0..<100) < th.symbolStrandRate
    }

    /// In plasmid mode a "motif" is a feature of the loaded sequence, so
    /// everything downstream asks through these three.
    private func mtLen(_ m: Int) -> Int {
        if let pl = settings.plasmid {
            let f = pl.features[m]
            return f.end - f.start + 1
        }
        return dnaMotifs[m].seq.count
    }
    private func mtCls(_ m: Int) -> Int {
        settings.plasmid.map { $0.features[m].cls } ?? dnaMotifs[m].cls
    }
    private func mtName(_ m: Int) -> String {
        settings.plasmid.map { $0.features[m].name } ?? dnaMotifs[m].name
    }

    /// Where a starting strand picks up the sequence. motifPercent of them
    /// start just past a feature, so the annotated parts come round more
    /// often than they would by chance; the rest land anywhere.
    private func seedColumn(_ j: Int) {
        guard let pl = settings.plasmid, !pl.isEmpty else { return }
        var p: Int
        if !pl.features.isEmpty, settings.motifPercent > 0,
           Int.random(in: 0..<100) < settings.motifPercent {
            let f = pl.features.randomElement()!
            p = f.end + Int.random(in: 2..<8)
        } else {
            p = Int.random(in: 0..<pl.seq.count)
        }
        while p < 0 { p += pl.seq.count }
        colPos[j] = p % pl.seq.count
    }

    private func maybeQueueMotif(_ j: Int) {
        queuedMotif[j] = -1
        if settings.plasmid != nil { seedColumn(j); return }
        guard settings.motifPercent > 0 else { return }

        if settings.motifMax > 0 {
            let inFlight = queuedMotif.reduce(0) { $0 + ($1 >= 0 ? 1 : 0) }
            if inFlight + calloutsLastFrame >= settings.motifMax { return }
        }
        if Int.random(in: 0..<100) >= settings.motifPercent { return }

        let maxLen = rows - 4
        guard maxLen >= 6 else { return }

        // Class first, then a motif inside it, so twenty restriction sites do
        // not drown out three RBSs.
        for _ in 0..<24 {
            let cls = Int.random(in: 0..<DNAClass.names.count)
            let fits = dnaMotifs.indices.filter {
                dnaMotifs[$0].cls == cls && dnaMotifs[$0].seq.count <= maxLen
            }
            if let m = fits.randomElement() {
                queuedMotif[j] = m
                queuedPos[j] = 0
                return
            }
        }
    }

    private func fill(_ r: Int, _ c: Int) {
        let i = idx(r, c)
        if let pl = settings.plasmid, !pl.isEmpty {
            var p = colPos[c] % pl.seq.count
            if p < 0 { p += pl.seq.count }
            ch[i] = UInt32(pl.seq[p])
            let f = Int(pl.at[p])
            motif[i] = Int16(f)
            mpos[i] = f >= 0 ? Int16(min(p - pl.features[f].start, 32000)) : 0
            // The cell written first ends up deepest once everything has
            // shifted down, so walk backwards: the sequence then still
            // reads 5' -> 3' down the screen.
            colPos[c] = (p - 1 + pl.seq.count) % pl.seq.count
            return
        }
        if queuedMotif[c] >= 0 {
            let m = queuedMotif[c]
            let seq = dnaMotifs[m].seq
            let p = seq.count - 1 - queuedPos[c]
            ch[i] = UInt32(seq[p])
            motif[i] = Int16(m)
            mpos[i] = Int16(p)
            queuedPos[c] += 1
            if queuedPos[c] >= seq.count { queuedMotif[c] = -1 }
            return
        }
        let th = settings.theme
        if !th.symbols.isEmpty, symbolCol[c] {
            ch[i] = th.symbols.randomElement()!
            motif[i] = -1
            mpos[i] = 0
            return
        }
        // A theme may sprinkle its own characters through the bases.
        if !th.symbols.isEmpty, th.symbolRate > 0,
           Int.random(in: 0..<1000) < th.symbolRate {
            ch[i] = th.symbols.randomElement()!
        } else {
            ch[i] = bases.randomElement()!
        }
        motif[i] = -1
        mpos[i] = 0
    }

    private func blank(_ r: Int, _ c: Int) {
        let i = idx(r, c)
        ch[i] = 0; motif[i] = -1; mpos[i] = 0
    }

    // MARK: - one tick

    func step() {
        tick += 1
        if tick > 4 { tick = 1 }

        for c in stride(from: 0, to: cols, by: 2) {
            if settings.asynchronous && tick <= updates[c] { continue }

            // everything shifts down one row
            var r = rows - 1
            while r >= 1 {
                let to = idx(r, c), from = idx(r - 1, c)
                ch[to] = ch[from]; motif[to] = motif[from]; mpos[to] = mpos[from]
                r -= 1
            }

            let below = ch[idx(1, c)]
            if below == 0 {
                if spaces[c] > 0 {
                    blank(0, c)
                    spaces[c] -= 1
                } else {
                    maybeQueueMotif(c)
                    maybeSymbolStrand(c)
                    fill(0, c)
                    spaces[c] = Int.random(in: 1...rows)
                }
            } else if queuedMotif[c] < 0
                        && Int.random(in: 0..<100) < strandBreakPercent {
                blank(0, c)      // end this strand, but never mid-motif
            } else {
                fill(0, c)
            }
        }

        compose()
    }

    // MARK: - compose a frame

    private func compose() {
        for i in display.indices {
            display[i] = DisplayCell()
            busy[i] = false
        }

        var callouts: [Callout] = []

        for c in stride(from: 0, to: cols, by: 2) {
            // Motif runs: a block of cells carrying the same motif with
            // consecutive positions in it. A run clipped by the top or the
            // bottom of the screen still counts, and says so in its label.
            for r in 0..<rows { highlight[r] = -1 }
            var r = 0
            while r < rows {
                let m = Int(motif[idx(r, c)])
                if m >= 0 {
                    let start = r
                    let first = Int(mpos[idx(r, c)])
                    while r + 1 < rows, Int(motif[idx(r + 1, c)]) == m,
                          mpos[idx(r + 1, c)] == mpos[idx(r, c)] + 1 { r += 1 }
                    let last = Int(mpos[idx(r, c)])
                    let len = mtLen(m)
                    let need = min(3, len)
                    if last - first + 1 >= need {
                        for k in start...r { highlight[k] = m }
                        callouts.append(Callout(motif: m, startRow: start, endRow: r,
                                                col: c, clipTop: first > 0,
                                                clipBottom: last < len - 1))
                    }
                }
                r += 1
            }

            // The leading character of each strand is the bright one.
            var head = [Bool](repeating: false, count: rows)
            for r in 0..<rows where ch[idx(r, c)] != 0 {
                if r == rows - 1 || ch[idx(r + 1, c)] == 0 { head[r] = true }
            }

            var depth = 0
            for r in 0..<rows {
                let i = idx(r, c)
                guard ch[i] != 0 else { depth = 0; continue }
                depth += 1
                var cell = DisplayCell()
                cell.scalar = ch[i]
                if highlight[r] >= 0 {
                    cell.color = accent(mtCls(highlight[r]))
                    cell.bold = true
                } else if head[r] {
                    cell.color = settings.theme.head
                    cell.bold = true
                } else {
                    // Themes with a second strand colour alternate it
                    // between neighbouring strands. Only every other
                    // column rains, so the parity to test is c / 2.
                    cell.color = ((c / 2) % 2 == 1 ? settings.theme.rainAlt : nil)
                        ?? settings.theme.rain
                    cell.alpha = max(0.45, 1.0 - Double(depth) * 0.045)
                }
                display[i] = cell
            }
        }

        calloutsLastFrame = callouts.count
        if settings.labels { place(callouts) }
    }

    // MARK: - callouts

    private func claimed(_ r1: Int, _ r2: Int, _ c1: Int, _ c2: Int) -> Bool {
        if r1 < 0 || c1 < 0 || r2 > rows - 1 || c2 > cols - 1 { return true }
        for r in r1...r2 {
            for c in c1...c2 where busy[idx(r, c)] { return true }
        }
        return false
    }

    private func claim(_ r1: Int, _ r2: Int, _ c1: Int, _ c2: Int) {
        for r in max(0, r1)...min(rows - 1, r2) {
            for c in max(0, c1)...min(cols - 1, c2) { busy[idx(r, c)] = true }
        }
    }

    private func put(_ r: Int, _ c: Int, _ s: String,
                     _ color: (Double, Double, Double)) {
        var col = c
        for u in s.unicodeScalars {
            guard col >= 0, col < cols, r >= 0, r < rows else { return }
            var cell = DisplayCell()
            cell.scalar = (u == " ") ? 0 : u.value
            cell.color = color
            cell.bold = true
            display[idx(r, col)] = cell
            busy[idx(r, col)] = true
            col += 1
        }
    }

    /// A motif class's colour under the current theme. Themes with fewer
    /// accents than classes reuse them in order.
    private func accent(_ cls: Int) -> (Double, Double, Double) {
        let a = settings.theme.accents
        guard !a.isEmpty else { return DNAClass.colors[cls] }
        return a[cls % a.count]
    }

    private func place(_ callouts: [Callout]) {
        for co in callouts {
            let color = accent(mtCls(co.motif))
            let text = (co.clipTop ? "\u{2026}" : "") + mtName(co.motif)
                     + (co.clipBottom ? "\u{2026}" : "")
            let width = text.unicodeScalars.count
            let mid = (co.startRow + co.endRow) / 2

            var right = true, bracket = 0, textCol = 0, placed = false
            for side in 0..<2 {
                right = (side == 0)
                if right {
                    bracket = co.col + 1
                    textCol = bracket + 3
                    if !claimed(co.startRow, co.endRow, bracket - 1, bracket + 1),
                       !claimed(mid, mid, bracket, textCol + width) {
                        placed = true; break
                    }
                } else {
                    bracket = co.col - 1
                    textCol = bracket - 2 - width
                    if !claimed(co.startRow, co.endRow, bracket - 1, bracket + 1),
                       !claimed(mid, mid, textCol - 1, bracket) {
                        placed = true; break
                    }
                }
            }
            guard placed else { continue }   // highlighted, just not labelled

            claim(co.startRow, co.endRow, bracket - 1, bracket + 1)
            if right {
                claim(mid, mid, bracket, textCol + width)
            } else {
                claim(mid, mid, textCol - 1, bracket)
            }

            if co.endRow > co.startRow {
                for r in co.startRow...co.endRow {
                    let glyph: String
                    if r == co.startRow {
                        glyph = co.clipTop ? "\u{2502}" : (right ? "\u{256e}" : "\u{256d}")
                    } else if r == co.endRow {
                        glyph = co.clipBottom ? "\u{2502}" : (right ? "\u{256f}" : "\u{2570}")
                    } else {
                        glyph = "\u{2502}"
                    }
                    put(r, bracket, glyph, color)
                }
            }
            if right {
                put(mid, bracket, "\u{251c}\u{2500} " + text + " ", color)
            } else {
                put(mid, textCol - 1, " " + text + " \u{2500}\u{2524}", color)
            }
        }
    }
}
