#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Prepare a local download set for the OS launcher. There is no upload command."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import tempfile

CHUNK = 4 * 1024 * 1024
LIMIT = 4 * 1024 ** 3
APP = 'art.abysstail.octofox.ship-home'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def collect(folder, objects):
    files = []
    size = 0
    seen = set()
    for path in sorted(folder.rglob('*')):
        name = path.relative_to(folder).as_posix()
        require(not path.is_symlink(), 'No links in the package')
        if path.is_dir() and name == 'licenses':
            continue
        require(name in ('ship-home', 'ship-home.pck') or
                re.fullmatch(r'licenses/[A-Za-z0-9][A-Za-z0-9._ -]{0,123}\.(txt|md)', name),
                'Unexpected file in game export')
        require(path.is_file() and name.casefold() not in seen, 'Duplicate or invalid file')
        seen.add(name.casefold())
        size += path.stat().st_size
        require(path.stat().st_size > 0 and size <= LIMIT and len(seen) <= 256, 'Package size out of bounds')
        full = hashlib.sha256()
        chunks = []
        with path.open('rb') as stream:
            for data in iter(lambda: stream.read(CHUNK), b''):
                full.update(data)
                key = hashlib.sha256(data).hexdigest()
                chunks.append(key)
                obj = objects/key
                if not obj.exists():
                    obj.write_bytes(data)
        files.append(dict(name=name, bytes=path.stat().st_size, sha256=full.hexdigest(), chunks=chunks))
    require({'ship-home', 'ship-home.pck', 'licenses/project-license.txt',
             'licenses/godot-license.txt', 'licenses/pioneer-gpl-3.txt'} <= seen,
            'Incomplete game export or missing license')
    return files


def build(source, output, version, key):
    require(source.is_dir() and not source.is_symlink(), 'Expected an exported client directory')
    require(key.is_file() and not key.is_relative_to(source.resolve()), 'Use a separate signing key')
    require(not output.exists() and not output.is_symlink(), 'Use a new directory')
    require(not output.resolve().is_relative_to(source.resolve()), 'Keep staging separate from the export')
    require(0 < version < 2**63, 'Expected a positive build')
    with (source/'ship-home').open('rb') as exe:
        head = exe.read(20)
        require(head[:6] == b'\x7fELF\x02\x01' and len(head) == 20, 'Expected a Linux ELF64 client')
        arch = {62: 'x86_64', 183: 'aarch64'}.get(struct.unpack_from('<H', head, 18)[0])
        require(arch, 'Unsupported architecture')
    with (source/'ship-home.pck').open('rb') as pack:
        require(pack.read(4) == b'GDPC', 'Expected a Godot pack')
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        stage = Path(tmp)/'stage'
        objects = stage/'objects'
        objects.mkdir(parents=True)
        doc = dict(format='octofox-binary-v1', app=APP, target='linux-'+arch, build=version,
                   files=collect(source, objects))
        payload = Path(tmp)/'payload'
        raw = json.dumps(doc, sort_keys=True, separators=(',', ':')).encode('ascii')
        payload.write_bytes(raw)
        sign = subprocess.check_output(['openssl', 'pkeyutl', '-sign', '-inkey', key, '-rawin', '-in', payload])
        require(len(sign) == 64, 'Use an Ed25519 signing key')
        envelope = json.dumps(dict(payload=base64.b64encode(raw).decode('ascii'),
                                   signature=base64.b64encode(sign).decode('ascii'))).encode('ascii') + b'\n'
        require(len(envelope) <= 1024 * 1024, 'Index too large')
        (stage/'index.json').write_bytes(envelope)
        stage.rename(output)
    print(doc['target'], 'build', version, len(doc['files']), 'files', len(list((output/'objects').iterdir())), 'objects')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--build', type=int, required=True)
    parser.add_argument('--signing-key', type=Path, required=True,
                        help='Use an isolated test key for local checks. Keep keys out of both repositories.')
    args = parser.parse_args()
    os.umask(0o077)
    build(args.source, args.output, args.build, args.signing_key.resolve())
