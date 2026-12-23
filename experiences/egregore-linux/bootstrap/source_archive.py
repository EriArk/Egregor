#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Export corresponding client and launcher source from a named commit."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parents[3]
PATHS = (
    'LICENSE', 'LICENSING.md', 'THIRD_PARTY_NOTICES.md', 'src',
    'tools/AvatarPack.cpp', 'assets/avatar/README.md',
    'assets/avatar/packs/trainer-avatar-1', 'sdk/qt', 'sdk/godot',
    'experiences/egregore-linux', 'experiences/ship-home',
    'vendor/README.md', 'vendor/market', 'vendor/market.sha256',
    'packaging/emulators/melonds/secure-channel.py',
    'packaging/integrations/voice_audio.py',
    'packaging/integrations/voice_presence.py',
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("revision")
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    git = ['git', '-C', ROOT]
    sha = subprocess.check_output([*git, 'rev-parse', '--verify', '--end-of-options',
                                   args.revision+'^{commit}'], text=True).strip()
    version = int(subprocess.check_output([*git, 'show', sha+':experiences/egregore-linux/updates/build.txt']))
    prefix = f'egregore-client-{version}'
    target = args.directory / (prefix+'.tar.gz')
    with target.open('xb') as destination:
        subprocess.run([*git, 'archive', '--format=tar.gz', '--prefix='+prefix+'/', sha, '--', *PATHS],
                       stdout=destination, check=True)
    with tarfile.open(target) as archive:
        for item in archive:
            if not (item.isfile() or item.isdir()) or not item.name.startswith(prefix) or '..' in Path(item.name).parts:
                raise ValueError('Unexpected entry in client source')
            if Path(item.name).suffix in {'.key', '.pem', '.pfx', '.p12', '.pyc'}:
                raise ValueError('Unexpected private or compiled file')
    with target.open('rb') as file:
        print(sha, target.name, hashlib.file_digest(file, 'sha256').hexdigest())


if __name__ == '__main__':
    main()
