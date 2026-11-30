# Egregore regional simulation

A headless native universe for OctoFox. The server tick loop and its dependencies use the Space Project ECS agents, economy, contract board, database and protocol from [revision 967b9b6](https://github.com/Kalcode/spaceprojectsim/tree/967b9b6fe75710b8a6cd32f99af5cc3743bbbd9d). The shared runtime runs once per universe. Ship Home reads regional traffic and submits freight commands to that same tick loop.

## Run on a development PC

With the Ship Home Godot project prepared as described in its [README](../../experiences/ship-home/README.md), a current stable Rust toolchain and a C compiler, start the service in one terminal. Set `GODOT_BIN` if Godot is outside PATH.

```sh
services/egregore-sim/run-local
```

Launch Ship Home in a second terminal with the matching port. In the ship computer open **Ship → Shared regional traffic**. Orders are filtered by the destination's region. The panel shows active jobs and their status, reconnects after a service interruption and polls only while selected.

```sh
OCTOFOX_EGREGORE_PORT=8786 "${GODOT_BIN:-godot}" --path experiences/ship-home
```

First boot exports all berths, fleets, coast and station locations, local flight routes and linked jump hubs from the flight catalogue. Authored and generated regions use the same export. Facilities receive production inputs from native recipes, and every market prices the donor commodity catalogue. The regional cooperatives, population counts, initial stock and starting funds are new-universe seed policy. Ship Home's sample category is represented by medical goods at research suppliers and ore at mines.

SQLite and the seed live under `$XDG_DATA_HOME/octofox-egregore` (default `~/.local/share/octofox-egregore`). A completed seed database is published atomically. On restart the service opens the last persisted checkpoint. The administrative HTTP API binds to loopback. The service is a development entry point and starts explicitly.

## Integration boundary

In native mode the ship computer, loading bay and lower-deck pallet open the same freight board. Each order quotes the carrier fee after the supplier’s share. Reserve at either endpoint, collect at the supplier, then deliver at the receiving port. Before loading, a reservation can be released. The station’s existing local manifest can be finished first. Offline campaign mode, passenger jobs and account inventory retain their existing owners.

New public delivery lots use native market demand, reachable suppliers, their surplus and the receiving facility’s credits. Captains compete with NPCs for the same native order. A successful reservation moves a finite quantity out of sellable supply. Delivery credits the receiving stock, pays the supplier and records the carrier’s fee in one SQLite transaction. A retry replays the existing stage. Releasing a reservation restores supply and opens a new attempt on the lot. Late commands from an earlier attempt cannot release or collect the new one.

Each local Ship Home profile has a private random bearer credential in Godot user data. The server stores its hash as the carrier identity. Port evidence comes from the local flight scene; the server checks the reported berth against the order. This development API stays on loopback. Cross-device account binding and server-authoritative flight position are prerequisites for public multiplayer. Carrier credits belong to this universe.

The MIT-licensed [server source](native-server) is vendored from [the pinned revision](https://github.com/Kalcode/spaceprojectsim/tree/967b9b6fe75710b8a6cd32f99af5cc3743bbbd9d/crates/sim_server) to extend the tick loop’s exclusive command phase. Local changes cover regional freight posting, captain commands, conditional delivery by the owning NPC, and checkpointing before custody changes. Core agents, SQLite persistence and wire types still build directly from the pinned upstream crates.

## Verification

`python3 services/egregore-sim/smoke.py /absolute/path/to/octofox-egregore /absolute/path/to/seed` builds a disposable universe with the supplied binary and verifies simulated markets, NPC settlement and SQLite recovery across two launches. With the service running, `OCTOFOX_EGREGORE_PORT=8786 godot --headless --path experiences/ship-home --script res://tests/shared_dispatch.gd` opens the real computer panel and checks its response.

Run `python3 services/egregore-sim/freight_smoke.py /absolute/path/to/octofox-egregore /absolute/path/to/seed` to exercise competing carriers, release, stale commands and abrupt restarts. With a funded order at Lantern Station in a disposable running universe, `OCTOFOX_EGREGORE_PORT=8786 godot --headless --path experiences/ship-home --script res://tests/captain_freight.gd` exercises reservation, physical loading and settlement through the controller UI.
