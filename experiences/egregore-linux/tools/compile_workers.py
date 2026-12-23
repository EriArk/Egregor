#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Compile the four project-owned workers with the staged interpreter.

Run <bundle>/records/python3 -I -B tools/compile_workers.py or the
equivalent records/python.exe on Windows. Never run against a system
installation. Third-party interpreter packages retain their licenses.
"""
from pathlib import Path
import py_compile
import sys


def main():
    root = Path(sys.executable).resolve().parent
    if (root.name != 'records' or not (root/'transport.lock.json').is_file()
            or not (root/'voice.lock.json').is_file() or sys.version_info[:2] != (3, 13)):
        raise SystemExit('Use the bundled CPython 3.13 from the release staging directory')
    packages = root/('packages' if sys.platform == 'win32' else 'lib/python3.13/site-packages')
    sources = [root/'secure-channel.py', root/'field_voice.py',
               packages/'voice_audio.py', packages/'voice_presence.py']
    for path in sources:
        if not path.is_file() or not path.resolve().is_relative_to(root) or path.is_symlink():
            raise SystemExit(f'Missing regular worker module: {path.name}')
    for path in sources:
        py_compile.compile(str(path), cfile=str(path.with_suffix('.pyc')), dfile=path.name,
                           doraise=True, invalidation_mode=py_compile.PycInvalidationMode.UNCHECKED_HASH)
    for path in sources:
        path.unlink()
    # Keep package __init__.py (including empty files), native libraries and
    # notices. Skip development-only sources and test suites supplied in wheels.
    excluded = {'test', 'tests', '__pycache__', 'examples', 'docs', 'newsfragments'}
    for file in root.rglob('*'):
        if not file.is_file():
            continue
        if file.is_symlink() or not file.resolve().is_relative_to(root):
            raise SystemExit('Unexpected symlink in records runtime')
        # Autobahn reads two validator resources when importing the transport.
        if file.parent == packages/'autobahn/nvx' and file.name in ('_utf8validator.c', '_xormasker.c'):
            continue
        if file.name.lower().startswith(('licen', 'copying', 'notice', 'copyright')):
            continue
        if (file.name in ('.empty', 'py.typed', '.gitignore')
                or file.suffix in ('.pyi', '.whl', '.h', '.hpp', '.pxd', '.pyx', '.c', '.sh', '.ps1', '.bat')
                or excluded.intersection(file.relative_to(root).parts[:-1])):
            file.unlink()
    # The locks are developer inputs, not player-facing dependency lists.
    for lock in ('transport.lock.json', 'voice.lock.json'):
        (root/lock).unlink()
    print('Compiled four Egregore workers for', sys.platform)


if __name__ == '__main__':
    main()
