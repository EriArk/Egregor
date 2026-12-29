#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stage a local Linux build without inheriting any OctoFox OS state."""
import argparse
import json
from updates.news import read_news
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
base = here.parent / 'ship-home'
repo = here.parents[1]
sys.path.insert(0, str(base))
from sync_sdk import sync_sdk
from bundle_bazaar import stage_market

def stage_avatar(native, destination, runtime=None):
    source = repo/'assets/avatar/packs/trainer-avatar-1'
    if runtime is None:
        subprocess.run([native/'egregore_avatar_pack', source, destination], check=True)
        return
    # git archive deliberately leaves separate, non-code model geometry out.
    # Reuse the unchanged resources of this release without distributing them
    # loose or making any assumptions about the player's profile.
    manifest = (source/'manifest.json').read_bytes()
    names = set(re.findall(r'"([^"\\/]+\.(?:bin|glb|png))"', manifest.decode('utf8')))
    expected = {name if name.endswith('.png') else name+'.tav' for name in names}
    expected.add('manifest.json')
    if (runtime.is_symlink() or not runtime.is_dir() or
            {f.name for f in runtime.iterdir()} != expected or
            any(f.is_symlink() or not f.is_file() for f in runtime.iterdir()) or
            (runtime/'manifest.json').read_bytes() != manifest):
        raise ValueError('Expected the matching installed avatar directory')
    shutil.copytree(runtime, destination)


