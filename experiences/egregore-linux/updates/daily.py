#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Manual private builds. Never send the source or installation packages to the OS repository."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from news import read_news

HERE = Path(__file__).resolve().parent
REPO = 'EriArk/Egregor'
REPO_ID = 1507578495
PATH = 'experiences/egregore-linux/updates'
# The wire identifiers are part of every launcher since the first build.
FEED = f'{PATH}/testing.json'
FILES = {'windows': 'Egregore-Setup-x64.exe', 'linux': 'Egregore-Linux-x86_64.tar.gz', 'armada': 'Egregore-Armada-aarch64.tar.gz'}


def check(value, reason):
    if not value:
        raise ValueError(reason)


def call(*args, data=None):
    return subprocess.check_output(args, input=data)


def require_private():
    info = json.loads(call('gh', 'api', '--hostname', 'github.com', f'repos/{REPO}'))
    check(info.get('id') == REPO_ID and info.get('full_name') == REPO and
          info.get('private') is True and info.get('visibility') == 'private',
          'Refusing to publish outside the private EriArk/Egregor repository')


def api(endpoint, body=None):
    args = ['gh', 'api', '--hostname', 'github.com', f'repos/{REPO}/{endpoint}']
    if body is None:
        return json.loads(call(*args))
    require_private()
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


def prepare_private(folder):
    require_private()
    # Only the builder calls this after its acceptance tests, before sharing
    # packages. Use a private staging directory, never the legacy public queue.
    version = int((HERE/'build.txt').read_text())
    source = call('git', '-C', HERE, 'rev-parse', 'HEAD').decode().strip()
    clean = call('git', '-C', HERE, 'status', '--porcelain', '--untracked-files=normal')
    check(not clean, 'Commit the tested source before handing it to Daily')
    expected, _ = read_news(HERE, version)
    with tempfile.TemporaryDirectory(prefix='egregor-private-') as temp:
        staging = Path(temp)/str(version)
        staging.mkdir(mode=0o700)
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
        publish(staging)


def notes(build, news):
    return (f'![{news["title"]}](https://raw.githubusercontent.com/{REPO}/egregore-test-{build}/{PATH}/news/{build}.jpg)\n\n'
            + '\n'.join('- '+line for line in news['lines']) +
            '\n\n**Windows x64** — Run `Egregore-Setup-x64.exe` and open Egregore from Start. This preview has no publisher certificate.\n\n'
            '**Linux x86-64** — Extract `Egregore-Linux-x86_64.tar.gz` into a writable folder, open the Egregore directory and run `./Egregore`. '
            f'[Linux requirements and first sign-in](https://github.com/{REPO}/blob/egregore-test-{build}/experiences/egregore-linux/README.md).\n\n'
            '**Armada AArch64** — Update for managed standalone handheld installs. Launch Egregore from Apps. This archive requires the local Godot and network runtimes.\n\n'
            'Internal test package. Keep this build in the private project.\n')


def release(folder, source, record):
    build, news = record['build'], record['news']
    tag = f'egregore-test-{build}'
    def gh(*args, data=None):
        require_private()
        return call('gh', 'release', *args, data=data)
    repo = 'github.com/' + REPO

    def view():
        url = gh('view',tag,'-R',repo,'--json','apiUrl','--jq','.apiUrl').decode().strip()
        return api('releases/'+str(int(url.rsplit('/',1)[1])))
    # Create as draft first. A retry resumes a partial upload of this exact
    # commit. Published assets can never be replaced under an existing tag.
    try:
        state = view()
    except subprocess.CalledProcessError:
        gh('create',tag,'-R',repo,'--draft','--prerelease','--latest=false',
             '--target',source,'--title',f'Egregore Daily {build} · '+news['title'],
             '--notes-file','-',data=notes(build,news).encode())
        state = view()
    check(state['target_commitish']==source and state['prerelease'] and state['tag_name']==tag,
          'Existing tag belongs to another source')
    assets = {item['name']:item for item in state['assets']}
    missing = [folder/n for n in FILES.values() if n not in assets]
    if missing:
        check(state['draft'], 'Published release incomplete, use a new version')
        gh('upload',tag,'-R',repo,*missing)
        state = view()
        assets = {item['name']:item for item in state['assets']}
    check(set(assets)==set(FILES.values()), 'Unexpected release assets')
    for platform, name in FILES.items():
        item = assets[name]
        check(item['state']=='uploaded' and item['size']==record[platform]['size'] and
              item.get('digest')=='sha256:'+record[platform]['sha256'], 'Upload mismatch: '+name)
    if state['draft']:
        gh('edit',tag,'-R',repo,'--draft=false','--prerelease','--latest=false')
    check(api('git/ref/tags/'+tag)['object']['sha']==source, 'Wrong release commit')
    # A matching asset digest and size from the private API are mandatory.
    # Never send credentials to the public launcher's distribution endpoint.
    require_private()
    print('Private assets verified:', tag)


def publish(folder):
    require_private()
    envelope = (folder/'testing.json').read_bytes()
    record = verify(envelope)
    build = record['build']
    check(str(build)==folder.name and build>1, 'Wrong spool directory')
    path = 'contents/'+FEED
    current = api(path+'?ref=main')
    live = verify(base64.b64decode(current['content']))
    if live['build']>=build:
        check(live['build']!=build or record==live, 'Build number already in use with different content')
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
    result = api(path,dict(message=f'Record private Egregore Daily {build}',
                           branch='main',sha=current['sha'],content=base64.b64encode(envelope).decode()))
    print('Daily',build,'recorded privately at',result['commit']['sha'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--publish-private', type=Path, required=True, metavar='FOLDER',
                        help='Archive a verified package set in the private game repository')
    args = parser.parse_args()
    os.umask(0o077)
    prepare_private(args.publish_private.resolve())
