#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stage a local AArch64 host and the architecture-independent Daily data."""
import argparse
import json
from pathlib import Path
import shutil

HERE = Path(__file__).resolve().parent


def check_host(host):
    # Linux ELF64, little endian, EM_AARCH64. Never deploy the desktop host.
    with host.open('rb') as stream:
        header = stream.read(20)
    if not header.startswith(b'\x7fELF\x02\x01') or header[18:20] != b'\xb7\0':
        raise ValueError('Expected an AArch64 Linux egregore executable')


def stage(daily, host, dest):
    launcher = host.with_name('egregore-launcher')
    check_host(host)
    check_host(launcher)
    build = int((HERE.parent / 'updates/build.txt').read_text())
    news = json.loads((daily / 'game/title/news.json').read_text())
    if int((daily / '.egregore-bundle').read_text()) != build or news['build'] != build:
        raise ValueError('Build and release card must match the checkout')
    config = (daily / 'game/project.godot').read_text()
    renderer = 'renderer/rendering_method="forward_plus"'
    if config.count(renderer) != 1 or 'config/custom_user_dir_name="egregore-game"' not in config:
        raise ValueError('Expected the standalone desktop project')
    dest.mkdir(parents=True, exist_ok=False)
    # Use the existing ARM interpreter and RTC runtime with matching game helpers.
    (dest/'voice').mkdir()
    for script in ('fluxer-voice.py', 'voice_presence.py', 'voice_audio.py', 'fluxer_streams.py'):
        shutil.copy2(HERE.parents[2]/'packaging/integrations'/script, dest/'voice')
    for folder in ('game', 'avatar'):
        shutil.copytree(daily / folder, dest / folder)
    for name in ('LICENSE', 'LICENSING.md', 'THIRD_PARTY_NOTICES.md', 'egregore.svg', '.egregore-bundle'):
        shutil.copy2(daily / name, dest / name)
    (dest / 'game/project.godot').write_text(config.replace(renderer, 'renderer/rendering_method="mobile"'))
    shutil.copy2(host, dest / 'egregore')
    shutil.copy2(launcher, dest / 'egregore-launcher')
    shutil.copy2(HERE / 'launch', dest / 'launch')
    for name in ('egregore', 'egregore-launcher', 'launch'):
        (dest / name).chmod(0o755)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('daily', type=Path, help='Clean unpacked Linux staging directory')
    parser.add_argument('host', type=Path, help='Arm64 egregore from the same revision')
    parser.add_argument('dest', type=Path, help='New directory, separate from live installs')
    stage(**vars(parser.parse_args()))