def package(args):
    from tools.languages import validate
    armada = args.armada_templates is not None
    templates = args.armada_templates or args.desktop_templates
    editor = args.engine.resolve()
    if templates:
        from tools.export_desktop import export_desktop, release_template
        runtime = release_template(editor, templates.resolve(), args.build/'egregore', armada=armada)

    build = int((here/'updates/build.txt').read_text())
    # An installer-only update can keep the most recent game release card.
    news_build = max(int(p.stem) for p in (here/'updates/news').glob('*.json')
                     if p.stem.isdecimal() and int(p.stem) <= build)
    news, art = read_news(here/'updates', news_build)
    out = args.dest.resolve()
    out.mkdir(parents=True, exist_ok=False)
    game = out / 'game'
    game.mkdir()
    shutil.copy2(args.build / 'egregore', out)
    if armada:
        (out/'egregore').chmod(0o755)
        shutil.copy2(here/'armada/DELIVERY.txt', out)
    else:
        shutil.copy2(args.engine, out/'godot')
    if not templates:
        shutil.copy2(here/'updates/build.txt',out/'.egregore-bundle')
        shutil.copy2(args.build / 'egregore-launcher', out)
    for name in ('assets','data','scripts','shaders','licenses'):
        shutil.copytree(base / name, game / name, ignore=shutil.ignore_patterns('__pycache__', '*.pyc'))
    for src in [*base.glob('*.tscn'),base/'default_bus_layout.tres']:
        shutil.copy2(src,game)
    from transport import bundle as bundle_transport
    bundle_transport(out, 'armada' if armada else 'linux')
    sync_sdk(game/'addons/avatar')
    stage_market(game, standalone=True)
    shutil.copytree(here/'title',game/'title')
    (game/'title/news.json').write_text(json.dumps(news), encoding='utf-8')
    (game/'title/news.jpg').write_bytes(art)
    validate(game)
    config = (base/'project.godot').read_text()
    for old, new in [('OctoFox · Ship Home','Egregore'), ('octofox-ship-home','egregore-game'),
                     ('res://transit.tscn','res://title/main.tscn')]:
        if config.count(old)!=1:
            raise ValueError('Unexpected project setting '+old)
        config=config.replace(old,new)
    # The native host receives title and in-game requests as lines on a pipe.
    # Release players buffer print() by default, unlike the editor. In particular,
    # the host cannot grant boarding until it receives "egregore/play".
    if config.count('[application]') != 1 or 'run/flush_stdout_on_print' in config:
        raise ValueError('Review the standalone title command channel')
    config = config.replace('[application]',
                            '[application]\negregore/desktop=true\nrun/flush_stdout_on_print=true', 1)
    if armada:
        # Import mobile textures on the build PC too. Its architecture must
        # not select Forward+ when inspecting the resulting pack.
        if 'renderer/rendering_method="mobile"' not in config:
            raise ValueError('Expected the Armada Mobile renderer')
        config = config.replace('renderer/rendering_method.x86_64="forward_plus"\n', '')
        config = config.replace('[rendering]', '[rendering]\ntextures/vram_compression/import_etc2_astc=true', 1)
    else:
        # The launcher's compatibility switch still selects OpenGL explicitly.
        config = config.replace('renderer/rendering_method="mobile"', 'renderer/rendering_method="forward_plus"')
    (game/'project.godot').write_text(config)
    for name in ['LICENSE','LICENSING.md','THIRD_PARTY_NOTICES.md']:
        shutil.copy2(repo/name,out)
    shutil.copy2(here/'egregore.svg',out)
    shutil.copy2(repo/'assets/avatar/README.md',game/'licenses/avatar.md')
    stage_avatar(args.build, out/'avatar', getattr(args, 'avatar_runtime', None))
    if args.keychain and not templates:
        if not args.keychain_notice:
            raise ValueError('Include the QtKeychain notice')
        (out/'lib').mkdir()
        shutil.copy2(args.keychain,out/'lib/libqt6keychain.so.1')
        shutil.copy2(args.keychain_notice,game/'licenses/QtKeychain.txt')
    with tempfile.TemporaryDirectory() as scratch:
        env = dict(os.environ, XDG_DATA_HOME=scratch, XDG_CONFIG_HOME=scratch, XDG_CACHE_HOME=scratch)
        # Keep the PC import path. Cross builds run the editor in place.
        importer = editor if armada else out/'godot'
        for options in (['--import'], ['--script', here/'tools/bake_coasts.gd']):
            result=subprocess.run([importer,'--headless','--path',game,*options],env=env,check=True,
                                  stdout=subprocess.PIPE,stderr=subprocess.STDOUT, text=True)
            if 'ERROR:' in result.stdout or 'SCRIPT ERROR' in result.stdout:
                raise RuntimeError(result.stdout[-5000:])
        if templates:
            export_desktop(out, editor, runtime, env, armada=armada)
            return
    shutil.rmtree(game/'.godot/editor',ignore_errors=True)
    shutil.copy2(here/'Egregore',out)
    shutil.copy2(here/'install.py',out)
    shutil.copy2(here/'README.md',out)
    for program in ('egregore','egregore-launcher','godot'):
        env = dict(os.environ)
        if program == 'egregore':
            env['LD_LIBRARY_PATH'] = str(out/'lib')
        else:
            env.pop('LD_LIBRARY_PATH', None)
        libraries = subprocess.run(['ldd',out/program],check=True,env=env,
                                   stdout=subprocess.PIPE,text=True)
        missing = [line.strip() for line in libraries.stdout.splitlines() if 'not found' in line]
        if missing:
            raise RuntimeError(f"{program} requires {', '.join(missing)}")


def main(argv=None):
    parser=argparse.ArgumentParser()
    for name in ('build','engine','dest'):
        parser.add_argument('--'+name,required=True,type=Path)
    parser.add_argument('--avatar-runtime', type=Path, help='Reuse the unchanged avatar directory from the matching installed game')
    parser.add_argument('--keychain',type=Path)
    parser.add_argument('--keychain-notice',type=Path)
    templates = parser.add_mutually_exclusive_group()
    templates.add_argument('--desktop-templates', type=Path, help='Build a compiled desktop runtime using matching Godot release templates')
    templates.add_argument('--armada-templates', type=Path, help='Build for Armada with version.txt and linux_release.arm64')
    args = parser.parse_args(argv)
    if args.desktop_templates or args.armada_templates:
        # The destination is never a half-exported project, even on failure.
        destination = args.dest.resolve()
        destination.parent.mkdir(parents=True, exist_ok=True)
        if destination.exists():
            parser.error('Choose a new release directory')
        with tempfile.TemporaryDirectory(dir=destination.parent) as work:
            args.dest = Path(work)/'bundle'
            package(args)
            args.dest.rename(destination)
    else:
        package(args)


if __name__ == '__main__':
    main()
