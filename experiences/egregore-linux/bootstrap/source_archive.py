#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Export corresponding client and launcher source from a named commit."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parents[3]
ARMADA_LAUNCHER = (
    'LICENSE', 'LICENSING.md', 'THIRD_PARTY_NOTICES.md',
    'experiences/egregore-linux/bootstrap',
    'experiences/egregore-linux/updates/build.txt',
    'experiences/egregore-linux/armada/README.md',
    'experiences/egregore-linux/armada/ARMADA_RU.md',
    'experiences/egregore-linux/armada/DELIVERY.txt',
)
LAUNCHERS = ARMADA_LAUNCHER + (
    'experiences/egregore-linux/DESKTOP_BUILD.md',
    'experiences/egregore-linux/tools/bundle_linux.py',
    'experiences/egregore-linux/windows/README.md',
    'experiences/egregore-linux/windows/egregore.ico',
    'experiences/egregore-linux/windows/icon.rc',
    'experiences/egregore-linux/windows/qt_runtime.py',
)
PATHS = (
    'LICENSE', 'LICENSING.md', 'THIRD_PARTY_NOTICES.md', 'src',
    'tools/AvatarPack.cpp', 'assets/avatar/README.md',
    'assets/avatar/packs/trainer-avatar-1', 'sdk/qt', 'sdk/godot',
    'experiences/egregore-linux', 'experiences/ship-home',
    'vendor/README.md', 'vendor/market', 'vendor/market.sha256',
    'packaging/emulators/melonds/secure-channel.py',
    'packaging/integrations/voice_audio.py',
    'packaging/integrations/voice_presence.py',
    # The interactive rehearsals are development fixtures. They are neither
    # exported into the PCK nor needed to rebuild the standalone game.
    ':(exclude)experiences/ship-home/tests/**',
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("revision")
    parser.add_argument("directory", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--armada-launcher', action='store_true',
                      help='Only the Armada network launcher, notices, artwork and build instructions')
    mode.add_argument('--launchers', action='store_true',
                      help='Network launcher sources for Windows, Linux and Armada')
    args = parser.parse_args()
    git = ['git', '-C', ROOT]
    sha = subprocess.check_output([*git, 'rev-parse', '--verify', '--end-of-options',
                                   args.revision+'^{commit}'], text=True).strip()
    version = int(subprocess.check_output([*git, 'show', sha+':experiences/egregore-linux/updates/build.txt']))
    component, paths = ('armada-launcher', ARMADA_LAUNCHER) if args.armada_launcher else ('client', PATHS)
    if args.launchers:
        notice = subprocess.check_output([*git, 'show', sha+':experiences/egregore-linux/bootstrap/DELIVERY.txt'],
                                         text=True).splitlines()
        version = notice[1].removeprefix('Desktop launcher ')
        if len(version.split('.')) != 2 or not all(v.isascii() and v.isdigit() for v in version.split('.')):
            raise ValueError('Expected a major.minor launcher version')
        component, paths = 'launcher', LAUNCHERS
    prefix = f'egregore-{component}-{version}'
    target = args.directory / (prefix+'.tar.gz')
    with target.open('xb') as destination:
        subprocess.run([*git, 'archive', '--format=tar.gz', '--prefix='+prefix+'/', sha, '--', *paths],
                       stdout=destination, check=True)
    with tarfile.open(target) as archive:
        for item in archive:
            if not (item.isfile() or item.isdir()) or not item.name.startswith(prefix) or '..' in Path(item.name).parts:
                raise ValueError('Unexpected entry in client source')
            if Path(item.name).suffix in {'.key', '.pem', '.pfx', '.p12', '.pyc'}:
                raise ValueError('Unexpected private or compiled file')
            if item.name.startswith(prefix+'/experiences/ship-home/tests/'):
                raise ValueError('Unexpected private game rehearsal')
    with target.open('rb') as file:
        print(sha, target.name, hashlib.file_digest(file, 'sha256').hexdigest())


if __name__ == '__main__':
    main()
