# SPDX-License-Identifier: GPL-3.0-or-later
"""Bundle pinned, private Wormhole record helpers. No installs on a player's OS."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import tarfile
import tempfile
import urllib.request
import zipfile

HERE=Path(__file__).resolve().parent
CACHE=Path(os.environ.get('EGREGORE_TRANSPORT_CACHE', Path.home()/'.cache/egregore-transport'))


def fetch(entry):
    target=CACHE/entry['file']
    CACHE.mkdir(parents=True, exist_ok=True)
    def verified(path):
        with path.open('rb') as f:
            return hashlib.file_digest(f, 'sha256').hexdigest()==entry['sha256']
    if not target.exists() or not verified(target):
        url=entry['url']
        if target.suffix=='.whl':
            with urllib.request.urlopen(url, timeout=30) as response:
                url=next(a['url'] for a in json.load(response)['urls']
                         if a['filename']==entry['file'] and a['digests']['sha256']==entry['sha256'])
        with tempfile.TemporaryDirectory(dir=CACHE) as tmp:
            part=Path(tmp)/'asset'
            with urllib.request.urlopen(url, timeout=90) as response, part.open('wb') as f:
                shutil.copyfileobj(response,f)
            if not verified(part):
                raise ValueError('Unexpected transport dependency: '+entry['file'])
            part.replace(target)
    return target


def bundle(out, platform):
    manifest=HERE/'transport.lock.json'
    locks=json.loads(manifest.read_text())[platform]
    dest=out/'records'
    dest.mkdir()
    shutil.copy2(manifest,dest)
    shutil.copy2(HERE.parents[1]/'packaging/emulators/melonds/secure-channel.py', dest)
    base=fetch(locks['python'])
    win=platform=='windows'
    if win:
        with zipfile.ZipFile(base) as z:z.extractall(dest)
        packages=dest/'packages'
        (dest/'python313._pth').write_text('python313.zip\n.\npackages\npackages/win32\npackages/win32/lib\npackages/Pythonwin\n')
    else:
        with tempfile.TemporaryDirectory(dir=dest) as tmp:
            with tarfile.open(base) as t:t.extractall(tmp,filter='data')
            source=Path(tmp)/'python'
            shutil.copy2(source/'bin/python3.13',dest/'python3')
            shutil.copytree(source/'lib',dest/'lib',ignore=shutil.ignore_patterns(
                'site-packages','pkgconfig','__pycache__','libpython3.13.so'))
        packages=dest/'lib/python3.13/site-packages'
    # Use the existing private interpreter. Load the audio libraries only on a call.
    voice=HERE/'voice.lock.json'
    shutil.copy2(voice,dest)
    shutil.copy2(HERE/'field_voice.py',dest)
    for entry in locks['wheels'] + json.loads(voice.read_text())[platform]:
        with zipfile.ZipFile(fetch(entry)) as z:z.extractall(packages)
    # Keep Fluxer account and microphone attribution identical to Armada.
    for name in ('voice_presence.py', 'voice_audio.py'):
        shutil.copy2(HERE.parents[1]/'packaging/integrations'/name,packages)
    if win:
        for lib in (packages/'pywin32_system32').glob('*.dll'):shutil.copy2(lib,dest)
