#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Assemble Windows binaries with the same imported project as Linux."""
import argparse
from pathlib import Path
import re
import shutil
import subprocess

p = argparse.ArgumentParser()
for name in ('prefix','linux','bin','engine','out'):
    p.add_argument('--'+name, type=Path, required=True)
p.add_argument('--objdump', default='x86_64-w64-mingw32-objdump')
args = p.parse_args()
out = args.out
out.mkdir(parents=True)
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from transport import bundle as bundle_transport
bundle_transport(out, 'windows')
for name in ('LICENSE','LICENSING.md','THIRD_PARTY_NOTICES.md','egregore.svg'):
    shutil.copy2(args.linux/name,out)
for name in ('avatar','game'):
    shutil.copytree(args.linux/name,out/name)
shutil.copy2(args.engine,out/'godot.exe')
(out/'qt.conf').write_text('[Paths]\nPlugins=.\n')
for name in ['egregore.exe','egregore-launcher.exe']:
    shutil.copy2(args.bin/name,out)
for plugin in ('platforms/qwindows.dll','tls/qschannelbackend.dll','tls/qopensslbackend.dll','imageformats/qjpeg.dll'):
    (out/plugin).parent.mkdir(exist_ok=True)
    shutil.copy2(args.prefix/'share/qt6/plugins'/plugin,out/plugin)
shutil.copytree(args.prefix/'share/licenses',out/'runtime-licenses')
for license in (args.prefix/'share/icu').glob('*/LICENSE'):
    shutil.copy2(license,out/'runtime-licenses/icu.txt')
available = {f.name.lower():f for f in (args.prefix/'bin').glob('*.dll')}
for name in ('libssl','libcrypto'):
    dll, = [f for n,f in available.items() if n.startswith(name+'-')]
    shutil.copy2(dll,out)
queue = list(out.rglob('*.dll'))+list(out.glob('*.exe'))
external = set()
while queue:
    exe = queue.pop()
    info = subprocess.check_output([args.objdump,'-p',exe],text=True,errors='replace')
    for name in re.findall(r'DLL Name:\s*(\S+)',info):
        # Python and Qt have separate executable directories and OpenSSL ABIs.
        if exe.parent == out/'records' and (exe.parent/name).is_file():
            continue
        file = available.get(name.lower())
        if file and not (out/file.name).exists():
            shutil.copy2(file,out)
            queue.append(out/file.name)
        elif not file and not name.lower().startswith(('api-ms-','ext-ms-')):
            external.add(name.lower())
problems = [n for n in external if n.startswith(('lib','qt6'))]
if problems:
    raise RuntimeError('Incomplete UCRT64 SDK: '+', '.join(sorted(problems)))
print('Check system imports:',*sorted(external))
