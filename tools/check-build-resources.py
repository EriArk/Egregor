#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""One Linux build check. Only --probe writes, in private disposable folders."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


def check_replace(directory):
    # df can still show free data blocks when a metadata update fails.
    with tempfile.TemporaryDirectory(prefix=".build-probe-", dir=directory) as tmp:
        saved = Path(tmp) / "save"
        pending = saved.with_suffix(".tmp")
        saved.write_bytes(b"previous")
        data = b"x" * 16384
        with pending.open("xb") as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(pending, saved)
        if saved.read_bytes() != data:
            raise OSError("Replacement did not persist the expected content")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="*", type=Path, help="Existing build directories")
    parser.add_argument("--probe", action="store_true", help="Test replacement in the explicit directories")
    args = parser.parse_args()
    if args.probe and not args.paths:
        parser.error("--probe needs a build directory")
    paths = list(dict.fromkeys([Path.cwd(), Path("/tmp"), Path("/dev/shm"), *args.paths]))
    for path in paths:
        if not path.is_dir():
            parser.error(f"Missing directory: {path}")
    subprocess.run(["free", "-h"], check=True)
    if shutil.which("swapon"):
        subprocess.run(["swapon", "--show"], check=False)
    devices = {}
    for path in paths:
        devices.setdefault(path.stat().st_dev, path)
    subprocess.run(["df", "-hT", "--", *devices.values()], check=True)
    if shutil.which("btrfs"):
        for path in devices.values():
            if subprocess.check_output(["stat", "-f", "-c", "%T", "--", path], text=True).strip() == "btrfs":
                print(f"Btrfs {path}", flush=True)
                subprocess.run(["btrfs", "filesystem", "df", path.resolve()], check=True)
    if args.probe:
        for path in dict.fromkeys(args.paths):
            try:
                check_replace(path)
            except OSError as exc:
                raise SystemExit(f"Write check failed in {path}: {exc}") from exc
            print(f"Write and replace OK in {path}")


if __name__ == "__main__":
    main()
