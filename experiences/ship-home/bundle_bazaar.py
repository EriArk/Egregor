"""Build the shared Crates square once, then stage it beside Ship Home."""
# SPDX-License-Identifier: GPL-3.0-or-later
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

REVISION = 'eca565fa7d6470d5a881d1041a1ddbb94c4d9971'


# One namespaced set of sources and art. The walkable public market lives on
# the coast. The clan destination gets its own world inside this same game.
PLAZA_SCRIPTS = """
catalogue_art conversation counter_display counter_row dressing festival_client
festival_ground festival_panel festival_plush festival_trim festival_wallet
fitting_booth fitting_garment island_life item_mount landscape market_cue
market_goods population rental_map resident_lines service_menu services_client
skyport square toy_gallery tree_crown
clan_space clan_client clan_hub clan_builder clan_district clan_workers clan_lift
clan_storage clan_settlement clan_goods ground_plan ground_kit ground_lagoon
ground_layouts ground_loft personal_world walker island_visit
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
    for group in ('audio','market','nature','outfits','residents','sky','town','clan','transit'):
        shutil.copytree(src/'assets'/group, destination/'assets'/group)


def build(crates: Path, output: Path) -> None:
    # Export from a pinned commit. Never import or modify the Crates working tree.
    with tempfile.TemporaryDirectory(prefix='egregore-market-') as tmp:
        root = Path(tmp)
        archive = root / 'source.tar'
        subprocess.run(['git', '-C', crates, 'archive', '-o', archive, REVISION, 'games/bazaar'], check=True)
        shutil.unpack_archive(archive, root, filter='data')
        src = root / 'games/bazaar'
        plaza_sources(src, output/'plaza')
        shutil.copy2(src/'LICENSE', output)
        shutil.copytree(src/'licenses', output/'licenses', dirs_exist_ok=True)
        shutil.copy2(src/'assets/town/provenance.json', output)
        (output/'SOURCE').write_text(f'Crates games/bazaar {REVISION}\n')


def stage_market(game: Path, *, standalone: bool = False) -> None:
    destination = game/'market'
    supplied = os.environ.get('OCTOFOX_BAZAAR_BUNDLE')
    # The private game checkout carries its exact, prepared Crates revision.
    # Keep explicit inputs available for maintainers testing a new revision.
    bundled = Path(__file__).resolve().parents[2]/'vendor/market'
    if not supplied and 'OCTOFOX_CRATES_SOURCE' not in os.environ and bundled.is_dir():
        supplied = bundled
    if supplied:
        bundle = Path(supplied)
        required = ('square', 'clan_space', 'clan_hub', 'clan_builder', 'clan_storage', 'island_visit')
        if ((bundle/'SOURCE').read_text().strip() != f'Crates games/bazaar {REVISION}'
                or not all((bundle/'plaza/scripts'/f'{item}.gd').is_file() for item in required)):
            raise ValueError('Rebuild the Bazaar bundle with the plaza and clan destination')
        shutil.copytree(bundle, destination, ignore=shutil.ignore_patterns('*.pck', 'boardwalk'))
    else:
        crates = Path(os.environ.get('OCTOFOX_CRATES_SOURCE', Path(__file__).resolve().parents[3]/'Crates'))
        if 'OCTOFOX_CRATES_SOURCE' in os.environ or (crates/'.git').exists():
            build(crates, destination)
        elif standalone:
            raise ValueError('Standalone requires the Crates source or a complete Bazaar bundle')
        else:
            print('No Crates source. Development build without public and clan destinations.')
            return
    shutil.copytree(Path(__file__).resolve().parents[1]/'egregore-linux/boardwalk', destination/'boardwalk')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--crates', required=True, type=Path)
    cli.add_argument('--godot', type=Path, help=argparse.SUPPRESS)  # accepted by older build scripts
    cli.add_argument('--output', required=True, type=Path)
    args = cli.parse_args()
    build(args.crates, args.output)
