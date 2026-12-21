# SPDX-License-Identifier: GPL-3.0-or-later
from joinery import part, sys, rand
from pressure import dome, orrery, vault, wall
import bridge
import console
import inlay
import lighting
import helm_joinery
import quarters
import runway

root = sys.argv[1]
assemblies = {
    '_well': runway.well,
    '_gate': runway.gate,
    '_trolley': runway.trolley,
    '_talon': runway.talon,
    '_plug': runway.plug,
    # Independent culling and LOD without cutting through a curved panel.
    **{'ribs'+str(i): lambda q=i: dome(q) for i in range(4)},
    **{'liner'+str(i): lambda q=i: wall(q) for i in range(4)},
    'vault': vault,
    'orrery': orrery,
    'valance': inlay.valance,
    'chart': inlay.chart,
    'bunk': inlay.bunk,
    'filter': inlay.filter_return,
    'library': inlay.library,
    'fore': helm_joinery.sill,
    'bridge': helm_joinery.bridge_deck,
    '_post': helm_joinery.post,
    'lighting': lighting.cabin,
    '_carriage': bridge.runner,
    '_pilot': bridge.seat,
    '_anchor': bridge.base,
    '_left': lambda: bridge.arm(-1),
    '_right': lambda: bridge.arm(1),
    '_throttle': lambda: bridge.control(-1),
    '_stick': lambda: bridge.control(1),
    '_coaming': bridge.coaming,
    '_pods': bridge.grip_pods,
    '_rack': bridge.rack,
    '_cassette': bridge.cassette,
    '_desk': console.body,
    '_armchair': quarters.armchair,
    '_low-table': quarters.table,
    '_plant': quarters.plant,
    '_stool': quarters.stool,
    '_lamp': quarters.lamp,
    '_books': quarters.books,
    '_rug': quarters.rug,
    '_hatch': quarters.hatch,
}
for key, build in assemblies.items():
    if len(sys.argv)>2 and key not in sys.argv[2:]:
        continue
    rand.seed("Wayfarer/"+key)
    with part(root, "wayfarer/"+key):
        build()
