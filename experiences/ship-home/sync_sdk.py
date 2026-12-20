#!/usr/bin/env python3
"""Versioned local SDK code only; avatar assets remain owned by the host."""
# SPDX-License-Identifier: GPL-3.0-or-later
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT.parents[1] / 'sdk' / 'godot'
FILES = (
    'world_session.gd',
    'world_records.gd',
    'avatar_client.gd',
    'avatar_presenter.gd',
    'avatar_locomotion.gd',
    'avatar_transition.gd',
    'limb_ik.gd',
    'avatar_footing.gd',
    'avatar_behavior.gd',
    'avatar_parkour.gd',
    'avatar_correctives.gd',
    'interaction_cue.gd',
    'panel_symbols.gd',
    'deck_ui.gd',
    'held_item.gd',
    'character_motor.gd',
    'air_seal.gd',
    'character_vitals.gd',
    'character_combat.gd',
    'character_equipment.gd',
)


def sync_sdk(dest: Path) -> None:
    dest.mkdir(parents=True, exist_ok=True)
    for folder in ('items', 'animations', 'fauna', 'comms', 'lumi', 'chubriki'):
        shutil.copytree(SOURCE / folder, dest / folder, dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns('*.import', '*.uid'))
    for name in FILES:
        shutil.copy2(SOURCE / name, dest / name)


if __name__ == '__main__':
    dest = ROOT / 'addons' / 'avatar'
    sync_sdk(dest)
    print(json.dumps({name: hashlib.sha256((dest / name).read_bytes()).hexdigest()
                      for name in FILES}, indent=2))
