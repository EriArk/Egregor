#!/usr/bin/env python3
"""Build the Ship Home directory for share/traineros in an Armada Software payload."""
# SPDX-License-Identifier: GPL-3.0-or-later
import argparse
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--godot', type=Path, required=True)
parser.add_argument('--templates', type=Path, required=True)
parser.add_argument('output', type=Path)
args = parser.parse_args()
engine = args.godot.resolve(strict=True)
version = subprocess.check_output([engine, '--version'], text=True).strip()
template_version = (args.templates/'version.txt').read_text().strip()
if not template_version.startswith('4.7.') or not version.startswith(template_version + '.'):
    parser.error('Use matching Godot 4.7 release templates and editor')
binary = args.templates/'linux_release.arm64'
with binary.open('rb') as stream:
    header = stream.read(20)
if header[:6] != b'\x7fELF\x02\x01' or struct.unpack_from('<H', header, 18)[0] != 183:
    parser.error('Expected a Linux ARM64 executable')

source = Path(__file__).resolve().parents[1]
out = args.output.resolve()
out.parent.mkdir(parents=True, exist_ok=True)
if out.exists():
    parser.error('Choose a new output directory')
with tempfile.TemporaryDirectory(dir=out.parent) as temporary:
    work = Path(temporary)
    game = work/'experiences/ship-home'
    shutil.copytree(source, game, ignore=shutil.ignore_patterns('.godot', 'addons', 'tests', 'tools', '__pycache__'))
    (work/'sdk').mkdir()
    (work/'sdk/godot').symlink_to(source.parents[1]/'sdk/godot', target_is_directory=True)
    subprocess.run([sys.executable, game/'sync_sdk.py'], check=True)
    built = work/'package'
    built.mkdir()
    for options in (['--editor', '--import'], ['--export-pack', 'Armada ARM64', str(built/'ship-home.pck')]):
        process = subprocess.run([engine, '--headless', '--path', game, *options], capture_output=True, text=True)
        if process.returncode or 'ERROR:' in process.stderr:
            sys.exit(process.stdout + process.stderr)
    shutil.copyfile(binary, built/'ship-home')
    (built/'ship-home').chmod(0o755)
    shutil.copyfile(source/'launch.py', built/'launch.py')
    shutil.copytree(source/'licenses', built/'licenses')
    built.rename(out)
