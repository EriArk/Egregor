#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake Vulkan shaders for the loose Godot project using isolated, rendered boarding runs."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ENTRY = re.compile(r'[A-Za-z0-9_]+/[0-9a-f]{64}/[0-9a-f]{40}\.vulkan\.cache')
SCENES = {'forward_plus': 'SceneForwardClusteredShaderRD', 'mobile': 'SceneForwardMobileShaderRD'}
TEST = Path(__file__).resolve().parents[1] / 'tests/boarding_path.gd'


def shaders(folder):
    # Godot 4.7 GDSC v4 contains shader stages. Never package the user directory
    # or the GPU-specific pipelines.*.cache files next to shader_cache.
    entries = {}
    for file in folder.rglob('*'):
        key = file.relative_to(folder).as_posix()
        if file.is_symlink():
            raise ValueError(f'Unexpected symlink {key}')
        if file.is_dir():
            continue
        if not ENTRY.fullmatch(key):
            raise ValueError(f'Unexpected shader path {key}')
        data = file.read_bytes()
        if not data.startswith(b'GDSC\x04\x00\x00\x00') or len(data) <= 16:
            raise ValueError(f'Invalid Godot 4.7 shader {key}')
        entries[key] = hashlib.sha256(data).digest()
    return entries


def check(bundle):
    entries = shaders(bundle / 'game/.godot/shader_cache')
    families = {key.split('/')[0] for key in entries}
    if not set(SCENES.values()).issubset(families):
        raise ValueError(f'Missing Forward+ or Mobile shaders in {bundle}')
    return entries


def bake(bundle, avatar):
    game = bundle / 'game'
    dest = game / '.godot/shader_cache'
    if dest.exists():
        raise ValueError('Bake from a clean imported project')
    with tempfile.TemporaryDirectory(dir=game / '.godot') as scratch:
        staging = Path(scratch) / 'baked'
        for method, family in SCENES.items():
            with tempfile.TemporaryDirectory() as profile:
                env = {k: v for k, v in os.environ.items()
                       if not k.startswith(('EGREGORE_', 'OCTOFOX_', 'TRAINEROS_', 'SHIP_'))}
                env.update(XDG_DATA_HOME=profile, XDG_CONFIG_HOME=profile, XDG_CACHE_HOME=profile,
                           EGREGORE_TEST_DIR=profile, SHIP_TEST_DESCRIPTOR=str(avatar.resolve(strict=True)))
                result = subprocess.run([bundle / 'godot', '--path', game, '--windowed', '--resolution',
                                         '960x540', '--audio-driver', 'Dummy', '--rendering-method', method,
                                         '--rendering-driver', 'vulkan', '--script', TEST], env=env,
                                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=420)
                if result.returncode or 'WARM BOARDING: PASS' not in result.stdout or 'ERROR:' in result.stdout:
                    raise RuntimeError(f'{method} boarding failed\n{result.stdout[-2500:]}')
                folder = Path(profile) / 'egregore-game/shader_cache'
                entries = shaders(folder)
                if not any(key.startswith(family + '/') for key in entries):
                    raise ValueError(f'No {method} scene shaders')
                for key in entries:
                    target = staging / key
                    if not target.exists():
                        target.parent.mkdir(parents=True, exist_ok=True)
                        shutil.copyfile(folder / key, target)
                print(f'{method} boarding passed, {len(entries)} shader groups', flush=True)
        staging.rename(dest)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('bundle', type=Path)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--avatar', type=Path, help='Local synthetic pilot descriptor for the two rendered runs')
    mode.add_argument('--compare', type=Path, nargs='+', help='Verify staged trees against the Linux bundle')
    args = parser.parse_args()
    if args.avatar:
        bake(args.bundle.resolve(), args.avatar)
    files = check(args.bundle)
    for sibling in args.compare or []:
        if check(sibling) != files:
            raise ValueError(f'Different shader set in {sibling}')
    print(f'Verified {len(files)} Vulkan shader groups')
