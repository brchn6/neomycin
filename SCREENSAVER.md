# Running dnamatrix as a screensaver

Two different things, because the two platforms work differently:

| | macOS | Linux |
|---|---|---|
| What runs | `DNA Matrix.saver` — a native screensaver with its own renderer | the `dnamatrix` terminal program inside a terminal |
| All displays | yes, macOS creates one instance per screen | yes, xscreensaver does it |
| Starts on idle | yes, System Settings sets the delay | yes |
| Over the lock screen | yes | yes with xscreensaver |
| Quits on input | yes, any key or mouse movement | yes |

The sequences are the same on both: `saver/Sources/Motifs.swift` is **generated** from
`dna_motifs.h` by `saver/tools/gen_motifs.py`, which `build.sh` runs every time. Edit the
header, rebuild, and both the terminal program and the screensaver change together.

## macOS

```bash
cd applications/dnamatrix/saver
./build.sh install
```

Then open **System Settings → Screen Saver**, pick **DNA Matrix**, and set the idle
delay under **Lock Screen**. It appears on every connected display automatically.

The saver is ad-hoc signed by `build.sh`. If macOS refuses to load it, check
**System Settings → Privacy & Security** for a prompt to allow it, and make sure the
bundle is at `~/Library/Screen Savers/DNA Matrix.saver`.

Settings live in a defaults domain, so you can change them without rebuilding
(log out and back in, or reselect the saver, for them to take effect):

| Key | Default | What it does |
|---|---|---|
| `theme` | `matrix` | Colour theme, or `random`. Same names as the program's `-T` |
| `framesPerSecond` | 14 | Scroll speed. Lower is slower and easier to read (2–30) |
| `rows` | 60 | Rows of text to fit on screen — fewer rows means bigger characters (16–140) |
| `motifPercent` | 35 | Percent chance a strand carries a motif (0–100) |
| `motifMax` | 3 | Most motifs on screen at once; 0 removes the cap |
| `labels` | true | `false` highlights motifs but draws no callouts |
| `variableColumnSpeed` | true | `false` makes every column fall at the same rate |

```bash
defaults write com.sedbon.dnamatrix.saver theme -string cyberpunk   # colours
defaults write com.sedbon.dnamatrix.saver framesPerSecond -int 8    # slower
defaults write com.sedbon.dnamatrix.saver rows            -int 40   # bigger text
defaults write com.sedbon.dnamatrix.saver motifPercent    -int 60
defaults write com.sedbon.dnamatrix.saver motifMax        -int 5
defaults write com.sedbon.dnamatrix.saver labels          -bool NO
```

Read them back with `defaults read com.sedbon.dnamatrix.saver`, and undo one with
`defaults delete com.sedbon.dnamatrix.saver framesPerSecond`.

To see what it looks like without turning the screensaver on, render frames to PNG:

```bash
./build/render_frames /tmp/frames 20 1440 900 70 4    # dir frames width height percent max
open /tmp/frames
```

(The harness is also how the saver gets checked — it prints the callouts it drew on each
frame, so the labels can be verified as text.)

## Linux — X11 with xscreensaver

```bash
sudo cp linux/dnamatrix-xscreensaver /usr/local/bin/
sudo cp build/dnamatrix /usr/local/bin/
```

Add it to the `programs:` list in `~/.xscreensaver`:

```
	"DNA Matrix"  dnamatrix-xscreensaver			\n\
```

Then `xscreensaver-settings` → pick it from the list. xscreensaver draws it on every
screen, starts it on idle and kills it on input, so there is nothing else to configure.
It works by drawing a terminal into the window xscreensaver provides
(`$XSCREENSAVER_WINDOW`) and running dnamatrix inside it — the look is the terminal's, so
set your preferred font size with `DNAMATRIX_FONT_SIZE` and options with `DNAMATRIX_ARGS`.

## Linux — Wayland

Wayland has no screensaver protocol, so this is honestly just "fullscreen terminals on a
timer", with no lock-screen integration:

```bash
sudo cp linux/dnamatrix-wayland /usr/local/bin/
swayidle -w \
    timeout 300 'dnamatrix-wayland' \
    resume      'pkill -f dnamatrix-wayland-instance'
```

Pair it with `swaylock` or `hyprlock` if you want the screen actually locked.

A step-by-step version of all of this, with troubleshooting: [INSTALL.md](INSTALL.md).
