# Egregore regional simulation

A headless native universe for OctoFox. The server tick loop and its dependencies use the Space Project ECS agents, economy, contract board, database and protocol from [revision 967b9b6](https://github.com/Kalcode/spaceprojectsim/tree/967b9b6fe75710b8a6cd32f99af5cc3743bbbd9d). The shared runtime runs once per universe. Ship Home reads regional traffic and submits freight commands to that same tick loop.

## Market history on restart

The upstream loader collects all rows before trimming each market to 200 ticks.
The runtime opens a separate read-only connection for initial agent loading.
An indexed temporary view limits each market to its most recent distinct ticks
and keeps all goods for each tick. Closing the reader removes the view. The live
writer and historical queries keep their original database and all previous rows.

The container needs a writable temporary directory for SQLite sorts.
Keep the root filesystem read-only and mount the 32 MiB tmpfs from
[the service configuration](../backend/deploy/compose.egregore.yaml).
The process shares the API network namespace. Recreate the simulation with
the API when the API container changes, keeping the existing world volume.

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

### Account dispatch

The OctoFox backend authenticates the shell session for each manifest, maneuver and freight request. Only the launched Ship Home peer receives the dispatch SDK capability. The shell checks the expected player before sending a request and again before returning the reply. Different devices may use different local profile names and independent login sessions for the same server player.

To run a shared universe, configure the backend and the native process with the same private 32-byte hex `OCTOFOX_EGREGORE_BRIDGE_KEY` and the same `OCTOFOX_EGREGORE_PORT`. Both must share loopback (including the network namespace when containerized). Configure these values in the service environment. Keep the key off client machines in a hosted deployment. The shell talks to its normal authenticated backend. The native admin listener remains private. With the bridge configured, `run-local` selects `accounts.sqlite`. The explicit standalone development universe keeps its own `universe.sqlite`, per-profile credentials, consignments and balances. A standalone client opts into that world by setting the port locally.

A captain starts at Lantern Station. Departure, course and confirmed arrival carry a berth revision. The service computes the earliest arrival over native travel routes and reciprocal jump gates. Freight actions verify the current berth revision in the transaction that changes custody. Loading and delivery also require physical docking at the appropriate port. The account also owns a flight record with sector-local position, attitude, velocity, throttle, cruise state and the plotted destination. On opening Ship Home mid-flight, another session of the same account restores the ship and takes the helm. The previous session can watch or explicitly take control again from its cockpit. Each helm transfer advances the berth revision. Out-of-order samples and commands from a displaced session are rejected.

During an autopilot cruise leg the native service advances the ship toward the reported waypoint using The Space Project’s transit progression. It holds at the leg endpoint until a client resumes approach. Manual physics, obstacle checks, shift activation and final approach run on the piloting device. Nearby captains appear on the cockpit scope within 1.6 km, with sector-local position, motion and a short callsign. Docking removes the contact. A disconnected manually flown ship ages off other scopes while retaining its account save. Carrier credits belong to the shared universe.

### Waypoints and helm handoff

Upgrade the API bridge before enabling a native server that advertises `flight.waypoints`. A client only sends the optional `frame.waypoint` after seeing that capability. Older servers still receive the pose, with free-point guidance local to the client. The stored flight JSON needs no additional columns. The sample carries the target sector, local position in metres, `kind` (`mark` or `survey`) and `engaged`. Berth plots continue to use the existing berth revision and target. A free point has `pilot=false` so legacy readers cannot resume it as a port approach.

A waypoint must be in a known sector and within 39 km of its origin. The optional live cruise endpoint must match the current sector and the point's horizontal coordinates, at the ship's cruise height. Only a submitted cruise segment advances while disconnected. Climb, jumps, approach, survey work and docking need a client. The server returns the point to the owning account. Other pilots receive pose and velocity with the private cruise endpoint omitted from navigation (null). The account's existing helm ownership, sequence and revision checks apply.

### Regional traffic in the cockpit

The exterior hull, cockpit scope and Contacts drawer share the same track within 1.6 km. Other pilots use their ship’s saved attitude and motion. For native NPCs the server publishes public leg endpoints, distance progress, estimated remaining time and docking state from the ECS ship snapshot. Ship Home maps these onto the sector's flight coordinates. The service cradle receives one ship while others can hold alongside. Cross-region gate crossings leave the departing region’s traffic. The account manifest includes these tracks. Standalone development clients poll the loopback region endpoint. Offline campaigns keep their local fleet.

When a region exceeds 64 NPC tracks, the account view retains the active service vessel first, distress and fuel requests second, then the nearest tracks with known flight anchors. Ties use stable IDs. The public traffic endpoint has no captain assignment or observer location. Only nearby hulls need models in the client. The regional `ports` map contains public facility capacity, occupied bays, queue depth, shortages and interrupted production. These reports come from the market and facility snapshots. They do not alter the docking transaction.

Select a vessel in Contacts to read its transponder, highlight it on the scope or plot the NPC’s destination port.
With comms powered, **Hail vessel** opens the NPC’s current activity and cargo report. The vessel can relay a funded public consignment from its arrival port (or departure port on a gate-bound leg). The captain sees the good, units, supplier, receiver and fee before reserving the lot. **Plot pickup** targets the supplier. Dispatch checks the relay’s leg again on the simulation tick and validates the account’s sector, helm and berth revision when committing. Once reserved, the lot is visible on the ordinary warehouse manifest across sessions. Collection and settlement use the existing dockside controls. An occupied pallet or an empty board is shown explicitly.

**Flight service** on the radio offers jobs from the current state of that NPC. The Contacts drawer also holds the captain’s current or last service receipt and lets the captain track the vessel, plot its port or cancel an active job.

* An NPC on a cargo or contract run of at least 2 km can hire one escort within the first 30% of its leg. The escrow fee uses the native VIP escort tariff. Join within 650 m, cover at least 75% of the remaining route in formation and reach the destination with the convoy. The sim monitors consecutive observations and paces the escorted vessel to 120 cockpit metres/s. A pilot waiting at the destination earns no fee.
* A stationary ship at a port with at most 20% fuel can ask for a transfer from that port's market. Fly within 250 m. The vessel buys enough available fuel to reach 55% and reserves 200 credits for the captain. The fee settles when the ship starts travelling from that port. If the order expires or is cancelled, the NPC recovers its service fee and keeps any fuel already purchased.
* The native tick owns settlement and escrow. The account's current helm publishes the flight position. In a standalone universe the local captain transmits a position while flying. The generated seed includes sector-local port coordinates and existing exports can use the bundled flight catalogue.

A vessel on a same-sector leg can broadcast a regional rendezvous call through Contacts. The locator tracks it beyond visual range. An accepted contact slows to 20 m/s for the approach. Ship-to-ship transfers require a current helm fix within 180 m. Port transfers accept a verified berth or a fix within 250 m.

| Call | Pickup | Handover | Fee |
| --- | --- | --- | --- |
| Fuel rendezvous | Up to 12 fuel units from the departure port | Low-tank vessel in flight | 300 CR |
| Freight handoff | Up to four uncommitted units from the vessel | Destination market with demand for that commodity | Prepaid station fee shown in the quote |
| Crew evacuation | One crewmate from a vessel in distress with at least two aboard | Crew at the destination facility | 600 CR |

For a local market shortage, regional dispatch funds one delivery contract. The station board lists the name of a vessel already bringing suitable unassigned cargo, the quantity, the receiving port and the carrier fee. The same lot can be booked from the vessel’s radio. On handoff the vessel sells the goods to the station and the captain takes custody. Only unloading credits the receiving market and pays the carrier. A cancelled or missed pickup leaves the order available from its warehouse supplier if stock and funding permit. Previously accepted independent freight calls retain their original terms.

The tick checks the leg and cargo at transfer time. The ledger stores custody and reserves the fuel purchase price until handover. If the fuel meeting is missed, the canisters can be returned at their supplier and the vessel recovers its money. A carrier with freight or a survivor aboard can finish at the destination after the original vessel leaves. Run the three handoffs and the missed-meeting regression with `pytest services/egregore-sim/account_smoke.py -k rendezvous` in the account smoke environment.

In a shared region, the local campaign copy of a native fleet ship is hidden.

The MIT-licensed [server source](native-server) is vendored from [the pinned revision](https://github.com/Kalcode/spaceprojectsim/tree/967b9b6fe75710b8a6cd32f99af5cc3743bbbd9d/crates/sim_server) to extend the tick loop’s exclusive command phase. Local changes cover regional freight posting, captain commands, conditional delivery by the owning NPC, and checkpointing before custody changes. Core agents, SQLite persistence and wire types still build directly from the pinned upstream crates.

## Verification

`python3 services/egregore-sim/smoke.py /absolute/path/to/octofox-egregore /absolute/path/to/seed` builds a disposable universe with the supplied binary and verifies simulated markets, NPC settlement and SQLite recovery across two launches. With the service running, `OCTOFOX_EGREGORE_PORT=8786 godot --headless --path experiences/ship-home --script res://tests/shared_dispatch.gd` opens the real computer panel and checks its response.

Run `python3 services/egregore-sim/freight_smoke.py /absolute/path/to/octofox-egregore /absolute/path/to/seed` to exercise competing carriers, release, stale commands and abrupt restarts. With a funded order at Lantern Station in a disposable running universe, `OCTOFOX_EGREGORE_PORT=8786 godot --headless --path experiences/ship-home --script res://tests/captain_freight.gd` exercises reservation, physical loading and settlement through the controller UI.

The account handoff test uses the backend test suite's disposable PostgreSQL and provider fixture. It starts the real native service and drives three Ship Home processes through separate test shell sockets. One pilot loads a consignment and leaves during cruise, a second account watches the departure on the cockpit scope, and the receiving device resumes the first pilot’s voyage and delivers the cargo. Set `EGREGORE_BIN`, `EGREGORE_SEED`, `TRAINEROS_TEST_POSTGRES_BIN`, `SHIP_PROJECT` (with SDK assets imported) and `GODOT_BIN`. From the repository root run:

```sh
PYTHONPATH="services/backend:services/backend/tests:${PYTHONPATH:-}" python3 -m pytest -q -s services/egregore-sim/account_smoke.py
```

An optional `SECOND_SHIP_RUNNER` executable can run the receiving client on a second machine. Give it a private tunnel to the test SDK socket specified by `TRAINEROS_SDK_ENDPOINT` and a separate temporary Godot data directory.

With the same native binary, seed, Godot executable and imported project, run `python3 services/egregore-sim/traffic_smoke.py` for a disposable regional arrival. It pauses the native clock on approach and at docking to verify a single vessel across the 3D scene, scope and station selection.

### Port production and onward freight

Ship Home exports the local shipyard and four workshop recipes to `production-lines.json`. The native service uses the matching catalogue shipped with the binary for older seeds. Each shift runs one complete recipe against the same sellable market stock used by NPCs, warehouse deliveries and moving handoffs. A closed facility, missing input or full output shelf prevents the batch. A funded regional order can source the output for another workshop. Open a docked port’s production entry in the ship computer or its shared warehouse to inspect the live input quantities, product and storage limit.

Run `python3 services/egregore-sim/industry_smoke.py /path/to/octofox-egregore /path/to/exported/seed` to exercise a food delivery, component fabrication, onward shipment and culture-sample production on a disposable three-port route.

### Hosting the account universe

The backend deployment has an optional `services/backend/deploy/compose.egregore.yaml` overlay. Build the runtime image with the simulation Dockerfile, a Linux release binary named `octofox-egregore` and the exported world directory named `seed/` in the build context. Pass the existing Python backend image as the `API_IMAGE` build argument. Set `EGREGORE_IMAGE` to the resulting image. The API image itself must include the account dispatch routes.

Create a private `secrets/egregore.env` beside the deployment Compose files with `OCTOFOX_EGREGORE_PORT=8786` and a random 32-byte hex `OCTOFOX_EGREGORE_BRIDGE_KEY`. Both containers read the same secret. Keep it stable on redeploy. Append the overlay to the existing Compose file list and bring up `api` and `egregore` together. The native listener uses the API container’s loopback interface. Only the authenticated backend routes are exposed to clients. The named volume `egregore-world` holds the shared universe and captain state separately from PostgreSQL. Include that volume in backups using a consistent SQLite backup or a stopped simulation.

While docked, Shared freight also lists up to six warehouse pickups at other directly connected ports in the same sector. The server ranks available, funded consignments by cruise time to the supplier and then by carrier fee. **Track supplier** plots the pickup port. The pallet stays available to other carriers until a reservation succeeds. [Ship computer on the development universe](../../docs/evidence/2026-12-01-regional-pickups/ship-computer.webp)
