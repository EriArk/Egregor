#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build the native Linux x86-64 desktop host in a new scratch directory."""
import argparse
from pathlib import Path
import shutil
import subprocess

HERE = Path(__file__).resolve().parents[1]
ROOT = HERE.parents[1]


def prepare(destination):
    # Keep the SDK and the owner checkout immutable. CMake resolves these
    # relative paths from its source tree, including the avatar pack utility.
    for name in ('src', 'sdk/qt', 'experiences/egregore-linux'):
        shutil.copytree(ROOT/name, destination/name,
                        ignore=shutil.ignore_patterns('build', 'bootstrap', 'windows', '__pycache__', '*.pyc'))
    (destination/'tools').mkdir()
    shutil.copyfile(ROOT/'tools/AvatarPack.cpp', destination/'tools/AvatarPack.cpp')
    qt = subprocess.check_output(['pkg-config', '--modversion', 'Qt6Core'], text=True).strip()
    print('Qt', qt, flush=True)
    version = tuple(map(int, qt.split('.')[:2]))
    if version == (6, 4):
        # Qt 6.4 requires a QByteArray for the exact same bytes that newer
        # Qt versions accept as QByteArrayView. Never change the frame range.
        path = destination/'sdk/qt/AvatarResource.h'
        before = 'QMessageAuthenticationCode::hash(frame.first(frame.size()-32),key("authentication"),QCryptographicHash::Sha256)'
        after = before.replace('),key(', ').toByteArray(),key(')
        source = path.read_bytes()
        if source.count(before.encode()) != 1:
            raise ValueError('Unexpected AvatarResource.h. Review Qt 6.4 compatibility.')
        path.write_bytes(source.replace(before.encode(), after.encode()))
    elif version < (6, 5):
        raise ValueError('Qt 6.4 or later required')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build', type=Path, required=True)
    parser.add_argument('--jobs', type=int, default=2)
    args = parser.parse_args()
    build = args.build.resolve()
    if build.is_relative_to(ROOT) or build.exists() or args.jobs < 1:
        parser.error('Use a new build directory outside the source tree and at least one job')
    build.mkdir(parents=True)
    src = build/'source'
    prepare(src)
    subprocess.run(['cmake', '-S', src/'experiences/egregore-linux', '-B', build, '-G', 'Ninja',
                    '-DCMAKE_BUILD_TYPE=Release', '-DBUILD_TESTING=ON'], check=True)
    subprocess.run(['cmake', '--build', build, '--parallel', str(args.jobs), '--target',
                    'egregore', 'egregore_avatar_pack', 'egregore_offline_test'], check=True)
    subprocess.run(['ctest', '--test-dir', build, '--output-on-failure'], check=True)


if __name__ == '__main__':
    main()
