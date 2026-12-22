# Shared market

`market/` is the prepared Egregore subset of `games/bazaar` from
[Crates at eca565fa](https://github.com/EriArk/Crates/tree/eca565fa7d6470d5a881d1041a1ddbb94c4d9971/games/bazaar).
The original license, individual notices, provenance and revision travel with
it. The exporter namespaces resources and adapts the cameras to the moving
plaza. Verify a clean checkout before staging.

```sh
(cd vendor/market && sha256sum -c ../market.sha256)
```

To reproduce it, export from a local clone containing the pinned commit.
Choose a new scratch path and compare the result before replacing any files.

```sh
python3 -B experiences/ship-home/bundle_bazaar.py --crates "$CRATES" --output "$PC_SCRATCH/bazaar"
diff -qr vendor/market "$PC_SCRATCH/bazaar"
```

An explicit `OCTOFOX_BAZAAR_BUNDLE` takes precedence, followed by an
explicit `OCTOFOX_CRATES_SOURCE`. Otherwise the client uses this checkout.
Godot imports and rewrites a few import paths in the staged directory.
