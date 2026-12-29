# Atlas wood

Run `python3 grain.py /absolute/path/to/new-output-directory` with NumPy,
SciPy and the project's Godot binary on PATH or in `GODOT`. Copy the
resulting `bast.res` into `assets/frontier/botany`. The numerical fields
come from the fixed seed in this directory. The packer stores linear
eight-bit relief, transverse slope and scars in one mipmapped texture.
There are no source photographs.

In `botany_tree.gd`, each large sweep closes with a duplicate vertex along
its grain seam. The wood uses the negative part of UV2, the leaf stencil
uses the positive part. The longitudinal scale follows branch length.
The seven climates share the field. The material varies the number of
turns around a stem, the length of the scales and the lichen cover.

On a near canopy instance the Y custom channel carries the additional
root depth. The survey bounds the area under both models in a cell using
the actual coastal triangles. Only the buried ends move in the shader.
Trunks, collars, canopies, cast shadows and landing reservations stay put.
Run `tests/botany_pods.gd` for sockets, active folds, LOD limits and
swept outlines. Run `tests/biome_roots.gd` for the deployed toes.

## Fruit skin

Run `python3 cuticle.py /absolute/path/to/new-skin` with the same
dependencies in a second, empty location. Install the resulting
`cuticle.res` alongside `bast.res`. The apple's surface gets its own
seamless 192 × 192 RGB field containing blush, bloom and lenticels,
including all seven mip levels. The shader follows the fruit's turning
axis and softens the pores with distance. A stalk still uses bark, so
wood knots cannot wrap onto the flesh. No extra geometry or live
texture generation is involved.

To check a rebuild use the SHA-256 of `texture.get_image().get_data()`
after saving and reopening, including the mip chain. The compressed
container may have a different resource ID between runs.

| Field | Loaded RGB data |
| --- | --- |
| bast | `b997ef1b13512743253679483ce05c2af541ee10927844c1c441284361abb356` |
| cuticle | `2e9921971be99edc41669629140f564e52804be8fefd755cd8eb5326ce999c4c` |
