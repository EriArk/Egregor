# Ship Home workstation checks · 28 November 2026

Ship Home was installed on Odin 2 and Flip 2. The device walkthrough used Odin's mapped controller input through its input device. The capture shows the existing Ren profile. Live profile currency and inventory were left intact.

| Screen | Capture |
| --- | --- |
| Ship overview and servicing | [Odin](odin-ship.jpg) |
| Owned Traveller blueprint, its output and material counts | [Odin](odin-market.jpg) |
| Directly linked fabricator recipe | [Odin](odin-printer.jpg) |
| Ore refining at the workstation | [Odin](odin-refinery.jpg) |
| A finished cartridge in Ready | [Isolated inventory fixture](fixture-ready.jpg) |

On Odin, Select opened the station chooser. From the computer, choosing the owned Traveller blueprint opened Trail cloak. The printer showed the six cotton cartridges and one aluminium cartridge missing. Back restored the Traveller card. Previously the owned card had no action; the player had to leave the computer and select the plan again at the machine.

The automated controller fixture buys the reusable shell plan, reviews and cancels a print, confirms a print, switches to the running order, collects the ready result and returns to Market. The test supplies the inventory replies and advances the job timer. The device walkthrough did not place a live order. Further fixtures cover retaining local samples after an unconfirmed transfer, the empty shell for an extra refinery batch, input prompts, station travel and pause.

## Full set and collection

The later build adds **Full set** alongside the four individual garment parts. The Traveller screen lists 12 cotton, 2 aluminium, 3 plastic and 1 steel cartridge and shows when the last piece finishes. Each piece keeps its own timer. **Collect all** collects the ready items at the current station. A later completion stays in the queue until the next collection.

![Traveller full-set confirmation on Odin 2, with test materials](odin-full-set.jpg)

- On isolated PostgreSQL, the HTTP test withheld one steel cartridge and verified that no materials were consumed and no jobs appeared. It submitted duplicate print and collection requests concurrently, checked the four distinct inventory items and saved the shared avatar recipe using their actual IDs. Ten workshop, ship computer and outfit tests passed. A separate run against the backend modules used for deployment passed 39 workshop, profile and outfit tests.
- Ship Home was installed on Odin 2 and Flip 2. On Odin, the installed Godot project ran with the Vulkan mobile renderer and scripted controller input. Using simulated inventory replies, it displayed the shortfall, confirmed the combined cost, retried after a lost reply, collected the results and showed all four slots in the fitting station. The screenshot above is from this run. The Flip installation was not used for a second walkthrough.
- The deployed API and worker include the workshop changes and the shared wardrobe validation required to equip manufactured items. Readiness and the workshop authentication check passed. The acceptance run used isolated stock and did not place a purchase or print on either owner's live profile.

