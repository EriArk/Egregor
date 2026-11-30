# Freight handoff between PC and Odin 2

On 30 November 2026 two independent Ren sessions used the production dispatch service. Both clients launched the installed Ship Home from the OctoFox shell.

| Step | Observation |
| --- | --- |
| [PC at Twin Spurs](pc-loaded.webp) | Reserved and loaded 12 components for Lantern Biostation on contract 21. The quoted fee was 3,215 carrier credits. The balance was zero. |
| [Odin 2 in flight](odin-resumed.webp) | The PC exited Ship Home during the climb after departure. Odin reopened the flight and continued on autopilot to the same station. |
| [Odin 2 at the recipient](odin-delivery.webp) | The station offered delivery of the same 12 components for the original fee. Confirming removed the active order and put the components on the laboratory shelf. |
| [PC after reopening](pc-after-delivery.webp) | The account was docked at Lantern Biostation with 3,215 carrier credits and an empty freight manifest. The shelf showed 12 components. |

A read-only check of the production ledger found zero paid rows for this lot before delivery and one afterward. Reopening the PC client preserved the same paid tick, row count and balance. The isolated freight smoke test also replayed the delivery command and verified a single payout across two abrupt simulation restarts. Remote keyboard and pointer input operated the game on both machines.
