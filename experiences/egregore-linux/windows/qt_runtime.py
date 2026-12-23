#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Add the native Qt runtime to a fresh Windows launcher or game directory."""
import argparse
from pathlib import Path
import re
import shutil
import subprocess

DEFAULT_OBJDUMP = 'x86_64-w64-mingw32-objdump'
PLUGINS = ('platforms/qwindows.dll', 'tls/qschannelbackend.dll',
           'tls/qopensslbackend.dll', 'imageformats/qjpeg.dll')


def stage_runtime(out, prefix, objdump=DEFAULT_OBJDUMP):
    if not any(out.glob('*.exe')):
        raise ValueError('Stage the Windows program before its runtime')
    (out/'qt.conf').write_text('[Paths]\nPlugins=.\n')
    for plugin in PLUGINS:
        (out/plugin).parent.mkdir(exist_ok=True)
        shutil.copy2(prefix/'share/qt6/plugins'/plugin, out/plugin)
    shutil.copytree(prefix/'share/licenses', out/'runtime-licenses')
    for notice in (prefix/'share/icu').glob('*/LICENSE'):
        shutil.copy2(notice, out/'runtime-licenses/icu.txt')

    available = {f.name.lower(): f for f in (prefix/'bin').glob('*.dll')}
    for name in ('libssl', 'libcrypto'):
        dll, = [f for n, f in available.items() if n.startswith(name+'-')]
        shutil.copy2(dll, out)
    queue = list(out.rglob('*.dll')) + list(out.glob('*.exe'))
    external = set()
    while queue:
        exe = queue.pop()
        info = subprocess.check_output([objdump, '-p', exe], text=True, errors='replace')
        for name in re.findall(r'DLL Name:\s*(\S+)', info):
            # Python and Qt have separate executable directories and OpenSSL ABIs.
            if exe.parent == out/'records' and (exe.parent/name).is_file():
                continue
            dll = available.get(name.lower())
            if dll and not (out/dll.name).exists():
                shutil.copy2(dll, out)
                queue.append(out/dll.name)
            elif not dll and not name.lower().startswith(('api-ms-', 'ext-ms-')):
                external.add(name.lower())
    problems = [n for n in external if n.startswith(('lib', 'qt6'))]
    if problems:
        raise RuntimeError('Incomplete UCRT64 SDK: '+', '.join(sorted(problems)))
    print('Check system imports:', *sorted(external))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prefix', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--objdump', default=DEFAULT_OBJDUMP)
    args = parser.parse_args()
    stage_runtime(args.out, args.prefix, args.objdump)
