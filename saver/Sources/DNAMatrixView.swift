// Part of neomycin (dnamatrix), a fork of cmatrix.
// Copyright (C) 2026 Michael Sedbon
// Licensed under the GNU General Public License v3 or later; see COPYING.
//
// DNAMatrixView — the macOS screen saver.
//
// The engine runs one tick per frame and the renderer paints the whole grid.
// macOS creates one instance of this view per connected display and handles
// idle start, the lock screen and quitting on input, so there is nothing to
// do here for "all screens".

import AppKit
import ScreenSaver

@objc(DNAMatrixView)
final class DNAMatrixView: ScreenSaverView {

    private var engine: RainEngine?
    private var renderer: GridRenderer?
    private var lastSize: CGSize = .zero
    private var rowsTarget: CGFloat = 60

    private static let defaultsDomain = "com.sedbon.dnamatrix.saver"

    /// macOS runs screen savers inside the sandboxed legacyScreenSaver
    /// process, where ~/Library/Preferences is not the file that gets read:
    /// the container has its own. ScreenSaverDefaults resolves to whichever
    /// one this process is actually allowed to see, so a value written from
    /// the configure sheet and a value written with `defaults write` both
    /// land somewhere this can find. UserDefaults(suiteName:) only ever saw
    /// the unsandboxed one, which is why nothing took effect.
    private static func defaults() -> UserDefaults? {
        if let d = ScreenSaverDefaults(forModuleWithName: defaultsDomain) {
            return d
        }
        return UserDefaults(suiteName: defaultsDomain)
    }

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        applyTiming()
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        applyTiming()
        wantsLayer = true
    }

    /// Speed and text size, read from the same defaults domain as the rest.
    private func applyTiming() {
        let d = DNAMatrixView.defaults()
        var fps = 14
        if let v = d?.object(forKey: "framesPerSecond") as? Int {
            fps = min(30, max(2, v))
        }
        animationTimeInterval = 1.0 / Double(fps)

        var rows = 60
        if let v = d?.object(forKey: "rows") as? Int {
            rows = min(140, max(16, v))
        }
        rowsTarget = CGFloat(rows)
    }

    /// Settings come from a defaults domain so they can be changed without a
    /// rebuild, e.g.
    ///   defaults write com.sedbon.dnamatrix.saver motifPercent -int 60
    private func loadSettings() -> EngineSettings {
        var s = EngineSettings()
        let d = DNAMatrixView.defaults()
        if let v = d?.object(forKey: "motifPercent") as? Int {
            s.motifPercent = min(100, max(0, v))
        }
        if let v = d?.object(forKey: "motifMax") as? Int {
            s.motifMax = max(0, v)
        }
        if let v = d?.object(forKey: "labels") as? Bool {
            s.labels = v
        }
        if let v = d?.object(forKey: "variableColumnSpeed") as? Bool {
            s.asynchronous = v
        }
        // theme: a name from dnaThemes, or "random" for one per start.
        if let name = d?.string(forKey: "theme"), let t = dnaTheme(named: name) {
            s.theme = t
        }
        return s
    }

    private func rebuildIfNeeded() {
        let size = bounds.size
        guard size.width > 0, size.height > 0 else { return }
        if engine != nil, renderer != nil, size == lastSize { return }
        lastSize = size

        // Aim for `rows` rows of text on a full screen, fewer in the little
        // System Settings preview.
        applyTiming()
        let target: CGFloat = isPreview ? min(26, rowsTarget) : rowsTarget
        let fontSize = max(8, min(30, (size.height / target).rounded()))

        let r = GridRenderer(size: size, fontSize: fontSize)
        renderer = r
        let settings = loadSettings()
        if let e = engine {
            e.settings = settings
            e.resize(cols: r.cols, rows: r.rows)
        } else {
            engine = RainEngine(cols: r.cols, rows: r.rows, settings: settings)
        }
    }

    override func startAnimation() {
        // System Settings does not tell a saver that its settings changed,
        // so pick them up every time animation (re)starts.
        applyTiming()
        rebuildIfNeeded()
        engine?.settings = loadSettings()
        super.startAnimation()
    }

    override func animateOneFrame() {
        super.animateOneFrame()
        rebuildIfNeeded()
        engine?.step()
        setNeedsDisplay(bounds)
    }

    override func draw(_ rect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        rebuildIfNeeded()
        guard let engine = engine, let renderer = renderer else {
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(bounds)
            return
        }
        renderer.draw(engine.display, in: ctx, size: bounds.size,
                      background: engine.settings.theme.background)
    }

    private var sheet: ConfigureSheetController?

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        // Rebuilt each time so the controls show what is currently set,
        // and kept alive by the property: the sheet is torn down with us.
        let c = ConfigureSheetController(domain: DNAMatrixView.defaultsDomain)
        sheet = c
        return c.window
    }

}
