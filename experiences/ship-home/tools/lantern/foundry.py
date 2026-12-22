# SPDX-License-Identifier: GPL-3.0-or-later
"""Lantern's millimetre-detail mesh source. Bake in metres, Y up, deck-local."""
from forge import *  # noqa: F401,F403

GLASS, FLOOR, LIT = 9, 10, 11


@contextmanager
def part(output_dir, key):
    key = pathlib.PurePath(key)
    if key.is_absolute() or ".." in key.parts or key.suffix or len(key.parts) < 2:
        raise ValueError(f"Expected a relative folder/name, got {key}")
    out = pathlib.Path(output_dir) / key.with_suffix(".bin")
    out.parent.mkdir(exist_ok=True, parents=True)
    group = [Mesh() for _ in range(LIT + 1)]
    with batch(group):
        yield
    if not any(m.idx for m in group):
        raise ValueError(f"No geometry in {key}")
    print(key)
    save(out, [group])
