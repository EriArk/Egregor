#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stage the Windows host and worker runtime with Linux's matching PC game data."""
import argparse
from pathlib import Path
import shutil
import struct
import subprocess
import sys

from qt_runtime import DEFAULT_OBJDUMP, stage_runtime

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
from transport import bundle as bundle_transport


def verify_pc_inputs(engine, pack):
    """Require matching official export layouts before writing a payload."""
    if engine.name != 'windows_release_x86_64.exe':
        raise ValueError('Expected the Windows x86-64 release export template')
    with engine.open('rb') as stream:
        header = stream.read(64)
        if len(header) != 64 or header[:2] != b'MZ':
            raise ValueError('Expected a Windows executable')
        stream.seek(struct.unpack_from('<I', header, 60)[0])
        if stream.read(6) != b'PE\0\0\x64\x86':
            raise ValueError('Expected a Windows x86-64 executable')
    with pack.open('rb') as stream:
        header = stream.read(20)
    if len(header) != 20 or header[:4] != b'GDPC':
        raise ValueError('Expected a compiled PC game pack')
    version = '.'.join(map(str, struct.unpack_from('<III', header, 8)))
    if (engine.parent/'version.txt').read_text().strip() != version + '.stable':
        raise ValueError('Godot pack and Windows release template versions differ')


def compile_workers(out):
    """Use the shipping interpreter's bytecode, never the build machine's Python."""
    helper = subprocess.check_output(
        ['winepath', '-w', HERE/'tools/compile_workers.py'], text=True).strip()
    subprocess.run(['wine', out/'records/python.exe', '-I', '-B', helper], check=True)
    packages = out/'records/packages'
    # Omit IDE tooling, sample code and build inputs bundled in Windows wheels.
    # Keep all notices even in directories not used at runtime.
    unused = ('pythonwin/', 'isapi/', 'adodbapi/', 'win32com/html/', 'win32/scripts/',
              'win32com/libs/', 'win32/libs/', 'win32com/makegw/', 'autobahn/_flatc/',
              'autobahn/nvx/release/')
    for file in packages.rglob('*'):
        if not file.is_file() or file.name.lower().startswith(('licen', 'copying', 'notice', 'copyright')):
            continue
        path = file.relative_to(packages)
        if (path.as_posix().lower().startswith(unused) or 'demos' in path.as_posix().lower().split('/')
                or (path.parts[0].startswith('pywin32-') and path.parts[0].endswith('.data'))
                or file.suffix.lower() in ('.lib', '.exp', '.obj', '.bash', '.zsh', '.fish')
                or file.name in ('PyWin32.chm', 'pythonservice.exe')):
            file.unlink()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('prefix', 'linux', 'bin', 'engine', 'out'):
        parser.add_argument('--'+name, type=Path, required=True)
    parser.add_argument('--objdump', default=DEFAULT_OBJDUMP)
    parser.add_argument('--pc', action='store_true', help='compiled game for the standalone installer')
    args = parser.parse_args()
    if args.pc:
        try:
            verify_pc_inputs(args.engine, args.linux/'godot.pck')
        except (OSError, ValueError) as error:
            parser.error(str(error))
    out = args.out
    out.mkdir(parents=True)
    bundle_transport(out, 'windows')
    for name in ('LICENSE', 'LICENSING.md', 'THIRD_PARTY_NOTICES.md', 'egregore.svg'):
        shutil.copy2(args.linux/name, out)
    shutil.copytree(args.linux/'avatar', out/'avatar')
    shutil.copy2(args.engine, out/'godot.exe')
    shutil.copy2(args.bin/'egregore.exe', out)
    if args.pc:
        shutil.copy2(args.linux/'godot.pck', out)
        # Use the notice supplied by the matching UCRT64 QtKeychain package.
        shutil.copytree(args.linux/'licenses', out/'licenses', ignore=shutil.ignore_patterns('QtKeychain.txt'))
        compile_workers(out)
    else:
        shutil.copytree(args.linux/'game', out/'game')
        shutil.copy2(args.bin/'egregore-launcher.exe', out)
    stage_runtime(out, args.prefix, args.objdump)


if __name__ == '__main__':
    main()
