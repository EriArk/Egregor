#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Compare a Daily tarball to its complete staging tree before signing it."""
import hashlib
from pathlib import Path
import sys
import tarfile


def digest(stream):
    result = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b''):
        result.update(chunk)
    return result.digest()


def verify(stage: Path, archive: Path):
    expected = {path.relative_to(stage) for path in stage.rglob('*') if path.is_file()}
    count = len(expected)
    with tarfile.open(archive, 'r|gz') as tar:
        for entry in tar:
            key = Path(entry.name).relative_to('Egregore')
            if entry.isdir():
                continue
            if not entry.isfile() or key not in expected:
                raise ValueError(f'Unexpected archive entry {entry.name}')
            expected.remove(key)
            src = stage / key
            if entry.mode & 0o111 != src.stat().st_mode & 0o111:
                raise ValueError(f'Executable permissions changed for {key}')
            with src.open('rb') as original, tar.extractfile(entry) as packed:
                if digest(original) != digest(packed):
                    raise ValueError(f'Packaged content differs for {key}')
    if expected:
        raise ValueError(f'{archive.name} missing {len(expected)} files including {min(expected)}')
    print(f'{archive.name} verified {count} files')


if __name__ == '__main__':
    verify(Path(sys.argv[1]), Path(sys.argv[2]))
