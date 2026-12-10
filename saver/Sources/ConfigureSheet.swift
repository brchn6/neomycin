// Part of neomycin (dnamatrix), a fork of cmatrix.
// Copyright (C) 2026 Michael Sedbon
// Licensed under the GNU General Public License v3 or later; see COPYING.
//
// ConfigureSheet — the Options… sheet in System Settings.
//
// Built in code rather than a nib, because the saver is compiled by a shell
// script and a nib would be a second thing to keep in step.
//
// It writes through ScreenSaverDefaults from inside the saver's own process,
// which is the only way to be sure the values land where the sandboxed
// legacyScreenSaver will read them again.

import AppKit
import Foundation
import ScreenSaver
import UniformTypeIdentifiers

final class ConfigureSheetController: NSObject {
    let window: NSWindow

    private let domain: String
    private let themePopUp = NSPopUpButton()
    private let speed = NSSlider()
    private let size = NSSlider()
    private let percent = NSSlider()
    private let cap = NSSlider()
    private let labels = NSButton(checkboxWithTitle: "Name the sequences it finds",
                                  target: nil, action: nil)
    private let sequenceLabel = NSTextField(labelWithString: "")
    private let async = NSButton(checkboxWithTitle: "Strands fall at different speeds",
                                 target: nil, action: nil)
    private let speedValue = NSTextField(labelWithString: "")
    private let sizeValue = NSTextField(labelWithString: "")
    private let percentValue = NSTextField(labelWithString: "")
    private let capValue = NSTextField(labelWithString: "")

    private var cursor: CGFloat = 0
    private let width: CGFloat = 460
    private let height: CGFloat = 500

