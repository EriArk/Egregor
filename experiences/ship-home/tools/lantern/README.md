# Lantern Station and Willow

The shipped scene uses the meshes under `assets/lantern`, the existing port and
the line from contact 0 to contact 15. The pilot can walk from landing 01
to public pier 02, use the station desks, sit, listen to the piano, ride the
lift and look out of the windows through two telescopes. Willow is the actual
scheduled ferry. Its trip, ticket, reserved seat and refund still belong to
`scripts/public_line.gd`.

## Meshes

From the checkout root, choose a new subdirectory under a disk-backed build
directory. Use the same Godot 4.7.2 as the game, Python 3, a C++17 compiler
with OpenMP, and Embree 4 including its development files.

```sh
export GODOT=/path/to/godot
export PC_SCRATCH=/path/to/local/build/directory
tool=experiences/ship-home/tools/lantern
bash "$tool/rebuild.sh" "$PC_SCRATCH/lantern-bake"
diff -qr experiences/ship-home/assets/lantern "$PC_SCRATCH/lantern-bake/lantern"
```

The build reuses the small mesh writer from Pier 03. `hall` covers arrivals,
the airlock and dispatch. `west` covers the rooms behind the glazed gallery.
`outer` includes the apron, envelope and the upper watch floor. `detail` and
`recital` supply moving parts and furnishings. `willow` contains the landing
pier, hull and cabin of the public launch.

`irradiance.cpp` traces local visibility on the generated geometry before
`pack.gd` batches it into Godot resources. Use the default 18 samples for a
comparison with the checked-in bake. The game does not need Embree or Python
to draw the station. Doors, controls, windows, mobile fittings, residents,
collision, seats and gameplay live in `scripts/lantern`, `station_rooms.gd`
and `lantern_concourse.gd`. Update both the physical clearance and the walk
test when changing the apron, ferry path or any doorway.

## Music

`recital/roll.py` contains the score of *The Last Window*. To render it,
point it at the directory containing the original `Player_dyn*_rr1_*.wav`
files of the [CC0 piano](../../assets/audio/SOURCES.md#score). The renderer
uses Python 3 and FFmpeg with libvorbis.

```sh
python3 "$tool/recital/roll.py" "$PIANO_WAV_DIR" "$PC_SCRATCH/recital"
```

Ship the Ogg and the roll together. Each roll event is an onset in seconds,
a MIDI note and the time until the key is released. The player does not run
a sampler. `pianola.gd` uses the audio playback clock to move the keys, and
fades back to the regular score as the pilot walks out.

## Checks

Run `tests/lantern_visit.gd` and `tests/lantern_clearance.gd` from an
isolated staged game with the project tests available. The first walks
through both levels and back, including cancelling the lift before and after
the halfway point. The second sweeps the launch through the actual station
geometry. `port_walk.gd`, `public_passage.gd` and `ferry_connections.gd` cover
service access, fares and return journeys.
