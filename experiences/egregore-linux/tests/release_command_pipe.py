#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Run the real release player on an isolated graphical display.

Pass the directory containing godot and godot.pck. A normal display or Xvfb
with OpenGL is required. The editor and headless renderer miss this regression.
"""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time


def check_player(folder, timeout):
    player = folder / "godot"
    if not player.is_file() or not (folder / "godot.pck").is_file():
        raise ValueError("Expected a compiled release with its matching PCK")
    with tempfile.TemporaryDirectory(prefix="egregore-pipe-") as scratch:
        home = Path(scratch)
        title = home / "title.json"
        title.write_text('{"state":"signed_out"}', encoding="utf-8")
        env = {name: os.environ[name] for name in (
            "PATH", "DISPLAY", "XAUTHORITY", "LANG", "LC_ALL", "LIBGL_ALWAYS_SOFTWARE",
            "GALLIUM_DRIVER", "LP_NUM_THREADS") if name in os.environ}
        env.update(HOME=scratch, XDG_DATA_HOME=scratch, XDG_CONFIG_HOME=scratch,
                   XDG_CACHE_HOME=scratch, XDG_RUNTIME_DIR=scratch, TMPDIR=scratch,
                   DBUS_SESSION_BUS_ADDRESS="unix:path=" + str(home / "no-bus"),
                   EGREGORE_TITLE=str(title), EGREGORE_MANAGED_LAUNCH="1")
        first_frame = None
        errors = []
        # The first-frame marker and Board ship use the same print() pipe.
        # Buffering until exit must fail even if the marker eventually arrives.
        args = [player, "--windowed", "--resolution", "800x450", "--audio-driver", "Dummy",
                "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3",
                "--max-fps", "20", "--quit-after", "100"]
        with subprocess.Popen(args, cwd=folder, env=env, stdin=subprocess.DEVNULL,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as child:
            def consume():
                nonlocal first_frame
                for line in child.stdout:
                    if first_frame is None and line.strip() == b"egregore/first-frame":
                        first_frame = time.monotonic()
                    if b"SCRIPT ERROR:" in line or b"ERROR:" in line:
                        errors.append(line.decode("utf-8", "replace").strip())

            reader = threading.Thread(target=consume)
            reader.start()
            try:
                status = child.wait(timeout=timeout)
                exited = time.monotonic()
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
                raise
            finally:
                reader.join()
        if status or errors:
            raise RuntimeError(f"Release player exited with {status}, first errors {errors[:3]}")
        if first_frame is None:
            raise RuntimeError("The managed title never reported its first frame")
        if exited - first_frame < 1.0:
            raise RuntimeError("Title output was buffered until shutdown")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("--timeout", type=float, default=180)
    options = parser.parse_args()
    check_player(options.app.resolve(), options.timeout)
    print("PASS release player delivered a live title command")