    init(domain: String) {
        self.domain = domain
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                          styleMask: [.titled],
                          backing: .buffered,
                          defer: true)
        super.init()
        window.title = "DNA Matrix"
        build()
        load()
    }

    /// The defaults the saver itself reads. Inside the screen saver sandbox
    /// this is the container's store, not ~/Library/Preferences.
    private func defaults() -> UserDefaults? {
        ScreenSaverDefaults(forModuleWithName: domain) ?? UserDefaults(suiteName: domain)
    }

    // MARK: - layout

    private func place(_ view: NSView, height h: CGFloat, indent: CGFloat = 20,
                       width w: CGFloat? = nil) {
        cursor -= h
        view.frame = NSRect(x: indent, y: cursor,
                            width: w ?? (width - indent - 20), height: h)
        window.contentView?.addSubview(view)
    }

    private func gap(_ h: CGFloat) { cursor -= h }

    private func caption(_ text: String) {
        let l = NSTextField(labelWithString: text)
        l.font = .systemFont(ofSize: 12)
        place(l, height: 17)
    }

    private func slider(_ s: NSSlider, _ value: NSTextField,
                        min lo: Double, max hi: Double, action: Selector) {
        s.minValue = lo
        s.maxValue = hi
        s.allowsTickMarkValuesOnly = true
        s.numberOfTickMarks = Int(hi - lo) + 1
        s.target = self
        s.action = action
        s.isContinuous = true
        value.alignment = .right
        value.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        value.textColor = .secondaryLabelColor

        cursor -= 22
        s.frame = NSRect(x: 20, y: cursor, width: width - 150, height: 22)
        value.frame = NSRect(x: width - 125, y: cursor + 2, width: 105, height: 17)
        window.contentView?.addSubview(s)
        window.contentView?.addSubview(value)
    }

    private func build() {
        cursor = height - 18

        let title = NSTextField(labelWithString: "DNA Matrix")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        place(title, height: 20)
        let sub = NSTextField(labelWithString:
            "Rain of A, C, G and T. Known parts light up and get named.")
        sub.font = .systemFont(ofSize: 11)
        sub.textColor = .secondaryLabelColor
        place(sub, height: 16)
        gap(14)

        caption("Theme")
        for t in dnaThemes {
            themePopUp.addItem(withTitle: "\(t.name) — \(t.blurb)")
            themePopUp.lastItem?.representedObject = t.name
        }
        themePopUp.addItem(withTitle: "random — a different one each time")
        themePopUp.lastItem?.representedObject = "random"
        place(themePopUp, height: 25)
        gap(14)

        caption("Speed")
        slider(speed, speedValue, min: 2, max: 30, action: #selector(speedChanged))
        gap(12)

        caption("Text size")
        slider(size, sizeValue, min: 16, max: 140, action: #selector(sizeChanged))
        gap(12)

        caption("How often a strand carries a known sequence")
        slider(percent, percentValue, min: 0, max: 100, action: #selector(percentChanged))
        gap(12)

        caption("Sequences on screen at once")
        slider(cap, capValue, min: 0, max: 10, action: #selector(capChanged))
        gap(14)

        place(labels, height: 20)
        place(async, height: 20)
        gap(14)

        caption("Rain a sequence of your own")
        sequenceLabel.font = .systemFont(ofSize: 11)
        sequenceLabel.textColor = .secondaryLabelColor
        place(sequenceLabel, height: 16)

        cursor -= 26
        let pick = NSButton(title: "Choose a FASTA or GenBank file...",
                            target: self, action: #selector(chooseSequence))
        pick.bezelStyle = .rounded
        pick.frame = NSRect(x: 20, y: cursor, width: 260, height: 26)
        window.contentView?.addSubview(pick)

        let clear = NSButton(title: "Use built-in parts",
                             target: self, action: #selector(clearSequence))
        clear.bezelStyle = .rounded
        clear.frame = NSRect(x: 288, y: cursor, width: 160, height: 26)
        window.contentView?.addSubview(clear)

        let ok = NSButton(title: "Done", target: self, action: #selector(done))
        ok.bezelStyle = .rounded
        ok.keyEquivalent = "\r"
        ok.frame = NSRect(x: width - 110, y: 16, width: 90, height: 30)
        window.contentView?.addSubview(ok)

        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel))
        cancel.bezelStyle = .rounded
        cancel.keyEquivalent = "\u{1b}"
        cancel.frame = NSRect(x: width - 205, y: 16, width: 90, height: 30)
        window.contentView?.addSubview(cancel)
    }

    // MARK: - values

    private func load() {
        // Read the way the saver reads, or the sheet would show a theme the
        // command-line helper has already overridden.
        func current(_ key: String) -> Any? { DNAMatrixView.setting(key) }

        let themeName = current("theme") as? String ?? "matrix"
        let idx = themePopUp.itemArray.firstIndex {
            ($0.representedObject as? String)?.caseInsensitiveCompare(themeName)
                == .orderedSame
        }
        themePopUp.selectItem(at: idx ?? 0)

        speed.integerValue = clamp(current("framesPerSecond") as? Int ?? 14, 2, 30)
        size.integerValue = clamp(current("rows") as? Int ?? 60, 16, 140)
        percent.integerValue = clamp(current("motifPercent") as? Int ?? 35, 0, 100)
        cap.integerValue = clamp(current("motifMax") as? Int ?? 3, 0, 10)
        labels.state = (current("labels") as? Bool ?? true) ? .on : .off
        refreshSequenceLabel()
        async.state = (current("variableColumnSpeed") as? Bool ?? true) ? .on : .off
        refresh()
    }

    private func clamp(_ v: Int, _ lo: Int, _ hi: Int) -> Int { Swift.min(hi, Swift.max(lo, v)) }

    private func refresh() {
        speedValue.stringValue = "\(speed.integerValue) fps"
        // More rows of text means each row is smaller, so say it that way.
        sizeValue.stringValue = "\(size.integerValue) rows"
        percentValue.stringValue = percent.integerValue == 0
            ? "never" : "\(percent.integerValue)%"
        capValue.stringValue = cap.integerValue == 0
            ? "no limit" : "\(cap.integerValue)"
    }

    @objc private func speedChanged() { refresh() }
    @objc private func sizeChanged() { refresh() }
    @objc private func percentChanged() { refresh() }
    @objc private func capChanged() { refresh() }

    /// Write every control's value. Exposed for the headless test.
    /// The saver is sandboxed and cannot read a file from Documents, so the
    /// chosen file is copied into its container rather than stored as a path.
    private var sequenceDestination: URL {
        FileManager.default.temporaryDirectory
            .deletingLastPathComponent()
            .appendingPathComponent("dnamatrix-sequence")
    }

    private func refreshSequenceLabel() {
        let dst = sequenceDestination
        guard FileManager.default.fileExists(atPath: dst.path),
              let plasmid = try? PlasmidReader.load(dst.path) else {
            sequenceLabel.stringValue = "Currently raining the built-in parts."
            return
        }
        sequenceLabel.stringValue = "\(plasmid.name): \(plasmid.seq.count) bp, "
            + "\(plasmid.features.count) features"
    }

    @objc private func chooseSequence() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["gb", "gbk", "genbank", "fa", "fasta",
                                     "fna", "seq", "txt"]
            .compactMap { UTType(filenameExtension: $0) }
        panel.allowsOtherFileTypes = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Pick a FASTA or GenBank file to rain."
        guard panel.runModal() == .OK, let src = panel.url else { return }

        // Read it here, where the file is readable, and fail loudly rather
        // than copying in something the saver will choke on later.
        guard let plasmid = try? PlasmidReader.load(src.path), !plasmid.isEmpty else {
            sequenceLabel.stringValue = "No sequence found in \(src.lastPathComponent)."
            return
        }
        let dst = sequenceDestination
        try? FileManager.default.removeItem(at: dst)
        do {
            try FileManager.default.copyItem(at: src, to: dst)
        } catch {
            sequenceLabel.stringValue = "Could not copy it in: \(error.localizedDescription)"
            return
        }
        _ = plasmid
        refreshSequenceLabel()
    }

    @objc private func clearSequence() {
        try? FileManager.default.removeItem(at: sequenceDestination)
        refreshSequenceLabel()
    }

    func apply() {
        guard let d = defaults() else { return }
        if let name = themePopUp.selectedItem?.representedObject as? String {
            d.set(name, forKey: "theme")
        }
        d.set(speed.integerValue, forKey: "framesPerSecond")
        d.set(size.integerValue, forKey: "rows")
        d.set(percent.integerValue, forKey: "motifPercent")
        d.set(cap.integerValue, forKey: "motifMax")
        d.set(labels.state == .on, forKey: "labels")
        d.set(async.state == .on, forKey: "variableColumnSpeed")
        d.synchronize()

        // Whichever of the sheet and the command-line helper you used last
        // is the one that counts, so applying here drops the helper's file.
        let override = FileManager.default.temporaryDirectory
            .deletingLastPathComponent()
            .appendingPathComponent("dnamatrix-settings.plist")
        try? FileManager.default.removeItem(at: override)
    }

    private func close() {
        if let parent = window.sheetParent {
            parent.endSheet(window)
        } else {
            window.orderOut(nil)
        }
    }

    @objc private func done() {
        apply()
        close()
    }

    @objc private func cancel() {
        close()
    }
}
