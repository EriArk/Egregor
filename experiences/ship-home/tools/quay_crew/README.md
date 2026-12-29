# Quay signals

Original Egregore geometry and illustration. GPL-3.0-or-later. The Chubrik,
clothes, portrait and six carried items come from the existing passenger.
This folder builds the six hand signals, their painted cloth and a single
dry cradle. No type, flags from an external collection or scanned materials
are used.

Run from the ship-home project directory. Supply a new scratch directory
outside Git and use the project's Godot 4.7.2 binary. The offline path uses
Python 3, NumPy, SciPy, Pillow and the existing Frontier and Pier 03 tools.

```sh
GODOT=/path/to/godot bash tools/quay_crew/rebuild.sh "$SCRATCH/new-directory"
```

The 13 compressed resources in `ready/` correspond to
`assets/frontier/quay_crew/`. Each staff has its palm at the origin.
The first half of the cloth is rectangular to keep the trade mark legible.
The edge silhouette changes by trade. The shader moves only the fabric and
uses a host-driven clock. One image with mipmaps is needed per role.

Run `res://tests/frontier_quay_crew.gd` headless in a staged game. For a
960 × 540 Compatibility inspection set `QUAY_CREW_SHOTS` to a fresh absolute
output directory and run `res://tests/frontier_quay_crew_views.gd`. Optional
arguments after `--` select `six meet talk signal hoist land thanks after`.
The fixture uses the wharf when installed and a plain deck otherwise.
All shots share the unmodified passenger rig. The last seven follow the
same courier from the first approach until the quay opens.
