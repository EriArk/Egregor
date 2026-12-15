#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sign a whole release index offline, after verifying each local artifact."""
import argparse, base64, hashlib, json, subprocess, tempfile
from pathlib import Path
from news import read_news

root = Path(__file__).resolve().parent
p = argparse.ArgumentParser()
p.add_argument('--key',type=Path,default=Path.home()/'.config/egregore-updates/testing.pem')
p.add_argument('--out',type=Path,default=root/'testing.json')
p.add_argument('--windows',type=Path)
p.add_argument('--linux',type=Path)
p.add_argument('--armada',type=Path,required=True)
args = p.parse_args()
public=subprocess.check_output(['openssl','pkey','-in',args.key,'-pubout'])
if public.strip()!=(root/'testing.pub').read_bytes().strip():
    p.error('Wrong update key')
version=int((root/'build.txt').read_text())
manifest={'channel':'testing','build':version, 'news':read_news(root,version)[0]}
for platform,path,name in [('armada',args.armada,'Egregore-Armada-aarch64.tar.gz'),('windows',args.windows,'Egregore-Setup-x64.exe'),('linux',args.linux,'Egregore-Linux-x86_64.tar.gz')]:
    if not path:
        if version!=1:p.error('Provide both release artifacts')
        continue
    if path.name!=name:p.error('Unexpected filename, expected '+name)
    with path.open('rb') as stream:
        manifest[platform]={'size':path.stat().st_size,'sha256':hashlib.file_digest(stream,'sha256').hexdigest()}
with tempfile.TemporaryDirectory() as temp:
    raw=json.dumps(manifest,sort_keys=True,separators=(',',':')).encode()
    source=Path(temp)/'manifest'
    source.write_bytes(raw)
    signature=subprocess.check_output(['openssl','pkeyutl','-sign','-inkey',args.key,'-rawin','-in',source])
body={'payload':base64.b64encode(raw).decode(),'signature':base64.b64encode(signature).decode()}
args.out.write_text(json.dumps(body,indent=2)+'\n')
