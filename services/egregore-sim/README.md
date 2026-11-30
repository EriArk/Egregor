# Egregore regional simulation

A headless native universe for OctoFox. Cargo links the complete Space Project server tick loop, ECS agents, economy, contract board, database and protocol from [revision 967b9b6](https://github.com/Kalcode/spaceprojectsim/tree/967b9b6fe75710b8a6cd32f99af5cc3743bbbd9d). The shared runtime runs once per universe. Ship Home reads its regional traffic on demand.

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

The port dispatch panel observes native contracts. Personal freight, passenger jobs, expeditions, campaign credits and account inventory retain their current owners. Connecting acceptance and custody to the shared runtime requires a captain identity, authoritative commands, a durable acknowledgement and save migration. A native NPC payment never enters a captain's personal wallet via this bulletin.

## Verification

`python3 services/egregore-sim/smoke.py /absolute/path/to/octofox-egregore /absolute/path/to/seed` builds a disposable universe with the supplied binary and verifies simulated markets, NPC settlement and SQLite recovery across two launches. With the service running, `OCTOFOX_EGREGORE_PORT=8786 godot --headless --path experiences/ship-home --script res://tests/shared_dispatch.gd` opens the real computer panel and checks its response.
