#!/usr/bin/env python3
"""Export an independent Ship Home package for a verified OS download."""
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
parser.add_argument('--arch', choices=('arm64', 'x86_64'), default='arm64')
parser.add_argument('output', type=Path)
args = parser.parse_args()
engine = args.godot.resolve(strict=True)
version = subprocess.check_output([engine, '--version'], text=True).strip()
template_version = (args.templates/'version.txt').read_text().strip()
if not template_version.startswith('4.7.') or not version.startswith(template_version + '.'):
    parser.error('Use matching Godot 4.7 release templates and editor')
binary = args.templates/('linux_release.' + args.arch)
with binary.open('rb') as stream:
    header = stream.read(20)
if header[:6] != b'\x7fELF\x02\x01' or struct.unpack_from('<H', header, 18)[0] != {'arm64': 183, 'x86_64': 62}[args.arch]:
    parser.error('Expected a matching Linux release executable')

source = Path(__file__).resolve().parents[1]
out = args.output.resolve()
out.parent.mkdir(parents=True, exist_ok=True)
if out.exists():
    parser.error('Choose a new output directory')
with tempfile.TemporaryDirectory(dir=out.parent) as temporary:
    work = Path(temporary)
    game = work/'experiences/ship-home'
    sys.path.insert(0, str(source))
    from bundle_bazaar import stage_market
    game.mkdir(parents=True)
    for name in ('assets', 'scripts', 'shaders', 'data', 'licenses'):
        shutil.copytree(source/name, game/name, ignore=shutil.ignore_patterns('__pycache__', '*.pyc'))
    for name in ('project.godot', 'export_presets.cfg', 'main.tscn', 'exterior.tscn',
                 'default_bus_layout.tres', 'transit.tscn', 'sync_sdk.py'):
        shutil.copyfile(source/name, game/name)
    stage_market(game, standalone=True)
    if args.arch == 'x86_64':
        cfg = game/'export_presets.cfg'
        cfg.write_text(cfg.read_text().replace('Armada ARM64', 'Linux Desktop')
                       .replace('="arm64"', '="x86_64"').replace('s3tc_bptc=false', 's3tc_bptc=true')
                       .replace('etc2_astc=true', 'etc2_astc=false'))
    (work/'sdk').mkdir()
    (work/'sdk/godot').symlink_to(source.parents[1]/'sdk/godot', target_is_directory=True)
    subprocess.run([sys.executable, game/'sync_sdk.py'], check=True)
    (game/'sync_sdk.py').unlink()
    built = work/'package'
    built.mkdir()
    preset = 'Armada ARM64' if args.arch == 'arm64' else 'Linux Desktop'
    for options in (['--editor', '--import'], ['--export-pack', preset, str(built/'ship-home.pck')]):
        process = subprocess.run([engine, '--headless', '--path', game, *options], capture_output=True, text=True)
        if process.returncode or 'ERROR:' in process.stderr:
            sys.exit(process.stdout + process.stderr)
    shutil.copyfile(binary, built/'ship-home')
    (built/'ship-home').chmod(0o755)
    shutil.copytree(source/'licenses', built/'licenses')
    shutil.copyfile(source.parents[1]/'LICENSE', built/'licenses'/'Project-LICENSE.txt')
    built.rename(out)