The remaining fitting station, aquarium, decoration and flight interface criteria are tracked in [issue 276](https://github.com/EriArk/OctoFox-OS/issues/276). Shared wardrobe and Bazaar acceptance are tracked in [issue 271](https://github.com/EriArk/OctoFox-OS/issues/271).

## Fitting station cartridge block

Each shade has a physical socket on the fitting platform. Inserting a matching inventory cartridge fills its socket and records the shade in the player's permanent palette. A loaded socket survives leaving the booth. Painting one channel on one owned garment empties that socket. Preview, cancel, reapplying the same finish and restoring the factory finish use no pigment. Previously unlocked colours and existing garment finishes survive the migration. Previously unlocked shades start with empty sockets.

![Odin 2 showing Rose gold loaded, no spare cartridges and the preview before application](odin-dye-block.jpg)

The new Ship Home build was installed on Odin 2 and Flip 2. On Odin, a scripted joypad walkthrough with the SDK avatar, Vulkan mobile renderer and isolated inventory checked the metallic preview, cancellation, replay of a lost insertion reply, the visible loaded cartridge, application and the empty socket. The screenshot is from that walkthrough. No personal cartridges were used.

The PostgreSQL and HTTP suite passed 55 workshop, botanical pigment, profile and foundation tests in isolation. It covered concurrent duplicate loading and painting, ownership, an empty socket, a free repeat of the current finish and reloading an already discovered shade. For the server rollout, the first readiness check returned 503 because the CLI imported an older installed package. The service now loads its updated backend; readiness, the authenticated route's 401 for anonymous input and a read-only workshop snapshot passed.

## Aquarium

At the glass, the D-pad, shoulders or touch select a specimen. A small marker tracks the selected swimmer. The card shows its size, catch site, current location and the move available. Confirm once to add or return it. Releasing a local catch into the wild asks for confirmation.

![Selected glassfin on Odin, with a direct return to profile inventory](odin-aquarium.jpg)

Ship Home build `5aa3ec9167f38b2c` was installed on Odin 2 and Flip 2. On Odin, the installed Vulkan mobile build ran a scripted controller and touch walkthrough with an SDK avatar and a separate save. It caught fish at two piers, kept and displayed them, selected a swimmer by touch, reopened the same collection after a profile switch and cancelled a release. With simulated account inventory, it tested adding and returning the same fish, an accidental double press, a lost placement reply, focus on a later inventory page and a retry after a failed read. Signing out cleared cached account fish. The screenshot is from that walkthrough.

Two isolated HTTP/PostgreSQL tests exercised the server routes, including repeated placement and return, listing and transfer of the original instance, and refusal of changes by its former owner. The production service and personal collections were unchanged in this pass.

## Wall art and free placement

The existing decoration mode now follows the surface under the crosshair on either deck. Furniture can overlap, rotate on that surface, or move away from it with the triggers. Choose **Picture frame** or **Poster** to browse local storage or a mounted card. The profile keeps a copy when the player confirms placement.

![A player-selected image in a walnut and brass frame aboard Ship Home on Odin 2](odin-wall-art.jpg)

Build `b9a2c0f2eecf866e` was installed on Odin 2 and Flip 2. On Odin, a scripted controller walkthrough in a separate save opened the [file picker](odin-picture-picker.jpg), selected a JPEG, previewed it on the wall, confirmed placement, deleted the source and reopened the layout. It also moved and rotated the frame, undid the change, checked isolation between profiles and placed an unframed portrait below deck. Additional image checks covered WebP and the EXIF orientation of a phone JPEG.

## Local atlas to touchdown

Ship Home build `202bb930d086e723` was installed on Odin 2 and Flip 2. On Odin 2, the installed Vulkan mobile build flew from Lantern Station to Echo Orchard with scripted gamepad button and axis events in a separate save. The pilot selected the departure station first, highlighted the island, then confirmed the new course. The left navigation instrument showed the island before takeoff. In flight, backing out of a preview preserved that destination. Holding the map zoom trigger across the transition did not engage thrust. Releasing and pressing it again accelerated the ship in cruise. The pilot confirmed the automatic approach and touched down at Echo Orchard.

[Local atlas with Echo Orchard selected](odin-orchard-atlas.jpg) · [Cockpit approaching Echo Orchard in cruise](odin-orchard-flight.jpg)

Local headless checks also passed for the avionics circuit, regional geography, helm input and flight. The avionics circuit exercised remote arrival targets, clearing a course and interregional jumps. The device walkthrough covered the local island route.

## Field Atlas journal

The ship computer opens Field atlas on its own page. Survey notes guide a new player to Dr. Neri at Lantern Biostation. Each documented species shows the length and catch site of the recorded specimen, its field note and the reference scale impression from the biostation microscope. Opening and browsing the journal preserves the helm target. Track explicitly selects a destination. Back restores the Field atlas row on the computer. Reopening the journal restores the selected record.

[First visit on Odin 2](odin-field-atlas-empty.jpg) · [Documented copper loach on Odin 2](odin-field-atlas-specimen.jpg)

Build `31efe1dd82e61dbf` was installed on Odin 2 and Flip 2. The Odin walkthrough used scripted joypad events on the Vulkan mobile renderer and separate local profiles. It opened the empty journal at the computer, tracked the biostation, accepted the survey in the biologist’s dialogue and documented two supplied catches. After reloading the profile, the walkthrough read the copper loach entry, tracked its catch site, reopened the same entry and checked that a different profile showed an empty journal. This device run positioned the character at the stations and supplied the fish. The separate headless expedition test covered the pier catch and return to the biologist, refused-save rollback, the aquarium plate and persistence.
