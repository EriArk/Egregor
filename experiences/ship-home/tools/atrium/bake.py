# SPDX-License-Identifier: GPL-3.0-or-later
"""Original outer-station exchange kits. Rebuild one .res per assembly."""
from pathlib import Path
import sys

from fittings import fern, part, rand
import bays
import exchange
import shell
import transit
import vault


def bake(out):
    recipes = {
        'hall/hull': shell.pressure_hull,
        'hall/deck': shell.paving,
        'hall/market': exchange.kiosk,
        'hall/tea': bays.cafe,
        'hall/shop': bays.controls,
        'hall/bank': transit.district,
        'vault/prism': vault.prism,
        'vault/cinder': vault.cinder,
        'vault/sounding': vault.sounding,
        'moving/optical': vault.optical,
        'moving/impeller': vault.impeller,
        'moving/sonar': vault.sonar,
        'moving/switch': bays.switch,
        'moving/paper': exchange.paper,
        'moving/car': transit.car,
        'moving/cart': bays.baggage_cart,
        'moving/saffron': lambda: fern(['39945f','707d33','b3d647'], 'ffa83b'),
        'moving/fuchsia': lambda: fern(['428956','67c691','1b9181'], 'ff5b98',41),
        'moving/indigo': lambda: fern(['448276','38b5a1','6a9fe9'], 'c987ff',85),
    }
    for key, recipe in recipes.items():
        rand.seed('atrium/'+key)
        with part(out,key):
            recipe()


if __name__ == '__main__':
    bake(Path(sys.argv[1]))
