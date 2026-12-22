#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Publish complete, locally tested Egregore pairs. Never read arbitrary Downloads."""
import argparse
import base64
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import urllib.request

from news import read_news

HERE = Path(__file__).resolve().parent
REPO = 'EriArk/OctoFox-OS'
PATH = 'experiences/egregore-linux/updates'
# The wire identifiers are part of every launcher since the first build.
FEED = f'{PATH}/testing.json'
FILES = {'windows': 'Egregore-Setup-x64.exe', 'linux': 'Egregore-Linux-x86_64.tar.gz', 'armada': 'Egregore-Armada-aarch64.tar.gz'}
QUEUE = Path.home()/'.local/state/egregore-daily'


def check(value, reason):
    if not value:
        raise ValueError(reason)


def call(*args, data=None):
    return subprocess.check_output(args, input=data)


def api(endpoint, body=None):
    args = ['gh', 'api', f'repos/{REPO}/{endpoint}']
    if body is None:
        return json.loads(call(*args))
    return json.loads(call(*args, '--method', 'PUT', '--input', '-', data=json.dumps(body).encode()))


def verify(envelope):
    packet = json.loads(envelope)
    raw = base64.b64decode(packet['payload'], validate=True)
    with tempfile.TemporaryDirectory() as tmp:
        payload, sig = Path(tmp)/'data', Path(tmp)/'signature'
        payload.write_bytes(raw)
        sig.write_bytes(base64.b64decode(packet['signature'], validate=True))
        call('openssl', 'pkeyutl', '-verify', '-pubin', '-inkey', HERE/'testing.pub',
             '-rawin', '-in', payload, '-sigfile', sig)
    record = json.loads(raw)
    check(record.get('channel') == 'testing' and type(record.get('build')) is int
          and record['build'] > 0, 'Invalid Egregore channel or version')
    return record


def digest(file):
    with file.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def check_files(folder, record):
    for platform, name in FILES.items():
        item = record[platform]
        path = folder/name
        check(path.is_file() and not path.is_symlink() and
              0 < path.stat().st_size == item['size'] <= 2**31 and
              digest(path) == item['sha256'], f'Wrong package: {name}')


def enqueue(folder):
    # Only the builder calls this after its acceptance tests, before sharing
    # either output. Copy first so subsequent builds cannot modify the queue.
    version = int((HERE/'build.txt').read_text())
    source = call('git', '-C', HERE, 'rev-parse', 'HEAD').decode().strip()
    clean = call('git', '-C', HERE, 'status', '--porcelain', '--untracked-files=normal')
    check(not clean, 'Commit the tested source before handing it to Daily')
    expected, _ = read_news(HERE, version)
    with tempfile.TemporaryDirectory(dir=QUEUE) as temp:
        staging = Path(temp)
        for name in FILES.values():
            check(not (folder/name).is_symlink(), 'No package symlinks')
            shutil.copyfile(folder/name, staging/name)
        win, linux, armada = [staging/n for n in FILES.values()]
        for get in [lambda f: call('tar','-xOzf',armada,f'Egregore/game/title/{f}'),
                    lambda f: call('7z','e','-so',win,f'app-test-{version}/game/title/{f}'),
                    lambda f: call('tar','-xOzf',linux,f'Egregore/game/title/{f}')]:
            check(json.loads(get('news.json')) == expected and
                  hashlib.sha256(get('news.jpg')).hexdigest() == expected['sha256'],
                  'Packages and release card must match the committed build')
        call(sys.executable, HERE/'sign.py', '--linux',linux,'--windows',win,'--armada',armada,
             '--out',staging/'testing.json')
        record = verify((staging/'testing.json').read_bytes())
        check_files(staging, record)
        (staging/'source').write_text(source)
        target = QUEUE/str(version)
        if target.exists():
            check(record == verify((target/'testing.json').read_bytes()) and
                  source == (target/'source').read_text(), 'Build number already queued')
        else:
            staging.rename(target)
    (QUEUE/"wake").touch()
    print('Ready:', version, source)


def notes(build, news):
    return (f'![{news["title"]}](https://raw.githubusercontent.com/{REPO}/egregore-test-{build}/{PATH}/news/{build}.jpg)\n\n'
            + '\n'.join('- '+line for line in news['lines']) +
            '\n\n**Windows x64** — Run `Egregore-Setup-x64.exe` and open Egregore from Start. This preview has no publisher certificate.\n\n'
            '**Linux x86-64** — Extract `Egregore-Linux-x86_64.tar.gz` into a writable folder, open the Egregore directory and run `./Egregore`. '
            f'[Linux requirements and first sign-in](https://github.com/{REPO}/blob/egregore-test-{build}/experiences/egregore-linux/README.md).\n\n'
            '**Armada AArch64** — Update for managed standalone handheld installs. Launch Egregore from Apps. This archive requires the local Godot and network runtimes.\n\n'
            'Already playing? Use the regular Egregore shortcut to check for updates. The standalone game uses your Fluxer sign-in and does not require OctoFox OS.\n')


