#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Prepare a separate build-0 launcher for loopback tests. No live feed/key."""
from pathlib import Path
import argparse, base64, json, shutil, subprocess
p=argparse.ArgumentParser()
p.add_argument("stage",type=Path)
p.add_argument("--port",type=int,required=True)
p.add_argument("--windows",type=Path,required=True)
p.add_argument("--linux",type=Path,required=True)
p.add_argument("--armada",type=Path,required=True)
args=p.parse_args()
stage=args.stage.resolve()
stage.mkdir(exist_ok=False)
src=Path(__file__).resolve().parents[1]/'updates'
public=src/'testing.pub'
key=stage/'test.pem'
def run(*args):
    subprocess.run(args,check=True)
run('openssl','genpkey','-algorithm','Ed25519','-out',key)
run('openssl','pkey','-in',key,'-pubout','-out',stage/'testing.pub')
shutil.copy2(src/'sign.py',stage)
shutil.copy2(src/'news.py',stage)
shutil.copy2(src/'launch_text.h',stage)
version=str(int((src/'build.txt').read_text()))
(stage/'news').mkdir()
for suffix in ['jpg','json']:
    shutil.copy2(src/'news'/(version+'.'+suffix),stage/'news'/(version+'.'+suffix))
(stage/'build.txt').write_text(version)
url=f'http://127.0.0.1:{args.port}/'
code=(src/'launcher.cpp').read_text().replace('#include "channel.h"', (src/'channel.h').read_text().replace('#pragma once',''))
code=code.replace(public.read_text().splitlines()[1],(stage/'testing.pub').read_text().splitlines()[1])
code=code.replace('"https://raw.githubusercontent.com/"+repo+"/main/experiences/egregore-linux/updates/testing.json"',f'"{url}testing.json"')
code=code.replace('"https://github.com/"+repo+"/releases/download/egregore-test-"+QString::number(next)+"/"+asset',f'"{url}"+asset')
assert 'https://' not in code and code.count(url)==2
(stage/'test.cpp').write_text(code)
web=stage/'public'
web.mkdir()
(web/'news').mkdir()
shutil.copy2(stage/'news'/(version+'.jpg'),web/'news'/(version+'.jpg'))
for path in (args.windows,args.linux,args.armada):
    (web/path.name).symlink_to(path.resolve())
run('python3',stage/'sign.py','--key',key,'--out',web/'testing.json','--linux',args.linux,'--windows',args.windows,'--armada',args.armada)
manifest=json.loads((web/'testing.json').read_text())
manifest['payload']=base64.b64encode(base64.b64decode(manifest['payload'])+b' ').decode()
(stage/'invalid.json').write_text(json.dumps(manifest))
