"""Build the shared Crates square once, then stage it beside Ship Home."""
# SPDX-License-Identifier: GPL-3.0-or-later
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

REVISION = 'c18bcaadd46f611dff91dc18c37c795a2063a0e6'


# Import just the market district. The flight game supplies the avatar, sky,
# terrain, world session and SDK. The clan application keeps its private PCK.
PLAZA_SCRIPTS = """
catalogue_art conversation counter_display counter_row dressing festival_client
festival_ground festival_panel festival_plush festival_trim festival_wallet
fitting_booth fitting_garment island_life item_mount landscape market_cue
market_goods population rental_map resident_lines service_menu services_client
skyport square toy_gallery tree_crown
""".split()


def plaza_sources(src: Path, destination: Path) -> None:
    scripts = destination/'scripts'
    scripts.mkdir(parents=True)
    for name in PLAZA_SCRIPTS:
        text = (src/'scripts'/f'{name}.gd').read_text()
        for group in ('assets', 'scripts', 'shaders'):
            text = text.replace(f'res://{group}/', f'res://market/plaza/{group}/')
        text = text.replace('res://addons/traineros/', 'res://addons/avatar/')
        # Crates frames the games at the world origin. This island travels
        # with its sector, so aim the cameras relative to the playing field.
        if name in ('festival_panel', 'toy_gallery'):
            for point in (('ground.STALL', 'ground.ARENA') if name=='festival_panel' else ('SITE',)):
                origin = 'global_position' if point=='SITE' else f'ground.to_global({point})'
                for prefix in ('camera.global_position=', 'camera.look_at('):
                    marker = prefix + point + '+'
                    if text.count(marker) != 1:
                        raise ValueError(f'Review Bazaar camera anchor {marker}')
                    text = text.replace(marker, prefix + origin + '+')
        if name=='festival_panel':
            text = text.replace('world.cue.button_name(world.cue.physical_face(JOY_BUTTON_A))', 'world.cue.menu_key(true)')
            text = text.replace(' or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_A)', '')
        (scripts/f'{name}.gd').write_text(text)
    shutil.copytree(src/'shaders', destination/'shaders')
    for group in ('audio','market','nature','outfits','residents','sky','town'):
        shutil.copytree(src/'assets'/group, destination/'assets'/group)


def build(crates: Path, engine: Path, output: Path, *, plaza: bool = True) -> None:
    # Export from a pinned commit. Never import or modify the Crates working tree.
    with tempfile.TemporaryDirectory(prefix='egregore-market-') as tmp:
        root = Path(tmp)
        archive = root / 'source.tar'
        subprocess.run(['git', '-C', crates, 'archive', '-o', archive, REVISION, 'games/bazaar'], check=True)
        shutil.unpack_archive(archive, root, filter='data')
        src = root / 'games/bazaar'
        if plaza:
            plaza_sources(src, output/'plaza')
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


def stage_market(game: Path, engine: Path, *, standalone: bool = False) -> None:
    destination = game/'market'
    supplied = os.environ.get('OCTOFOX_BAZAAR_BUNDLE')
    if supplied:
        bundle = Path(supplied)
        if (bundle/'SOURCE').read_text().strip() != f'Crates games/bazaar {REVISION}' or not all((bundle/item).is_file() for item in ('bazaar.pck', 'skyport.gd')):
            raise ValueError('Rebuild the Bazaar bundle with bundle_bazaar.py')
        if standalone and not (bundle/'plaza/scripts/square.gd').is_file():
            raise ValueError('Rebuild the Bazaar bundle with the walkable plaza')
        shutil.copytree(bundle, destination, ignore=None if standalone else shutil.ignore_patterns('plaza'))
        return
    crates = Path(os.environ.get('OCTOFOX_CRATES_SOURCE', Path(__file__).resolve().parents[3]/'Crates'))
    if 'OCTOFOX_CRATES_SOURCE' in os.environ or (crates/'.git').exists():
        build(crates, engine, destination, plaza=standalone)
    elif standalone:
        raise ValueError('Standalone requires the Crates source or a complete Bazaar bundle')
    else:
        print('No Crates source. Local clothing shops enabled, separate Bazaar plaza omitted.')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--crates', required=True, type=Path)
    cli.add_argument('--godot', required=True, type=Path)
    cli.add_argument('--output', required=True, type=Path)
    args = cli.parse_args()
    build(args.crates, args.godot.resolve(), args.output)
