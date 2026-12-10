#!/usr/bin/env python3
"""Smoke-test a built dnamatrix. Used by CI on Linux, macOS and Windows.

Two kinds of check:

  * The non-interactive ones (-i, -T list, -g file -i) run anywhere and are
    checked for content, not just for exit status -- a binary that prints
    nothing would otherwise pass.
  * The interactive ones need a pty, which Windows does not have, so there
    they are skipped and the script says so rather than pretending.

    python3 tools/smoke.py ./build/dnamatrix examples/pBR322.gb
"""

import os
import re
import subprocess
import sys

BIN = sys.argv[1] if len(sys.argv) > 1 else "./build/dnamatrix"
GB = sys.argv[2] if len(sys.argv) > 2 else "examples/pBR322.gb"

failures = []
checks = 0


def check(name, ok, detail=""):
    global checks
    checks += 1
    print(("  ok   " if ok else "  FAIL ") + name + (" -- " + detail if detail else ""))
    if not ok:
        failures.append(name)


def run(args, timeout=30):
    p = subprocess.run([BIN] + args, capture_output=True, text=True,
                       timeout=timeout)
    return p.returncode, p.stdout + p.stderr


def strip_ansi(s):
    return re.sub(r"\x1b\[[0-9;]*m", "", s)


print("non-interactive checks")

rc, out = run(["-V"])
check("-V prints a version", re.search(r"\d+\.\d+", out) is not None, out.strip()[:60])

rc, out = run(["-i"])
plain = strip_ansi(out)
names = [ln for ln in plain.split("\n") if ln.strip()]
check("-i lists the motif table", rc == 0 and len(names) > 50,
      "%d lines" % len(names))
check("-i shows real sequences",
      re.search(r"\b[ACGT]{6,}\b", plain) is not None)

rc, out = run(["-T", "list"])
plain = strip_ansi(out)
themes = re.findall(r"^   (\w+) {2,}\S", plain, re.M)
check("-T list describes every theme", rc == 0 and len(themes) == 11,
      "found %d" % len(themes))

if os.path.exists(GB):
    rc, out = run(["-g", GB, "-i"])
    plain = strip_ansi(out)
    m = re.search(r"(\d+) bp, (\d+) features", plain)
    check("-g parses a GenBank file", rc == 0 and m is not None,
          m.group(0) if m else plain.strip()[:80])
    if m:
        check("-g found the annotations", int(m.group(2)) > 20,
              "%s features" % m.group(2))
else:
    print("  skip  -g: %s is not here" % GB)

rc, out = run(["-g", "no-such-file.gb"])
check("a missing file is refused, not crashed",
      rc != 0 and "cannot read" in out, out.strip()[:60])

if os.name == "nt":
    print("\ninteractive checks: skipped, Windows has no pty")
else:
    import fcntl
    import pty
    import select
    import signal
    import struct
    import termios
    import time

    print("\ninteractive checks (in a pty, resized while running)")

    combos = [[], ["-T", "hanukkah"], ["-P"], ["-N"], ["-d", "100", "-D", "0"]]
    if os.path.exists(GB):
        combos.append(["-g", GB])

    def drain(fd, secs):
        end = time.time() + secs
        while time.time() < end:
            if select.select([fd], [], [], 0.05)[0]:
                try:
                    os.read(fd, 65536)
                except OSError:
                    return

    for args in combos:
        pid, fd = pty.fork()
        if pid == 0:
            os.environ["TERM"] = "xterm-256color"
            os.execv(BIN, [os.path.basename(BIN), "-u", "4"] + args)
        died = None
        for (r, c) in [(24, 80), (10, 12), (40, 160)]:
            fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", r, c, 0, 0))
            try:
                os.kill(pid, signal.SIGWINCH)
            except ProcessLookupError:
                died = "%dx%d" % (r, c)
                break
            drain(fd, 0.6)
            if os.waitpid(pid, os.WNOHANG)[0] != 0:
                died = "%dx%d" % (r, c)
                break
        label = "runs: " + (" ".join(args) if args else "(no flags)")
        if died:
            check(label, False, "died when resized to " + died)
        else:
            drain(fd, 0.2)
            os.write(fd, b"q")
            gone = False
            for _ in range(40):
                drain(fd, 0.1)
                if os.waitpid(pid, os.WNOHANG)[0] != 0:
                    gone = True
                    break
            check(label, gone, "" if gone else "would not quit on 'q'")
            if not gone:
                try:
                    os.kill(pid, signal.SIGKILL)
                    os.waitpid(pid, 0)
                except Exception:
                    pass
        os.close(fd)

print("\n%d checks, %d failed" % (checks, len(failures)))
if failures:
    print("failed: " + ", ".join(failures))
sys.exit(1 if failures else 0)