def release(folder, source, record):
    build, news = record['build'], record['news']
    tag = f'egregore-test-{build}'
    gh = ['gh','release']
    def view():
        url = call(*gh,'view',tag,'-R',REPO,'--json','apiUrl','--jq','.apiUrl').decode().strip()
        return api('releases/'+str(int(url.rsplit('/',1)[1])))
    # Create as draft first. A retry resumes a partial upload of this exact
    # commit. Published assets can never be replaced under an existing tag.
    try:
        state = view()
    except subprocess.CalledProcessError:
        call(*gh,'create',tag,'-R',REPO,'--draft','--prerelease','--latest=false',
             '--target',source,'--title',f'Egregore Daily {build} · '+news['title'],
             '--notes-file','-',data=notes(build,news).encode())
        state = view()
    check(state['target_commitish']==source and state['prerelease'] and state['tag_name']==tag,
          'Existing tag belongs to another source')
    assets = {item['name']:item for item in state['assets']}
    missing = [folder/n for n in FILES.values() if n not in assets]
    if missing:
        check(state['draft'], 'Published release incomplete, use a new version')
        call(*gh,'upload',tag,'-R',REPO,*missing)
        state = view()
        assets = {item['name']:item for item in state['assets']}
    check(set(assets)==set(FILES.values()), 'Unexpected release assets')
    for platform, name in FILES.items():
        item = assets[name]
        check(item['state']=='uploaded' and item['size']==record[platform]['size'] and
              item.get('digest')=='sha256:'+record[platform]['sha256'], 'Upload mismatch: '+name)
    if state['draft']:
        call(*gh,'edit',tag,'-R',REPO,'--draft=false','--prerelease','--latest=false')
    check(api('git/ref/tags/'+tag)['object']['sha']==source, 'Wrong release commit')
    for platform, name in FILES.items():
        # No token, browser cookies or user session. Test the launcher URL.
        url = f'https://github.com/{REPO}/releases/download/{tag}/{name}'
        request = urllib.request.Request(url,headers={'Range':'bytes=0-511'})
        with urllib.request.urlopen(request,timeout=45) as res, (folder/name).open('rb') as local:
            check(res.status in (200,206) and res.read(512)==local.read(512),
                  'Public download not ready: '+name)
    print('Public downloads verified:', tag)


def publish(folder):
    envelope = (folder/'testing.json').read_bytes()
    record = verify(envelope)
    build = record['build']
    check(str(build)==folder.name and build>1, 'Wrong spool directory')
    path = 'contents/'+FEED
    current = api(path+'?ref=main')
    live = verify(base64.b64decode(current['content']))
    if live['build']>=build:
        check(live['build']!=build or record==live, 'Build number already public with different content')
        print('Already covered by Daily',live['build'])
        return
    source = (folder/'source').read_text().strip()
    check(len(source)==40 and all(x in '0123456789abcdef' for x in source),'Invalid commit')
    check_files(folder, record)
    check(api('compare/'+source+'...main?per_page=1')['status'] in ('ahead','identical'),
          'Source has not reached main yet')
    for ref in (source,'main'):
        art = api(f'contents/{PATH}/news/{build}.jpg?ref={ref}')
        check(hashlib.sha256(base64.b64decode(art['content'])).hexdigest()==record['news']['sha256'],
              'Release screenshot not in main or source')
    release(folder, source, record)
    # The old file SHA makes the final switch conditional. A competing
    # publication cannot be silently overwritten with an earlier version.
    result = api(path,dict(message=f'Serve Egregore Daily {build} to standalone clients',
                           branch='main',sha=current['sha'],content=base64.b64encode(envelope).decode()))
    print('Daily',build,'published at',result['commit']['sha'])


def drain():
    with (QUEUE/'lock').open('a') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        pending = sorted((d for d in QUEUE.iterdir() if d.name.isdecimal() and d.is_dir()),key=lambda d:int(d.name),reverse=True)
        for folder in pending:
            publish(folder)
            shutil.rmtree(folder)


if __name__=='__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--ready', type=Path, help='Hand a verified release directory to the publisher')
    args = parser.parse_args()
    os.umask(0o077)
    QUEUE.mkdir(parents=True,mode=0o700,exist_ok=True)
    if args.ready:
        enqueue(args.ready.resolve())
    else:
        drain()
