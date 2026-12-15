"""Build the shared Crates square once, then stage it beside Ship Home."""
# SPDX-License-Identifier: GPL-3.0-or-later
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

REVISION = '7748957f76b9e21fe92a236f3eef1a40083c6af3'


def build(crates: Path, engine: Path, output: Path) -> None:
    # Export from a pinned commit. Never import or modify the Crates working tree.
    with tempfile.TemporaryDirectory(prefix='egregore-market-') as tmp:
        root = Path(tmp)
        archive = root / 'source.tar'
        subprocess.run(['git', '-C', crates, 'archive', '-o', archive, REVISION, 'games/bazaar'], check=True)
        shutil.unpack_archive(archive, root, filter='data')
        src = root / 'games/bazaar'
        env = dict(os.environ, XDG_DATA_HOME=str(root/'data'), XDG_CONFIG_HOME=str(root/'config'),
                   XDG_CACHE_HOME=str(root/'cache'))
        for args in (['--editor', '--import', '--quit'],
                     ['--export-pack', 'Linux x86_64', str(root/'bazaar.pck')]):
            subprocess.run([engine, '--headless', '--path', src, *args], env=env, check=True, timeout=240)
        output.mkdir(parents=True, exist_ok=True)
        shutil.copy2(root/'bazaar.pck', output)
        shutil.copy2(src/'scripts/skyport.gd', output)
        shutil.copy2(src/'LICENSE', output)
        shutil.copytree(src/'licenses', output/'licenses', dirs_exist_ok=True)
        shutil.copy2(src/'assets/town/provenance.json', output)
        (output/'SOURCE').write_text(f'Crates games/bazaar {REVISION}\n')


def stage_market(game: Path, engine: Path) -> None:
    destination = game/'market'
    supplied = os.environ.get('OCTOFOX_BAZAAR_BUNDLE')
    if supplied:
        bundle = Path(supplied)
        if (bundle/'SOURCE').read_text().strip() != f'Crates games/bazaar {REVISION}' or not all((bundle/item).is_file() for item in ('bazaar.pck', 'skyport.gd')):
            raise ValueError('Rebuild the Bazaar bundle with bundle_bazaar.py')
        shutil.copytree(bundle, destination)
        return
    crates = Path(os.environ.get('OCTOFOX_CRATES_SOURCE', Path(__file__).resolve().parents[3]/'Crates'))
    if 'OCTOFOX_CRATES_SOURCE' in os.environ or (crates/'.git').exists():
        build(crates, engine, destination)
    else:
        print('No Crates source. Local clothing shops enabled, separate Bazaar plaza omitted.')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--crates', required=True, type=Path)
    cli.add_argument('--godot', required=True, type=Path)
    cli.add_argument('--output', required=True, type=Path)
    args = cli.parse_args()
    build(args.crates, args.godot.resolve(), args.output)
