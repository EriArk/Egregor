# Ship Home — development preview

## First day at Threshold

The development build starts at the portal. Register at reception, visit
the clinic and return for a temporary pass. Keep the hull number on your
documents handy. The shipyard still owns the training ship until you sign
after the practice flight. The council map lets you restore a walking route
and check the public ferry before you have a ship. Rest stops and magic
are optional. After commissioning, you can put off the first radio message.

Build 81 starts a new pre-release campaign. Your sign-in and settings are preserved.

## Seeker’s notebook

Open **Start** or **P**. Press a shoulder button or a square bracket immediately
to move between Start, Inventory, Journal, Field link and Encyclopedia. Triggers
or comma and period change filters within a page. Press **I** on foot to reach
Inventory directly, or **U** for field rations. Standalone supports remapping.

Select an item to see its actions. Equip tools, eat a packed meal or use the
appropriate ship station. On board, move supported items into cargo and take
them back from the ship computer. Account stock is counted once. Only supported
local items have a discard action, with confirmation. The hold, manifests,
aquarium and installed upgrades stay separate.
[Notebook and shop captures](../../docs/evidence/2026-12-18-notebook-shops/README.md).

### Job journal

Choose **Start → Journal**. On the station board, **Open journal** takes you to
the accepted orbital job or ongoing survey. **Back** returns to the same board
card or notebook tab. The triggers or comma and period switch between Active,
For later and History.
Left and right or the mouse wheel change assignments. Up and down select actions.
Each tab remembers its page until you close the journal.

**Track** pins one next step to the HUD for this pilot. **Untrack** leaves the
job and course intact. **Route** previews
the next destination. **Plot course** changes the route without engaging autopilot.
Completed objectives follow the individual proofs even when performed out of order.
The history uses saved receipts and outcomes, so its coverage depends on each provider.

**For later** keeps declined encounters, set-aside letters, research requests,
unfinished survey coverage and decoded calls. Temporary work can rotate out.
Use **Resume** for a saved request or **Accept** for a signal. **History**
lets you reread letters and replay completed personal stories. The first
outcome stays on record. [Screens and controls](../../docs/evidence/2026-12-19-port-journal/README.md).

**Abandon** explains the consequences and defaults to keeping the job. It is
available for local freight before pickup, orbital work before the first proof
and unfiled surveys. Deliver loaded cargo and passengers safely. Shared bookings
stay under dispatch control. [Navigation and captures](../../docs/evidence/2026-12-18-job-journal/README.md).

## Seeker's library

Choose **Start → Encyclopedia → Library**. Browse the bestiary, herbarium,
minerals, field signs, atlas, peoples, technology and illustrated guides.
Choose **Guides** to see the illustration for the current article. Back returns
to the shelves and then to the article, keeping the original search and history.
Use the triggers to change sections within the notebook, or the shoulders
to change notebook tabs. **Field link** stays available for communication.
[Screens and controls](../../docs/evidence/2026-12-18-encyclopedia/README.md).

For the standalone edition, see [PC controls and activities](../egregore-linux/README.md#activities-on-pc). The OctoFox shell uses its own keyboard defaults. Both builds support mouse actions in the galley, at the pier, on the flower patch and at ore veins.

## Cradle of Worlds

Open the regional atlas to locate the Cradle of Worlds. Its luminous core and belt of fragments lie along the actual bearing from your cockpit. Stars beyond the Egregore are visible between the currents during flight and transit. The atlas omits this background and contains no stellar destinations. The nearby clusters have distinct colours, and flying through a local cloud changes the light on the ship.

Six soft currents flow from the Source through the cluster. An individual crest takes about 17 to 28 seconds to pass at zero throttle. The light in the cockpit follows that same rhythm. [Hold a steady heading in cruise](../../docs/evidence/egregore-cradle/passage.mp4) and close strands slip past the canopy while the distant core and its broken belt barely shift. When your ship crosses a current, its moving light catches the hull and cockpit trim. **Nearby field fibres** switches off the currents and their light together, leaving the core in view. **Field brightness** affects both.

**Lighting → Basic** simplifies the filaments and dust. **Particles** adjusts the density of distant stars, drift particles, dust and spray. The boarding scene follows the current render scale. See [cockpit and map captures](../../docs/evidence/egregore-cradle/README.md).

## Scenery and local lighting

Island weather follows the habitat seed and world clock. Clouds move above the coast, cast shadows and obscure the shore during descent. Wind bends leafy crowns and grass, and rain changes visibility and the sheen of wet rock and water. The dry steppe and caldera stay dry. Local weather has no effect on controls or landing clearance.

**Lighting** sets the cost of the cloud layer. Basic takes a single sample. Standard and Full integrate up to four and eight samples, with shafts under tree crowns and reflections of up to three and six nearby lamps respectively. See the [weather test](tests/island_weather.gd) and [comparison captures](../../docs/evidence/2026-12-17-egregore-weather/README.md).

**Settings → Graphics → Advanced → Scenery distance** adjusts where the coast, groves and towns switch detail. Near, Normal and Far use the same island, paths and landing pads. Close to the ground the game uses the original surface. Farther up it keeps the roofs and lit windows while dropping trim and simplifying the forest in patches. Workers on distant streets can skip drawing their animated models. Their shifts and deliveries keep the same world clock.

Island light follows the local day. The coast, foliage and seawater share its direction and colour. Street lamps and windows brighten towards dusk. In open space the direction of the Cradle lights the hull, rock faces and wreckage. The pilot's dimmer still controls the cockpit.

The [scenery test](tests/scenery_lod.gd) exercises all three distances, five island clocks and a courier crossing a bridge. The [capture report](../../docs/evidence/2026-12-17-egregore-light/README.md) records PC geometry counts and pending handheld checks.

## Region travel

The drive normally charges for three seconds. Cancel during charging to keep your fuel. Once the ship enters the passage, the navigation panel shows progress toward the next region. Each jump costs fuel once at ignition. The [passage](../../docs/evidence/egregore-cradle/shift.mp4) takes at least four seconds. If the destination needs more time, the flow continues. The panel shows “Mapping landmarks” for scenery, “Scanning traffic” for incoming contacts or “Stabilising exit” while the field finishes. “Emerging” means the new region is in view. The helm unlocks once the passage clears.

In development builds the atlas keeps the terrain, water and landmarks of every island from the start. A jump prepares the exit area. The pilot's course brings detailed districts into memory within 3 km or four seconds before crossing that boundary. A ferry passenger or deployed fighter has a separate viewpoint. The carrier keeps its own surroundings. A saved berth, transfer or sudden arrival within 550 m finishes the local build before use. The home station, orchard, lab and Bazaar stay available. [Boarding measurements](../../docs/evidence/2026-12-17-boarding/README.md)

After eight seconds beyond 4.7 km from all active viewpoints, the game can retire a district independently of its region. A quick turn keeps the same residents. The [approach test](tests/region_approach.gd) covers the harbour, pastures, station, fighter and ferry. [Measurements and screenshots](../../docs/evidence/2026-12-17-region-approach/README.md)

On a first visit, workers prepare the field and island vegetation. The scene thread handles one ready construction step or one hidden contact per frame. The ship changes regions at 56% progress under full cover. The aperture starts opening at 60%. For a quick return, outlying regions stay warm for eight seconds after the ship and pilot leave. The game then frees distant buildings, residents, vegetation and field meshes in small batches. The hub, atlas and mission anchors persist. [Return tests and memory measurements](../../docs/evidence/2026-12-17-region-returns/README.md) [Timing and cockpit views](../../docs/evidence/2026-12-17-region-passage/README.md)

The [region streaming test](tests/region_stream.gd) covers a delayed exit, a return trip, a saved berth and a visit without the ship. Pass `-- autopilot` for a two-leg route or `-- close` to shut down with a pending island survey. The [avionics circuit](tests/avionics.gd) exercises the round trip with a service stop.

## Field link

For player groups and shared flights open [Field link](../../docs/evidence/2026-12-17-field-link/README.md) from Start. **Invites → Crew** shows the current watch. **Routes** previews ports and shared chat stops. Plotting a course and starting autopilot are separate actions.

## Clan construction

The [ship dashboard](../../docs/evidence/2026-12-17-ship-shopping/README.md) opens live systems, passenger capacity and the freight pallet. Select **Clan Bazaar** to preview the route, then engage autopilot. Once there, open **Members** for roles and **Territory** for the four bridge directions. Only owners can change permissions.

Use **Ship computer → Clan → Engage autopilot** on your own ship. Finish the current flight manoeuvre first. Cancel during the countdown to stay on board. The computer saves the ship before opening the private world. A captain without a clan can create one or enter an invitation code. On a connection failure choose Retry or Return to ship.

The island and orbital station share membership, territory, building, staff, research and storage rules. In the grounds press **Start**, **Tab** or **Esc** to open the clan menu. Open **Crew & projects** to see workers, production and capacity. **Clan storage** shows the inputs and yield before a transfer. Choose **Return to ship** to resume at the same computer with the previous navigation target. The private world has its own camera, collision space and peer session inside Egregore. The ship stays in memory and the existing SDK account remains connected.

In Build, place a Two-storey lodge on a clear 12 × 10 plot. Use RT or H to switch between outside, ground floor and upper floor. The building opens to show the selected room. Leave the editor to walk upstairs or use the platform at the side of the room. Move or rotate a building to take its furnishings with it. Remove the furniture before demolishing the building.

See the [environment art plan](ART_DIRECTION_RU.md) for the next areas to revisit.

## Island confederation

At Bazaar Island, land on A. The dispatcher by the tower opens the Trade directory. B serves freight and C opens local services, including ship recall for ferry passengers. The local shuttle is visual traffic. Talking to the attendant opens the existing pier transfer. Visiting captains can read trade links and recall their own ship from the depot.

The local director runs district shifts using unreserved imports. The trade directory distinguishes potential partners from posted jobs and plots an in-sector course. Product names still use the original three freight classes. Shared accounts retain the server's ledger. Exporting a fresh regional seed sets the new initial population and market rates for a new server universe.

The checked-in plans for named islands are permanent. Edit them deliberately in `data/island-settlements-v1.json`. The catalog command in `tools/bake_islands.gd` copies those plans and rebuilds only the frontier outposts. Use an absolute output path and compare before replacing the catalog. The separate offline batch command still generates terrain candidates. Run `tests/confederation.gd` and `tests/island_settlements.gd` with the prepared game assets to exercise both kinds of port.

## Bazaar Island and station shops

The [shop counter and basket](../../docs/evidence/2026-12-18-pockets-shop/README.md) show a checkmark on items in the order and the remaining balance above **Buy**. Open the basket to edit quantities.

At port clothing counters, select a set or a single item. Change categories with the triggers or comma and period. Rotate the temporary pilot with shoulders or the turn buttons. Browsing preserves your outfit. Without a pilot rig the shop uses the garment illustration.

Select **Basket** above the preview, press **Tab** or use the indicated gamepad button to review the order. You can remove items, change quantities for repeatable goods or clear the basket. Use **Buy** or **C** and confirm the total in game. Official clothing shops, ship blueprint offers and the Bazaar promenade shops use this flow. Each unit has its own receipt.

On the public island, [player stalls and rentals](../../docs/evidence/2026-12-18-player-stalls/README.md) use the same light storefront. The rental map and its terms share one sheet. The shop, keeper selection and My listings use two matching panels. Standalone players can review multiple listings from one stall in a basket. The integrated shell keeps its own per-item checkout. Use **My listings** to edit or withdraw an active listing.

Land at **Bazaar Island** in Lantern Reach. No station permit is needed. In both [standalone Egregore](../egregore-linux/README.md#bazaar-island) and Ship Home walk from pad A to the market along the lanterns. Visit the stalls, tailor, festival games, exchange and wheel on foot. Clan spaces are private and reachable only through the ship computer.

Use **Local services → Clothing shop** at any port for complete outfits and individual items. Purchases need an online account and confirmation of the quoted price in Sparks. Change into owned clothing at the ship wardrobe.

For integrated development builds and standalone desktop packaging, place a Crates checkout next to the OS checkout or set `OCTOFOX_CRATES_SOURCE` to its path. The builder exports the pinned source revision without touching that working tree. The game stages the common plaza and clan scripts under `market/plaza` and the promenade under `market/boardwalk`. To reuse a bundle on another machine, create a fresh folder with the following command. The installer checks its `SOURCE` revision and required scripts.

```sh
python3 bundle_bazaar.py --crates /path/to/Crates --output /tmp/octofox-market
export OCTOFOX_BAZAAR_BUNDLE=/tmp/octofox-market
```

Standalone packaging requires one of the two sources. A reduced OS development build without either still supports station shops but omits the promenade and private destination. Players with a complete build do not need a separate Crates install.

[Upper deck and plaza captures](../../docs/evidence/2026-12-15-coach/README.md)

## Pilot training

Open **Pause → Training** with Start or P. Move between cards with the
D-pad or arrows, switch tabs with the shoulders or at the ends of a row,
or click a tab and an activity. Each card starts its lesson directly.
The simulator runs separately from your captain's actual contracts.

Choose **Flight → First voyage** for a guided trip. Find the computer,
take a job in port, check the atlas and fuel, practise flying and docking,
then land on an island and use the lift. Scan a specimen and bring a sample
back to Cargo to check its recipe. Previewing a recipe costs nothing.
With a free pallet you can choose **Survey without cargo** during booking.
The debrief offers another job, island research, flight school, the
encyclopedia, or a return to play.

**Stop training** keeps the voyage checkpoint for this pilot. Lesson badges
and personal records remain local. An updated account host can also sync the
voyage choice and step. Automatic invitations are off by default pending
[acceptance](../../docs/EGREGORE_FIRST_VOYAGE_RU.md).

### Encyclopedia

Choose **Pause → Encyclopedia** or open it from **Training**. Use the
shoulders to change chapters, up and down to select a topic, and right
to follow the related entry. On a keyboard, use the arrows, Tab for a
related entry and Ctrl+F for search. Search covers English text and
Russian keywords. The gamepad search button opens the on-screen keyboard.

Each of the 91 entries links to a lesson, a drill or one of 47 short
tasks. Reading alone never awards credit. Check the action label before
starting. **Live practice** follows your current game, including its costs.
**Simulator** pauses live play locally. Parkour uses a separate practice
suit and the academy uses its own ship.

### Flight academy

Open **Training → Academy** or start an exercise from the **Flight academy**
chapter in the encyclopedia. The practice ship uses your flight bindings
and steering mode. The local atlas shows three regions of the real route
graph. Practise two jumps, cruise and docking, power distribution, a
pod rescue and tracking a hologram. Start with the rings for basic controls.

**Qualification flight** runs all six exercises in order. Backspace or
the scope button (default R3) repeats just the current leg. P or Start
returns to the list and ends the attempt. Completing an exercise saves
a local training tick. The ship, tickets, credits and inventory are never
spent or awarded here. [Screens and checks](../../docs/evidence/2026-12-16-flight-academy/README.md).

### First pickups and rescue

Look for **Collect** at a reachable salvage site. The first receipt for an
item explains where it went and how to use it. Later ones only show the
item, quantity and destination. A new pilot gets independent explanations.
When leaving a wreck, follow the next exit, including changes of level.
At a station, a tracked orbital job can light a path to the boarding lift
if you have not already selected a different destination.

### Flight

- **Moving around** covers the camera, movement and jumping.
- **Finding your way** visits the ship computer and cockpit via Stations or on foot.
- **Cockpit instruments** uses the locator and the actual power distributor.
- **First takeoff** covers launch, steering, thrust and braking.
- **Fly to a landing pad** uses Set course inside the current cluster.
- **Between regions** uses Plot route to reach a station in another cluster.
- **Field scanner** covers disembarking, selecting equipment, focusing and scanning.

Live training runs in the current world. Fuel, equipment settings, discoveries and
landings are real. Stopping the hints leaves the ship and its autopilot as
they are. To take manual control, brake or disengage autopilot at the helm.
Station approaches require clearance within 850 m. Islands have open pads.
A landing counts only when the ship reaches the chosen berth.

[Flight school captures and checks](../../docs/evidence/2026-12-14-pilot-training/)

### Work & field

- **First contract** guides you from the cockpit to port services and the
  mission board. Review the route and fee before you reserve a shipment.
  A load accepted directly at its supplier also counts.
- **Deliver cargo** follows your existing shipment. Pick it up at the
  supplier and choose **Unload freight** on landing or visit the receiving
  port’s freight exchange. The lesson
  finishes when the handover succeeds. If your pallet is empty, the guide
  starts at the board.
- **Fishing** walks through casting, waiting for a bite, setting the hook,
  line tension and keeping the catch. Released fish do not count.
- **Mining** points to an available seam. Time three cuts to save a sample.
- **Process a sample** uses the refinery to turn ore or a plant into a
  cartridge. **Fabricate an item** uses a blueprint at the fabricator.
  Both require a connected inventory and spend materials after confirmation.
  Once the job is accepted, you can leave and do something else.
- **Collect an order** guides you to Ready on the machine with a finished
  item. Collection counts when the inventory service confirms the transfer.

Stopping a lesson leaves the contract, cargo or order in place.
[Work & field captures and checks](../../docs/evidence/2026-12-15-field-training/)

### Operations

The third tab uses the same pilot profile. Launch each lesson separately.
The guide follows the current controls and the actual state of the ship.

- **Ship systems** leads to Engineering. Highlight the power rows, inspect the
  circuit breakers and back out without switching anything off.
- **Field repairs** points to the weakest module below 75% integrity.
  Visit its panel and keep the repair tool engaged for two seconds.
  A successful local patch restores the module to 75%. For a full repair
  use a station or an external service point. If no module needs a patch,
  the reactor offers **Test tool** during the lesson. This exercises the
  same hold and release controls without changing integrity or using supplies.
- **Spacewalk** starts in clear space at a stop with cruise and autopilot
  off. Choose a pressure suit, move at least four metres away and return
  via the hatch or tether. Closing the locker does not complete the lesson.
- **Surface buggy** uses a free drive on an island. Deploy from the hangar,
  drive two metres, then stow near the pad or recover from farther away.
  Finish active survey work before starting free practice.
- **Kite flight** sends you to the scout cradle. Apply thrust for a short
  flight, recall the craft and wait until it returns to the bay.
- **Wand practice** uses the gear wheel or tool keys on an island. Change
  shape, aim at open ground, charge to at least 50% and release. A successful
  cast costs mana. No target or combat encounter is required.
- **Suit & recovery** covers a short jet burst, cutting thrust to land,
  resting in the cabin bunk to recover health and mana, and standing up.

[Operations captures and checks](../../docs/evidence/2026-12-15-operations/)

### Parkour

Practice sprinting into a slide, bullet jumping into an air dash, vaulting,
climbing, leaping from a ledge and transferring between walls. Try the free
course or link all six drills in a timed run. Falling resets the current
drill while the clock keeps running. Retry with D-pad up or Backspace.
Use Start or Escape to return to the list. A live lesson can stay active
while you practice here.

### Missions

Find the local board, inspect a job and consult the log. Take a spacewalk
assignment through to payment, survey and file an island chart, report
a fish, observe a reedhare, join a research expedition or cook a meal.
The guide follows the real assignment. Stopping guidance leaves your job
in place.

[Encyclopedia, missions and simulator screenshots](../../docs/evidence/2026-12-16-academy/README.md)

**Graphics.** Use **Pause → Game settings → Graphics** aboard the integrated
ship. Standalone Egregore has the same controls under **Settings → Graphics**
before sign-in and **Pause → Game settings** aboard. Check **Advanced**, then
use L1 / R1, Q / E or the tabs to reach **Image** and **World**. Unchecking
keeps manual values. **Recommended** restores the local device defaults.
Desktop builds add Ultra. On supported Forward+ desktops, World also offers
screen-space reflections and ambient occlusion.

The engine detects the Linux board model at startup. Flip 2 selects Low
(local shadows, no MSAA, automatic scale starting at 75%, Mailbox sync). Odin 2 selects
Medium (2× MSAA, 100%, local and outdoor sun shadows). Odin 3 selects High
(4× MSAA and glow, provisional until measured). Unknown Armada hardware
starts on Medium. A saved display.cfg takes precedence. The quality level
does not impose a frame cap. The separate frame limiter uses the existing
local pilot settings. Adaptive resolution targets 30 fps on Flip and 60 on
Odin. Auto can reach native scale in light scenes. A manual percentage
sets the upper bound. The interface always draws at window resolution.

[Graphics evidence and test method](../../docs/evidence/2026-12-15-graphics/)

**Boarding and deck lighting.** During the arrival screen the game prepares
the three flower beds and reuses their meshes across harvests. Vulkan builds
also draw a temporary camera view with the SDK wildlife materials, then
restore the original camera, atmosphere and resolution before connecting
the pilot. This preview has no inventory, rewards or saved progress.
The closed lift blocks the service lights above it. Floor contacts follow
furniture rearrangements. The lower deck reflects the two strip lamps on
the brushed plates without requiring screen-space reflections.

[Shore timings and deck captures](../../docs/evidence/2026-12-15-shore/)

**Light and atmosphere.** In **Pause → Game settings → Graphics** enable
**Advanced**, then open **Image → Lighting**. Basic keeps the diffuse lights.
Standard adds sunlight filtered by silhouettes, local beams, coloured spill on
the deck and sky reflections on open water. Full adds finer highlights and
crossing ripples. The pilot dimmer fades the shafts when you sit down.
**World → Particles** controls dust, marsh vapour, spray and distant stars.
Reduced removes cabin dust. The separate Forward+ reflection setting controls
reflections of visible geometry. Local lamp and sky reflections also work on Mobile.

[Lighting captures and handheld timings](../../docs/evidence/2026-12-15-atmosphere/)

**Surface finishes.** The same Lighting control changes timber, plate edges,
glazing and wet shores. The grain follows each board. Light from the tank
travels across the runner while its fixture is on. Seven side panes share one
mesh. The windscreen stays clear of these reflections. Full adds fine fibres,
a second band of reflected light and smaller flecks in the rock.

The coastal mesh stores the signed radial distance from the generated beach
in its first UV channel. Sand, stone and water film use the same shoreline
and sea level as the water mesh. Clipped tunnel entrances use an unmarked UV
and stay clear. The stone tile is generated once per coast and shared across
islands. The landing apron, walking surface and collision mesh are unchanged.

Automatic resolution starts a new measurement on switching cameras or
crossing the hatch. The meter waits for a full sample in the new view.
[Material captures, lift runs and camera transitions](../../docs/evidence/2026-12-15-surfaces/).

**Separate Linux game.** See [Egregore](../egregore-linux/README.md) for
fullscreen launch, Fluxer sign-in and the pilot editor. Both clients use
this ship project and the same avatar SDK. The fitting station opens the
current outfit in a category grid. Use **My looks** for presets. Editing
facial features belongs to the profile or the separate game's title screen.

**Radio scanner.** With sensors powered, use the right half of the central desk behind the pilot or choose **Ship stations → Signals**.
Press **Scan 360°** between the dials. A pulse crosses the scope, then arrows
show rough bearings. Gold indicates a call. Blue indicates local traffic,
including stations, ships, creatures and beacons.

Follow the arrow with the left stick horizontally (frequency) and right stick
vertically (elevation). Use the D-pad for small steps. Arrow keys, Shift for
fine steps, dragging the dials, scrolling over them and two-finger input
are supported. A nearby signal becomes a drifting dot. Keep it in the small
centre ring for 2.4 seconds to open the filters. If it slips out, the hold
starts again. Scan again to find transmitters that arrived after the pulse.
[Scanner and stored calls](../../docs/evidence/2026-12-19-signal-sweep/README.md).

**Signal filters.** Choose Left, Linear or Right until the amber trace
responds. Move the left stick sideways to adjust frequency and the right
stick sideways to adjust angle. Match the spacing of the blue wave first,
then line up the peaks. For small adjustments use the D-pad. On a keyboard
use left/right and up/down, with Shift for fine steps. You can also drag or
scroll either dial, or use two fingers on a touchscreen.

Both meters must reach 80% to start the download automatically. Higher accuracy
speeds it up. Even a perfect filter match does not unlock a quest. Follow the
separate **Downloading** meter to 100%.
Once a call starts downloading, **Back** leaves the desk. One transmission
can continue in the background across broadcast cycles. The ship saves the
current link and dial settings with the campaign. Changing region, jumping,
switching off the sensors or dropping below 80% pauses reception without
erasing data. Return to the source region or tune the filters again. To free
the receiver early, choose **Stop download**, then confirm. **Retry save**
keeps the completed buffer if the write fails.

Short calls take three minutes at full speed and never drift. Larger calls
use the existing mission fee to select a longer, slowly drifting signal.
Watch the two-sided light on the desk. Amber indicates drift and red means
reception needs attention. [Video, sounds and timing](../../docs/evidence/2026-12-19-radio-link/README.md).
Ordinary traffic still takes 2.4 seconds at full speed and offers **Set course**.

**Signal quests.** Only a complete download for the current signal can save
a call. At the desk, **Downloaded 100%** appears briefly before the offer opens.
Away from the desk, the message goes to **For later** without interrupting play.
Choose **Accept** or **Later**. Closing the offer also keeps it. Reopen it
using **For later** on the receiver or **Start → Journal → For later**.
Shoulders or bracket keys browse messages. Either screen can accept the
same job once. Choose **Track** on its active journal page to follow it.
Accepting leaves your current course and tracker alone.

A distress beacon, a private appeal, an echo or an anomaly can reach you
within 2,600 m of its source, incident or receiving port. A hailed ship can
relay it within 850 m. Each sector has a five-minute cycle with four
minutes to establish a link in simulation time. Downloaded calls remain available
after the broadcast ends and across region changes. These calls have separate objectives and receipts. They share
the existing single active spacewalk assignment and station payout system.
[See the scanner and four calls](../../docs/evidence/2026-12-18-signal-quests/README.md).

**Shared regions.** Start → Game settings → World switches between Public,
Friends and Solo. Up to four pilots can see each other in flight and meet on
foot at the same berth. [Session details and deployment](../../sdk/WORLD_SESSIONS.md).

**On foot, 13 December 2026.** The right side of the visor shows shield,
health and armour above, mana and energy below. Each gauge uses the current
suit capacity. A short trail marks damage. The lower gauges yield to activity
overlays, while the centre of the screen stays clear for aiming and interactions.
Select equipment from the bottom row. The left corner shows the local shortcut. The gauges redraw on changes and during the damage animation.

**Station panels, 13 December 2026.** Ship Home and Bazaar share the SDK's
`deck_ui.gd` frames, `panel_symbols.gd` vector art and `interaction_cue.gd` input
badges. On foot, use the west face button or F at a station. The station
shows its own commands. On the ship, east confirms and south backs out.
Fishing, mining and botany use the live bindings. A controller layout change
updates the legend without changing the pilot's controls.

**Handheld entry, 15 November 2026:** Software 48 adds the upper saucer button
on both Odin and Flip, retaining their current Bazaar shell. Enter directly from
that icon; Apps remains an alternative. [Device checks](../../docs/evidence/2026-11-15-ship-header/README.md).

The bow cockpit opens directly into a studio inside the 10.6 × 12.4 metre saucer.
Curved ceiling panels surround an illuminated orbital dial. Portholes light the dinette, and an inlaid runner crosses the timber deck. An enamel landscape of Echo Orchard hangs above the quilt. A berth is recessed into the aft liner between two illuminated display shelves.
Bent walnut surrounds the two retractable terminals. A narrow brass lip catches the light around each glass face. The same walnut and dark woven grille flank the sleeping alcove. A shielded wall lamp grazes the weave, a reading lamp lights the pillow, and the aquarium casts slow ripples on the deck.
Opposite the galley, a lounge chair and a curved-backed banquette share one movable
table by the aquarium. The galley stool sits below the breakfast ledge. A clear
central aisle connects the cockpit, lift and berth. The earlier warm interior shipped as preview `34aa5da8b7518ad3`.

### Music and sound

Open **Start → Game settings → Audio**. Left and right adjust the selected
channel. Music, ambience and effects sit under the master volume. A zero
setting mutes only the selected channel and each pilot has separate settings.
The panel shows the current title. Open Home or switch windows to suspend playback.

The score changes as you leave the cabin, fly in open space, cruise, approach
a landing site or face a threat. A warning introduces tension. Actual combat
takes priority for at least eight seconds after the last exchange. Interrupted
tracks resume from a local bookmark during the session. Long trips have quiet
intervals between pieces. The engines follow thrust and sound more distant
away from the pilot seat. Islands use their climate and local time of day.

The Ambience channel also carries directional sound. Turn beside the aquarium
or the workshop to locate the filter, the moving print head and the refinery.
Below deck, the two pumps follow the drive load. From the pilot seat you can
hear up to three nearby ships approach and recede. Headphones help on small
screens. [Listen to the stereo walkthrough](../../docs/evidence/2026-12-14-spatial-audio/README.md).

Solid partitions soften the high frequencies of nearby equipment. Lowering
the cabin lift opens a path through the floor. Footsteps have a short metallic
tail below deck. On the boarding lift, listen for the pressure release and the
clamps as the sound of the port or island replaces the cabin hum. These changes
use the existing Ambience and Effects controls.
[Listen to the trip to the pier](../../docs/evidence/2026-12-14-ship-acoustics/README.md).

Listen near the overhead supply or below deck at the return duct. Cooling
follows electrical load, drive RPM and workshop jobs. The switchboard clicks
on a change of power, and each cockpit display has its own short servo sound.
Sustained turns load the hull once. Braking can load it again. A shield
collapse crackles. A loose fitting on the side of a hull hit rattles less
often at higher integrity and stops after station service.

Ventilation, idle relays, hull strain and rattles follow **Ambience**.
Commands, panel motors, impacts and shield loss follow **Effects**.
[Listen to the onboard systems](../../docs/evidence/2026-12-14-ship-mechanics/README.md).

[Track credits and sound sources](assets/audio/SOURCES.md) ·
[Game recording and checks](../../docs/evidence/2026-12-14-ship-audio/README.md)

### Ship stations and approach

While walking inside, press **Select / M** or tap **Stations**. The chooser remembers the last station visited during this profile session. The bottom row goes to the service deck. Highlight a station for its purpose or current status. Finished jobs light up on the Fabricator and Refinery tiles. While the autopilot steers, the Stations button shows its destination and phase.

When docked, move up from the first row or down from the last to **Disembark**. Confirm to ride the lower boarding lift to the named stop. The usual walk to the lift still works. On the pier, stand on that lift and press the left face button or **F** to board. The interior lift takes you upstairs.

From the pilot seat, the glass shows the next step for the selected landing pad. Follow the offset and height cues. A station requires radio clearance, an island only needs a clear approach. **Enter** or the right face button starts or cancels automatic landing. Hold the bottom face button until the bar fills to leave the seat, or press **Esc**. Back inside a panel returns one level. [Screens and checks](../../docs/evidence/2026-12-13-ship-ux/README.md).

### Port instruments · in development after Daily 52

[Explore the port screens](../../docs/evidence/2026-12-18-port-instruments/README.md). Open **Ship stations → Signals** to scan or reopen a saved call. At a station, select a stop on the walking plan and choose **Guide me there**. The observatory and delegation desks show regional destinations. **Port stories** previews the next stop for each reply. **Service record** keeps career totals and the latest receipts.

The field office shows available transport and the samples requested by the lab. At camp the same panel shows the survey path. On **Linden interchange**, inspect a construction task or compare timetables before committing. Once the line opens, select a pier to see its activity.

### On-foot view and ship instruments · in development after Daily 52

Press **F2** while walking or hold **D-pad down**, point the stick at **View** and release the button. **Game settings → On-foot view** stores your choice locally per pilot. Third person is the default. Your selected item and chase distance survive the switch. The helm, vehicles, spacewalks and decoration mode keep their own cameras.

Check the scanner, Pulse and repair tool directly on their housings. The wand crystal follows the active spell. At a damaged unit, choose **Repair tool** and hold Use until the weld finishes. Releasing early interrupts the repair. Inside the ship the limit is 75%. For a complete repair use a spacewalk or station service.

Select a segment on the engineering panel to set the power level. The distributor keeps the total at six. On a garment blueprint, choose a missing metal to open the refinery. If another batch needs an empty cartridge, use its socket to open the casing blueprint. **Back** retraces the route to the sample and the garment. [Instrument gallery](../../docs/evidence/2026-12-18-machine-instruments/README.md).

### Engineering and workshop · 13 December 2026

Open Ship stations and choose **Engineering** or **Fuel system**. You can also walk up to either aft drive, the centre switchboard or the starboard manifold on the lower deck. Upstairs, open **Ship computer → Systems → Power distribution**. On foot, the left face button interacts with the station. Inside, use up/down to select a bus, left/right to transfer one of six units, then down from Emitters to reach the breakers. Choose a breaker twice to isolate it while docked. Back cancels a pending shutdown. The active pilot owns control, and automatic flight locks changes. At a station, the fuel manifold shows the tank level before and after the purchase. Press the right shoulder to buy the displayed amount of fuel. An empty wallet or a full tank disables the command.

**Reports → Captain’s wallet** labels the station budget separately from the pilot’s credits. An empty hold points to **Start → Inventory → Select an item → Move to cargo**. [Screens and checks](../../docs/evidence/2026-12-18-ship-controls/README.md).

The two impellers reflect the common drive and coast down when isolated. The bridge and both decks share module states and allocations. The two workstations read existing orders, including casing jobs at the fabricator and pigment jobs at the refinery. [Engineering checks and views](../../docs/evidence/2026-12-13-engine-room/README.md).

### Mining and metal cartridges

Land at **Table Isle** for bauxite or **Cinder Garden** for magnetite. Walk from the landing circle to the exposed vein and press **A** on the controller or **F** on the keyboard. Follow the cutter along the seam and pulse as it crosses each of the three rings. A miss leaves the current fracture available. Leaving the outcrop restores an unfinished cut. Each vein yields one sample per UTC day. Offline ore travels with the current ship profile.

Open **Refinery → Ore** next to the fabricator and select **Bauxite** for aluminium or **Magnetite** for steel. Ore syncs automatically to **Profile → Inventory → Mining**, where it can be traded. **Start refining** consumes one sample. After two hours, **Collect cartridge** adds one unit of the selected metal for existing outfit recipes or trade. If the workshop is unavailable, the ore stays on the ship.

From **Ore**, **Ready** or a metal cartridge in **Cargo**, choose **Aluminium recipes** or **Steel recipes**. The fabricator lists owned blueprints and parts that use that metal, including full-set recipes. It selects an affordable recipe when possible. A small line beneath a missing metal names its ore and a region where it can be mined. If the current region has a deposit, the hint points there. Review the material cost and confirm to print. **Back** returns to the source, and **All blueprints** clears the filter.

### Island flowers and pigment cartridges

Walk past the landing circle on Echo Orchard, Table Isle or Cinder Garden. Press **Interact / F** by the flower patch. Select a stem with left or right and pick the two open heads with visible pollen. Closed buds stay on the plant. Completing the pair saves a field sample to the current ship profile, including while offline. Each patch blooms again at midnight UTC.

| Island | Plant | Cartridge finish |
| --- | --- | --- |
| Echo Orchard | Sunbell | Saffron, matte |
| Table Isle | Tideflower | Sea glass, satin |
| Cinder Garden | Starbloom | Aurora violet, iridescent |

At the ship's **Refinery**, switch to **Plants** with the shoulder buttons. Harvested plants sync automatically to **Profile → Inventory → Resources**. The sample can be sold at the Bazaar or used to start a one-hour extraction. The timer keeps running after exit. **Collect cartridge** adds a tradable pigment cartridge to Profile Inventory. Choose **Try** beside the plant recipe or after collecting a selected pigment in **Ready** to open the fitting station with that swatch selected. A pigment in the ship computer’s **Cargo → Colours** has the same shortcut. Choose a garment and channel to preview it. **Insert cartridge** unlocks the colour and loads one application. **Apply** spends that charge on the selected piece. The server recognises a harvest by account, garden and UTC day, so retrying a transfer after a lost reply recovers the original inventory item. The field sample stays on the ship until the service confirms it.

### Field specimens aboard

On foot, hold the north face button (Y on Xbox, △ on PlayStation), point either stick at a tool and release. Return to the centre to cancel. Choose Hands to put the tool away. Tap north or Z to swap quickly. The corner icon shows what you are holding. Q/E cycle field tools. Hold D-pad down for the extended gear wheel. Hold the left trigger (right mouse button) for shoulder aim. Use the right trigger (G or left mouse button) for the selected item. Keep a nearby animal, flowering plant or ore deposit in the scanner reticle until the ring fills. Read the record in **Start → Encyclopedia → Library**. Each profile retains its own discoveries. The rod opens casting at a pier. A pulse can spook nearby wildlife.

Approach the shelf beside the sleeping alcove and use the interaction shown on the controller. Each press displays the next kind of flower or ore held locally or in inventory. The last choice clears the shelf. The shelf follows the selected harvest into inventory. Selling or processing that exact sample clears its display when inventory refreshes. Another sample of the same kind stays in cargo for later selection.

| Activity | Facility | Source of the displayed result |
| --- | --- | --- |
| Field scanner | Start → Encyclopedia → Library | Hold use on wildlife, tracks, flowers, ore, instruments or landmarks. Open the relevant entry to revisit the find. |
| Reedhare tracking | Bestiary, galley and fabricator | Scan paired prints to read their age and direction. The reedhare grazes at three feeding sites and bolts into reeds if startled. Follow its fresh prints and approach quietly. Scan the animal to report a sighting to Dr. Neri, or continue to catch it. A catch yields steak for the galley and one hide for Guild shoes. Offline catches sync once per profile and UTC day. |
| Fishing | Aquarium | Local livewell and confirmed profile fish, matched by specimen UUID |
| Botany and geology | Specimen shelf | The current home's plant and ore cargo, identified by SKU and harvest day |
| Orchard survey | Start → Journal | Accept at the Mission board under Research or talk to Dr. Neri. Keep both species and show each one at the lab. The lab microscope has two reference slides. |
| Botany and geology | Refinery | Cartridge recipes and jobs |

Ship Home registers a result provider with `facilities.register(activity, result_type, facility, owned_results)`. On inspection or refresh, `facilities.results(facility)` reads from the current profile and attaches the activity and type to each result. Providers supply a stable ID and the fields their facility needs. Aquarium placement uses its existing fish actions. The shelf stores an optional display reference in the existing home save. Older homes open with an empty shelf. Both facilities work with local finds offline.

The game trophy shelf registers a provider backed by the SDK trophy collection. Additional cases can use confirmed inventory or verified records. The fixture in `tests/facilities.gd` exercises that extension. Festival prizes, plant cultivation and online trading require their respective authoritative integrations.

### Shore fishing and the ship aquarium

Land at Echo Orchard or Table Isle, leave by the lower lift and follow the fishing pier sign from the landing circle. Press **Interact / F** at the end of the pier to take out the SDK rod.

| Action | Handheld | Keyboard |
| --- | --- | --- |
| Charge and release a cast | Hold and release RT | Hold and release LMB or Space |
| Set the hook when the float dips | LT | RMB or R |
| Reel and ease off | Squeeze or release RT | Hold or release LMB or Space |
| Angle the rod against a run | Left or right stick | Mouse or A / D |
| Keep or release the catch | A / Y | LMB / X |
| Put the rod away | B | Esc |

A short cast finds glassfins. Casting farther reaches copper loaches at Echo Orchard and ribbon rays at Table Isle. A running fish takes line. Sustained overload snaps it, and slack lets the hook slip. The model adapts the MIT-licensed [Tidewater fight](https://github.com/dgreenheck/tidewater/blob/4811ba48d795197de5621985f404e765c0b7c0ef/src/game/CatchMinigame.js).

The livewell holds 24 fish. At the cabin aquarium, select a fish with the D-pad, shoulders or on-screen arrows. Tap a swimmer or its portrait to select it. Choose **Observe** to follow a tank resident without panels. Back restores your previous view and selection. A marker follows the selected swimmer, and the card shows where the specimen is now. Confirm **Add to aquarium** or **Return** to move it in one press. Local catches return to the livewell and profile fish return to inventory. The display holds eight fish. **Release** asks for confirmation before releasing a livewell specimen. The ship saves its ID, species and shore with the current local profile. Length and colour follow the same ID.

Choosing **Keep** saves the specimen immediately. The ship automatically adds it to **Profile → Inventory → Fishing** when the profile is connected. The livewell keeps offline catches and retries interrupted deliveries with the same specimen ID. Aquarium fish stay on display until returned. The backend accepts up to 24 specimens per account per rolling 24 hours. Excess catches stay aboard for a later sync.

### Ship station references

Warframe’s Arsenal inspired the standing character preview, the outfit list and the
colour swatches. OctoFox uses its existing profile wardrobe, printed inventory and
pigment cartridges. Ordinary dyes retain the garment surface's authored metal response.
[Arsenal and frame selection](https://www.warframe.com/en/patch-notes/pc/37-0-0) ·
[Official colour picker screenshot](https://www-static.warframe.com/uploads/a370a469ad2348e9f83db978934e27ca.PNG) ·
[Artist guide to tint masks and materials](https://www.warframe.com/en/steamworkshop/texturing-guide) ·
[Voidshell materials](https://www.warframe.com/en/patch-notes/pc/31-5-0).

### Ship computer and refinery

Use the left half of the [central desk](../../docs/evidence/2026-12-18-flight-desk/README.md) behind the pilot or select **Ship computer** from Ship stations. The shoulders or **[ / ]** switch between Systems, Cargo, Market, Clan, Business and Reports.

- **Systems** shows hull, shields, fuel, reactor load and power distribution. Select a component to inspect its breaker. Select **Deck equipment** for passengers, freight and vehicles. At a station, **Service** shows the price to refuel, repair damage and restock ammunition. The cockpit, engineering panel and station all apply the same quote.
- **Salvage foundry** at a shipyard takes two hull plates from derelict caches. Cast one drive spare in 30 seconds and collect it at the same yard, or sell both plates for local credits to supply the next assembly shift. Open **Hull scrap** in cargo to find a yard.
- **Cargo** groups actual ship samples, livewell fish and available profile items. Use the triggers or **, / .** to filter. A sample opens its matching Refinery recipe. Back returns to Cargo.
- **Systems → Outfitting** places the six modules around the current hull. Select a module to see its effect, stock and salvage sources. Fitting uses a kit from your inventory first. If you have no kit, dock at a port and confirm a permanent fitting for this ship. The cruise economiser (180 cr) reduces cruise fuel use by 20%. The boost capacitor (220 cr) reduces boost energy from 36 to 27. The field scanner lens (90 cr) shortens a standard scan from 1.65 to 1.10 seconds. Track scans keep their original timing.
- The loop radiator (160 cr), drive inductor (190 cr) and shield regulator (240 cr) improve cooling, engine recharge and shield recharge respectively by 25%. The shield recovery delay still applies. All six fittings appear on the lower deck rack.
- At Lantern Station, Prism Anchorage and Cinder Anchorage, **Use parts** fits a module from the displayed recipe at no credit cost. Check the quantities in **Outfitting** and confirm once. The recipe lists each source. See the [screens and recipes](../../docs/evidence/egregore-shipyards/README.md).
- **Market** sells reusable blueprints. Focus a card for outputs, materials and duration. Confirm the Sparks price to buy. An owned plan opens its recipe in Fabricator. Back returns to the same catalogue selection.
- **Clan** opens the route to the private Bazaar. Choose **Engage autopilot** to depart.
- **Business** opens the desk for company orders, staff and deliveries.
- **Reports** holds the captain’s log, regional dispatch, wallet and fuel report. The separate receiver on the right handles radio calls.

At the refinery, the first batch of each output uses the original recipe. A concurrent batch of the same output also consumes an empty cartridge. Buy the reusable empty cartridge blueprint at the computer and print a shell from one unit of plastic in one hour. When Bazaar purchases are open, the supplies merchant also sells finished shells. Existing pending jobs keep their original timers and can be collected at the refinery.

In progress and Ready show the orders for the current machine across recipes. Each card shows the product, quantity and time until the next unit is ready. Navigate the grid with the D-pad, or use the pointer and page arrows. Collect item takes one finished item and refreshes the queue. Leaving either screen has no effect on the server timer.

### Using the fabricator and fitting booth

When you walk within reach of a station, a small bubble shows its action and button. Inside the station the lower-right legend follows the selected item, available actions and last input device. The fabricator, for example, offers collection when the selected print is ready.

From **Ship computer → Cargo → Contracts**, choose **View manifest** to check a sealed load. A clock marks a sample waiting for inventory sync. Choose a sample and use **Open in Refinery** or click the sample and cartridge diagram. A second input slot appears when starting another batch while the first one is still processing. It requires one empty cartridge. Back out of the confirmation to keep your materials.

Approach the fabricator and press **Interact** to open its catalogue. Up/down selects
a reusable set blueprint. Left/right selects a piece or **Full set**. The slots show how many cartridges
you have and how many you need. If a recipe in the main catalogue lacks metal, the
refinery shortcut opens the corresponding ore. Back returns to the selected piece.
On the Cartridges tab the recipes shortcut filters your owned plans by material.
You can also select a specific missing metal slot or an owned plan marked with an arrow under **Used in**. Plastic can be made into an empty cartridge with the shell blueprint.
See the [updated recipe screens](../../docs/evidence/2026-12-17-port-terminals/README.md) for examples.
See the [workshop screens](../../docs/evidence/2026-12-17-workbench/README.md). Confirming a set reserves all four recipes together. Each
piece keeps its own timer, and the longest timer gives the full-set completion time.
The shoulders or **[ / ]** switch between Craft, Cartridges, In progress and Ready.
In Ready, choose **Collect item** or **Collect all** for this station. After a lost reply,
reopening the station recovers the original order for the same account.
Buttons also support pointer selection. **Back / Esc** cancels a quote before leaving the screen.

On a connected shell the fabricator displays the profile's stored inventory lots
and the current server recipe. Select a piece to see its print time, then review and confirm the cartridges and duration to start. Materials are charged at start. The server records the deadline, including time spent offline. Return to the part and select **Collect part** to put the finished item in your profile inventory. Different parts and additional copies can print in parallel.
Listed lots are reserved for sale. An offline station shows a dash for unknown balances.
The layout draws
on the [Warframe Foundry](https://support.warframe.com/hc/en-us/articles/38385820873741-Foundry-and-Crafting-FAQ).
The garment plates are rendered from the ship's THREAD models.
[Fabricator screenshots](../../docs/evidence/2026-11-20-ship-fabricator/README.md).

At the circular fitting platform press **Interact / F**. Browse your current look, saved
outfits and the pieces you own from the Traveller, Mage and Merchant collections with the D-pad or **LB / RB**. The booth and profile wardrobe share garment ownership and finishes. Face, hair and body customization stay in the profile editor.
Turn the character with the right stick. Browsing previews an outfit behind the
pleated screens. **A** on a saved look equips it through the profile wardrobe.
**X** on a saved look, or **A** on the equipped look, opens its individual pieces.
Choose the slot and garment, then **Save and wear** to update that outfit. **B**
discards the preview. Saved looks require a shell with the Ship Looks capability.

**A** on a THREAD collection opens its printed pieces. **Y** also opens the colour
studio. Choose a piece and an authored material channel, then move through the swatch
grid to preview the finish. A check mark identifies an unlocked colour. Select **Insert cartridge** to move one matching cartridge from inventory into the
block and remember its shade. A filled dot marks a loaded socket. The charge
stays there when you leave. **Apply** spends it on the selected garment channel.
A subsequent recolour needs another cartridge, even for a remembered shade.
Previewing, cancelling and restoring the original finish are free. **B**
returns to the outfit you were browsing. The inventory and marketplace retain
each item's own finish. [Fitting station screenshots](../../docs/evidence/2026-11-20-ship-workshop/README.md#примерочная).

Stand on the illuminated floor lift and press **Interact / F** to descend through
the shaft. The smaller circular service room has walking space around the lift.
The same control takes the character back up. After landing, cross the service room to the amber platform marked **DOCK LIFT**. Press **Interact / F** to descend to Lantern Station or Echo Orchard. Walk back to that platform and press **Interact / F** on **Board ship** to return to the service deck. [Studio views](../../docs/evidence/2026-11-20-ship-studio/README.md).

### Flying the Egregore

Walk up behind the seat and press **Interact / F** to board. Once seated, use the launch prompt on the glass. The pilot sits forward and above the chair rails, with both feet on the pedals. The left hand follows the throttle and the right follows the stick. Use the mouse to look around from the seat. On Odin the face labels below are A east, B south, X north and Y west.

**Start → Game settings → Flight mode** or **D-pad right → Flight mode** changes the handling and cockpit together. Each local profile starts in **Assisted** and remembers its last choice on this device. **Landing assist** remains a separate preference.

* **Assisted** uses RS to steer. Let go of roll to level the wings while keeping your pitch. Approach speed eases down along the selected course, with automatic cruise exit near the pad. Follow the chevrons and use the highlighted action with the east button, Enter or touch. For a distant site or waypoint it engages the existing passage pilot. When a plotted jump is ready, the action starts charging. Press again to cancel. Take over from the passage pilot with the same button, a stick or the brake.
* **Simulation** keeps independent six-axis control. RS controls pitch and roll. Hold L1 for yaw. Manage cruise, approach speed and power manually. Read the heading tape, pitch ladder, scanner and power banks. The pad view shows the horizontal offset and descent rate. Optional autopilot remains available from the Atlas and Drive panel.

| In flight | Gamepad | Keyboard |
| --- | --- | --- |
| Strafe / lift | LS horizontal / vertical | Z/X and R/C |
| Pitch | RS vertical | W/S |
| Yaw | RS horizontal in Assisted, L1 + RS horizontal in Simulation | A/D |
| Roll | L1 + RS horizontal in Assisted, RS horizontal in Simulation | Q/E |
| Forward / reverse thrust | L2 / L1 + L2 | ] / [ throttle trim |
| Brake / boost | R1 / L3 | Tab / Systems panel |
| Fire / deploy hardpoints / change weapon | R2 / north / L1 + north | F while armed / Systems / G |
| Next target / actions / lock | Tap west (X or □) / hold west / L1 + west | Y / Contacts |
| Cruise / jump along plotted route | Select / L1 + Select | M / Shift + M |
| Open Contacts / Systems / Atlas / Power | D-pad left / right / up / down | Hold Y + arrow |
| Scope / pause | R3 / Start | V / P |
| Launch, request pad, land, abort landing | East | Enter |
| Level and stabilize / leave seat | Tap south / hold south for 0.6 s | Tab brakes / Esc stands |
| Panel selection / back | D-pad and A / B | Arrows and F / Esc |

The bridge instruments are mounted inside the cockpit. The left and right screens slide out of side cassettes on request. Tap the left display for contacts or the right display for power routing. The SYSTEMS tab remains on the same right-hand drawer. Use the D-pad shortcuts from the forward view. B steps back through a panel, and STOW closes it by touch. The brow carries speed, drive mode, selected destination and distance. During final approach it shows the outstanding landing condition. Fuel, shields, hull and power allocation are available in the systems drawer. The scope marks stations with diamonds, signals with dots, ships with rectangles and armed contacts with triangles. Stems show relative height and moving contacts carry a heading stroke. A selected vessel’s orbital track is also visible through the canopy.

Open the full-screen **Egregore atlas** with **D-pad up**, or tap **CHART** on the navigation terminal. The [overview](../../docs/evidence/egregore-cradle/README.md#секторы-и-места) shows 2,000 wild regions and 62 settled regions. Colour identifies the three coalitions. Thin borders divide their ten sectors along one edge. The proximity of the core and field lines increases the likelihood of fluctuations and rifts in wild regions. The current jump network serves Lantern Reach, Prism Shoal, Cinder Drift and Stillwater Fold.

Switch between **Map** and **Places** with Tab or the west face button. Browse coalition → sector → region → known place. Up/down moves the selection. Left/right folds or opens a branch. Tap a row to inspect its details. **Show on map** (M or the north face button) centres the view without changing course. Select a destination on the map to commit a new route. At ferry stops the card also shows the pier, vessel, destination and boarding or arrival time. Lantern Biostation has two services.

On a region outside the jump network choose **Region signals**. Tap a signal or use left/right, then **Inspect shape**. Drag or use the right stick to orbit. The wheel, pinch and triggers control zoom. **All signals** restores the local projection. Back returns to the same region on the atlas. The [long-range models](../../docs/evidence/egregore-cradle/README.md#дальние-сигналы) are enlarged estimates. Looking at an echo grants no landing clearance or discovery credit.

- Rotate with the right stick, WASD or a drag. Zoom with triggers, the wheel, pinch or +/−. The scale bar measures straight-line distance at the focus in multiples of one jump range.
- Point with the left stick and confirm, or tap a region to focus on it. **Overview** shows the whole field. **My ship** returns to your current region. L3 or Home switches between the two.
- Use LB/RB or [ and ] to browse the connected regions. Select **Explore cluster** to see local contacts. Left/right chooses a contact. Confirm to track it or plot a route. The cockpit shows the chosen destination even while moored. Back returns from the local chart to the regional view.

**Plot a point in space.** Open a cluster and move the left stick, or tap an empty part of the chart. Rotate with the right stick. The point moves on a horizontal plane relative to the camera. Left/right on the D-pad or the adjacent −/+ buttons change its height in 25 m steps. The preview shows coordinates relative to the cluster centre, distance and local cruise time. Use up/down and confirm to select **Set waypoint** or, once airborne, **Fly on autopilot**. Back discards a preview. Selecting a contact on the map returns to the contact actions.

A point can be up to 39 km from its cluster centre. The pilot follows the usual jump corridors, climbs above the region, crosses in cruise and stops at the point. On an obstruction it holds position and reports the problem. A free point grants no pad clearance. Select the port using **Set course** for the normal docking procedure. The forward display shows closing speed, a braking cue and the approach crosshair with pad offset, relative height and vertical speed.

Taking the helm leaves the mark in place. Resume with **Systems → Drive checklist → Fly on autopilot** or revisit the marked cluster and select **Clear waypoint**. With a compatible dispatch server the account can resume the last reported course on a second client. [Flight captures and checks](../../docs/evidence/2026-12-13-waypoints/README.md).

Lantern Reach, Prism Shoal, Cinder Drift and Stillwater Fold share the Lantern sector near the outer edge. The map uses a schematic scale for cluster positions and the flight coordinates in metres inside each cluster. Islands show their shoreline and terrain as you zoom in. Only clusters within drive range are linked. From Lantern, Cinder requires a stop in Prism. Each leg costs 22 fuel and needs a separate charge. The atlas shows the next cluster, the leg cost and the fuel for the remaining route. Clear the local mass shadow, stow hardpoints, align with the course diamond and charge the drive. After the final jump the selected arrival waypoint appears on the glass.

Within a cluster, islands are separated by kilometres of cruise. Echo Orchard to Table Isle is about 27 km, just under three minutes at full cruise before braking. Range and full-cruise ETA appear on the chart and the forward navigation readout. All ten islands have open pads. Visit Reedwater Delta for tideflowers, Meridian Rift for bauxite and Kiln Caldera for magnetite. Crown Isle, Twin Spurs, Glass Atoll and Ember Isle can also be visited on foot.

Each region has two enclosed stations. At Wayfarer House, cross the airlock and the telescope hall to the plotting table. At Cinder Exchange, pass the freight racks to reach the assay bench. Press **Interact / F** at the desk to track Glass Atoll or Kiln Caldera in the cockpit. Both local runs take about 42 seconds at full cruise before braking.

Select a station, close to 850 m and press A for clearance. With the pad selected, approach within 80 m horizontally and from 2 m below to 120 m above the pad. Press A again to line up and descend. Islands use the same approach envelope and require no clearance. Press A during descent to cancel at your current position. For a manual final approach turn off **Landing assist** in Systems, stow weapons, exit cruise, align over the pad within 8 m, level off and slow to 2.5 m/s or less before pressing A. Hold B to leave the seat, including during docking. In open flight the unattended helm brakes to a hover. The ship console supplies fuel and repairs at all six stations. The latest safe berth, fuel, power allocation and enabled components belong to the active profile. A mid-flight exit restores the departure checkpoint.

The bow glass carries a heading tape, banked pitch ladder and target bearing in flight. A circle with wings shows the actual velocity vector when it lies in the forward field. Near a selected landing site the glass shows vertical speed and signed height relative to the pad. Opening a quick panel keeps the pitch ladder and course bearing in peripheral view. The forward text clears until the panel is stowed. The chart and Contacts use shared pictograms for stations, islands, ships and signals. A leader line connects an offset icon to its actual position.

In Assisted, auto power prioritizes shield recovery under threat, then active equipment or the drive. Adjusting a bus takes manual control until docking or until you enable **Auto power** again. Temporary allocations never overwrite your manual preset. Six pips are shared between SYS, ENG and WEP. On the right display, select a row and press left or right to release or draw one unit. A adds one unit, and the minus and plus controls accept touch. Each bus accepts up to four units. More SYS improves shield recovery and resistance. ENG recharges boost, and WEP recharges the gun capacitor. On the right console you can switch off individual systems or extend the two hull emitters. In communications range a courier answers a hail. [Bridge instruments and flight captures](../../docs/evidence/2026-11-21-captains-bridge/README.md).

### Regional traffic

The scope and **Contacts** keep the assigned vessel and distress signals in range across the current region, including beyond the 1.6 km hull rendering radius. The atlas shows service queues at local ports. Check the ship computer for reported shortages and production interruptions. Service bays in use measure activity at the facility and do not reserve a pilot landing pad.

Look for the delegate in Lantern Station, the scout in Wayfarer House or the freight factor in Cinder Exchange. Use **Interact / F** beside them to mark a local ship. Return to the helm, take off and close to 850 m. Open **Contacts** with **D-pad left**, select the vessel and hail it. **Track** copies its transmitted destination to your own navigation display. Freighters, pathfinders and envoys report the destination of their current leg, including the return journey.

Ash Jackal patrols the freight lane outside Cinder Exchange. In normal flight the pirate warns an approaching ship before engaging. The Prism Warden remains a separate patrol. A winged scope mark indicates field fauna. Near Prism Anchorage and Lantern Biostation, select the local ray and choose **Listen to call**. The calf answers at a higher pitch. The dock residents use the [Quaternius character set](licenses/Quaternius-Characters-CC0.txt) shared with Bazaar.

### Cruise interdiction

Each eligible cruise leg gets at most one interception roll. Region and cargo affect risk. In a snare, follow the moving ring to break free. Holding the brake for 0.65 seconds submits early and shortens recovery from 12 to 3 seconds. The host checks hits. The enemy shield ripples until depleted, then impacts throw fragments from the hull.

### Fire control

Deploy hardpoints from the right Ship panel. Select Prism Warden in Contacts and choose **Target lock** to enable tracking. Use **L1 + north / G** to cycle weapons, **R2 / F** to fire, and **Systems → Fire control → Mount** to switch between fixed and gimballed guns. These settings are also on the right panel under **Fire control**.

- The pulse cannon fires a travelling bolt. Amber corners mark the ship. The mint circle labelled **LEAD** marks where the patrol will be when that bolt arrives. With a fixed gun, steer the split sight over the circle. A gimbal follows it while the lock is inside the forward tracking arc.
- The laser's open cross marks its beam. It hits immediately. With either gun you can fire straight ahead without a lock.
- The seeker rack has three rounds. Keep the locked ship inside the forward arc until the brackets close and **LOCK** appears. Station service replenishes the rack.
- An **INBOUND** countdown warns of an incoming missile. Choose **Systems → Fire control → Point defence** to intercept, or use left bumper + east face button (Y + F on the keyboard). The six-second recharge starts after an interception.

The cannon sight follows the Leading option in [Frontier’s Elite Dangerous manual](https://hosting.zaonce.net/elite/website/assets/ELITE-DANGEROUS-GAME-MANUAL.pdf).

Echo Orchard lies 600 metres from Lantern Station. A sea several times the area of the land surrounds its ridgeline, inlets and offshore stacks. Fly into the cloud banks at the edge of the sea’s atmosphere. Visibility drops briefly, then opens onto the daylight sky above the ocean. Departing through the bank returns you to the Egregore. [Flight through the clouds](../../docs/evidence/2026-11-21-island-seas/README.md) · [Art sources](assets/islands/SOURCE.md).

Outside cameras see the saucer’s painted hull, smoked canopy and two engines carried on a raised aft wing. Four emitters around the underside rim send successive luminous rings towards the landing pad. The streams shorten in cruise, while the aft exhaust brightens with forward throttle. The owner's view switches as the boarding lift crosses the hatch in either direction. Furniture, fittings and the pilot camera stay aboard. To display another ship, instance [exterior.tscn](exterior.tscn) at its pose and call `set_propulsion(hover, forward_thrust)` with normalized values. Full hover extends the rings to the pad. The exterior uses a baked hull and two instanced effects and runs independently of the owner's cabin and profile. Ship Home currently runs a local flight session.

The Egregore's informational field and islands of pseudo-matter follow the project's [cosmology](https://github.com/EriArk/AbyssWorldGame/blob/main/docs/COSMOLOGY.md). The four navigable clusters and their berths are original to Ship Home. Pitch, roll, independent thrust and assisted flight take their cue from [Frontier's pilot manual](https://hosting.zaonce.net/elite/website/assets/ELITE-DANGEROUS-GAME-MANUAL.pdf). [Seating](../../docs/evidence/2026-11-21-ship-flight/seat.jpg) · [Pilot view](../../docs/evidence/2026-11-21-ship-flight/forward.jpg) · [Hand controls](../../docs/evidence/2026-11-21-ship-flight/controls.jpg).

## Run on a development computer

Use the tested Godot **4.7.x** Linux runtime with Vulkan. ARM handhelds use the **Mobile** renderer, checked on Odin/Flip with Turnip. Desktop x86-64 builds use **Forward+**. Compatibility
produced camera-dependent black patches on Odin and is not the accepted handheld
path. Earlier software-renderer screenshots remain historical design evidence.
From the repository root:

```sh
python3 experiences/ship-home/sync_sdk.py
/path/to/godot --headless --path experiences/ship-home --editor --import --quit
/path/to/godot --path experiences/ship-home
```

For the header button and Apps catalogue, install the preview for the current
user. This does not download Godot or alter system packages:

```sh
python3 experiences/ship-home/install-dev.py --godot /absolute/path/to/godot
```

The executable must remain at that path. `--data-home /temporary/directory`
installs into an isolated XDG prefix for validation. The installer imports a
versioned copy before publishing its desktop entry. Re-running it with the same
source is idempotent. Old development copies are retained for deliberate cleanup;
no personal saves are deleted. This is **not yet part of Setup/OTA packaging**.

In the updated shell, use the saucer icon beside the profile. On Home, move Up
from the lobby row or screenshot collage to reach it with the controller.
The bottom notification bell still opens the inbox. The game uses the existing
Apps supervisor and stable desktop identity, so its launch/return requests go
through the same path as other native applications. Apps launch and the game’s Save and exit were checked on both handhelds.
Native Home/minimize/return acceptance with the handheld compositor is still pending.

## Controls

| Action | Controller | Keyboard / mouse |
| --- | --- | --- |
| Choose ship station on foot | Select | M / Stations button |
| Walk / look | Left / right stick | WASD / mouse |
| Run | L3 | Shift |
| Decorate | Hold D-pad down, select Decorate and release | Tab |
| Place | A | Enter / left click |
| Choose furniture | LB / RB | `[` / `]` |
| Rotate on the surface | D-pad left / right | Q / E |
| Offset from the surface | Triggers | R / C |
| Change a frame or poster image | D-pad up | Up arrow |
| Move a nearby piece | Y | Y |
| Cancel / menu | B / Start | Esc / P |
| Interact on foot / sit / get up | Left face button (X on Xbox) | F |
| Leave the pilot seat | Hold B (bottom) | Esc |
| Undo / remove while decorating | Select / R3 | Z / Delete |

Select opens the twelve ship stations while walking aboard. Choosing a station moves the character to a clear spot on its deck and uses the same interaction as walking there. Start opens Continue, Game settings, Controls and Photo mode. Home handles save and exit. Local pause freezes the simulation and preserves workstation focus, cockpit instruments and the current camera.

Ship preferences are stored per profile. The illustrated guide has Walking, Flight, Combat and Interfaces pages. Hold L1 to see the alternate bindings, or use the alternate-bindings button. Photo mode starts at the active camera. Move with the left stick or WASD, look with the right stick or pointer drag, and adjust height with the triggers or R/C. Use the zoom buttons or mouse wheel to change framing. A shutter press saves the full-resolution original to Pictures and a clean preview to the active Trainer’s Screens album. Use the Ship Home filter or star a photo to keep it. The camera reports which destinations confirmed the save.

At the helm, the forward glass shows the next flight action. Open **Systems → Drive checklist** to inspect all active cruise, jump and boost interlocks, or open the Atlas to plot the next leg. Enter operates the helm from the keyboard, including with hardpoints deployed.

Rest in the bunk for 40 unpaused seconds to restore health, shield, energy and mana. Standing early keeps partial recovery. Approach the bunk, dinette bench or the open side of an armchair to rest. Use the interaction prompt or Back to stand at the same spot. The chair's seat and approach turn with it when decorating.

Aim at a floor, wall, ceiling or furnishing on either deck. The preview follows
the surface, including in the cockpit and passages. Use the triggers to bring a
piece off its surface or inset it, then confirm to place. Furniture can overlap.

Choose **Picture frame** or **Poster**, then **Choose picture**. Browse local
storage or a mounted card for a JPEG, PNG or WebP. Preview the image in the
cabin from eye level, rotate it if desired, then confirm. Each profile keeps a resized local
copy, so a removed card or renamed source file will not affect the display.
Custom layouts retain their coordinates. Untouched starter layouts upgrade to the wall-side arrangement. Changes save immediately. Undo restores
the previous arrangement. The menu releases the mouse; losing focus pauses
movement and caps rendering at 10 fps. Foreground rendering defaults to 60 fps. Change the limit under Graphics.
The chase camera retracts against walls. At very short distances, the character
presentation is hidden until the camera clears it, avoiding an inside-head view.

## Identity, saves and resources

The three preview garments are bundled in `assets/outfits`. The game consumes `sdk/godot/avatar_client.gd` and `avatar_presenter.gd`, plus `avatar_locomotion.gd` and its animation dependency; run
`sync_sdk.py` after SDK updates. The host provides the active profile's checked
model descriptor. The character body comes from the host. Same-owner
appearance refreshes preserve furniture. Boarding from Home, Apps or Quick Apps
requires a connected OctoFox OS account for the current Fluxer identity.
The shell offers Fluxer sign-in and resumes boarding after account confirmation.
Ship Home checks the host grant and the signed-in account before revealing the cabin.

Layouts live under Godot's custom user folder, normally
`$XDG_DATA_HOME/octofox-ship-home/homes/studio-v1/<profile-hash>.json` (or
`~/.local/share/octofox-ship-home/homes/studio-v1`). Saves use a bounded schema, temporary
file and atomic replacement. Invalid files remain untouched/read-only.
The studio uses a separate `studio-v1` layout namespace because the earlier
coordinates no longer fit. Earlier arrangements are retained in `homes/saucer-v2/` and `homes/`;
they are not automatically migrated or deleted. Each profile starts a new studio
arrangement. This is a development-preview boundary, not a production migration. The Linux
launcher keeps a single-instance lock through `exec`, retaining the process ID
tracked by Apps. Start failures are logged under
`$XDG_STATE_HOME/octofox-ship-home/launch-error.txt`, with a desktop dialog when
KDialog or Zenity is available.

Idle, walking and running use the shared [Godot SDK locomotion](../../sdk/LOCOMOTION.md)
module and its attributed CC0 animation pack.
Ship Home opts into the SDK's joint balancing and avatar behavior. Talking to
passengers or port staff turns the avatar without rotating the camera. Walking
interrupts the greeting. The SDK also handles reaching for the specimen shelf,
holding field samples and drawing a scanner. Tool input remains live throughout
the visual switch. The same corrective weights run after the pilot pose and
seated poses. Run `tests/crew_motion.gd` with `SHIP_TEST_DESCRIPTOR` for the
conversation, item, camera and identity handoff checks.
Ship Home enables compact strides on deck, in port and outdoors. Partial stick
travel has a gentle midrange boost after calibration. With the scanner equipped,
the torso follows the view and the legs follow actual movement. Use the same
interact button to sit and get up. The seat compensates for cushion depth.
On slopes, cadence follows surface travel. Steer a slide with the movement stick.
Jump starts and landings respond to the actual flight. A successful harvest shows
a local sample in the hand briefly. The next move cancels the gesture immediately
without changing the inventory transaction. Depleted patches lose their action prompt.
Cadence follows actual travel after collisions. The ship owns its compact-deck
controller, pilot camera and seated inverse kinematics; it no longer poses a private walk.
The animator is replaced along with the avatar and stops while seated. Fixed room meshes are batched by shared material; movable furniture stays separate.
Geometry, materials, islands and sky are original code. Two small procedural
noise textures add subtle wood grain and textile variation; no downloaded
texture sheets or third-party room models are bundled. Ceiling meshes batch
separately so the inspection cutaway still hides the complete roof and fixtures. All project code is GPL-3.0-or-later; the host's avatar assets keep their
existing [separate licensing](../../assets/avatar/README.md).

## Verification

```sh
SHIP_TEST_DESCRIPTOR=/path/to/test-avatar.json /path/to/godot --headless --fixed-fps 60 --path experiences/ship-home --script res://tests/stride.gd
SHIP_TEST_DESCRIPTOR=/path/to/test-avatar.json /path/to/godot --headless --fixed-fps 60 --path experiences/ship-home --script res://tests/running_cycle.gd
SHIP_TEST_DESCRIPTOR=/path/to/test-avatar.json /path/to/godot --headless --fixed-fps 60 --path experiences/ship-home --script res://tests/terrain.gd
/path/to/godot --headless --path experiences/ship-home --script res://tests/checks.gd
SHIP_CAPTURE_DIR=/tmp/ship-tour /path/to/godot --path experiences/ship-home --script res://tests/tour.gd
```

`checks.gd` covers replacement/reload, profile isolation, corrupt-save protection,
placement in a passage and undo, walking across the open studio, curved-hull/seat collisions, camera retraction/close-avatar hiding and
triangle preservation when batching indexed and unindexed meshes, including
ceiling-fixture ownership under the hideable roof.
`tests/flight.gd` flies both legs using gameplay input, saves each berth, checks docking limits and verifies the hand contacts at full deflection when `SHIP_TEST_DESCRIPTOR` is supplied.
`tests/boarding.gd` walks between both lifts, disembarks at each berth, walks on the station and island, reboards, and checks the flight interlock and profile reset.
`pilot_checks.gd` exercises keyboard/controller entry and exit, eye-camera
selection, fixed seated position, bounded look, pause/focus loss, blocked exit
and identity loss. The headless display cannot capture a pointer; `pilot_tour.gd`
checks SDK idle/walk/run selection, captured mouse input and same-profile appearance refresh in a graphical
session and captures first-person views.
`design_tour.gd` captures architecture views and a roof cutaway of the
actual deck, with the avatar and HUD hidden. `tour.gd` retains the gameplay camera
and character for a separate visual check.
`live_avatar.gd` is driven by the native `shipConsumesLiveHostAvatar` test against
an actual PlatformBinding host; set `OCTOFOX_SHIP_TEST_GODOT` and
`OCTOFOX_SHIP_TEST_PROJECT` when running `trainer_interaction_tests`. It checks
shared mesh/rig loading, locomotion posing, appearance refresh and revocation.
An optional `SHIP_TEST_DESCRIPTOR` lets the screenshot tour show a locally
resolved development character; it is not a production identity override.

[Initial development evidence and screenshots](../../docs/evidence/2026-11-14-ship-home/README.md).
The initial preview was host-only; later handheld acceptance is recorded separately.

[Earlier Orbit interior study and screenshots](../../docs/evidence/2026-11-14-ship-redesign/README.md).

[Compact layout iteration and screenshots](../../docs/evidence/2026-11-14-ship-compact/README.md).

[Earlier cockpit, seating and device evidence](../../docs/evidence/2026-11-14-ship-pilot/README.md).

[Warm interior and lighting — earlier host evidence](../../docs/evidence/2026-11-14-ship-warm/README.md).

[Current warm handheld deployment and renderer evidence](../../docs/evidence/2026-11-14-ship-warm-devices/README.md).

The second shelf beside the sleeping alcove displays game trophies. Select an earned award in **Trophies** and choose **Display on shelf**. Use the arrows or shoulder buttons to turn pages. Choose the pinned award and **Clear shelf** to remove it from display. The ship restores your pinned trophy after your profile connects and verifies ownership. [SDK trophy contract](../../sdk/TROPHIES.md)

### City fragments

Visit Glass Atoll in Prism Shoal, Ember Isle in Cinder Drift or Copper Steps
in Stillwater Fold. On the ground, open the island map with Select or M,
choose **Skywalk → Guide me there** and follow the viaduct to the broken
avenue. Walk around the gap, enter a hall, take the ramp upstairs and cross
the suspended gallery. The archive tablets, chime and three imprints can be
recorded with the scanner. Choose **Landing pad** for the return walk.

`scripts/city_formation.gd` connects compatible street sockets and interior
landings before `scripts/city_shard.gd` builds the mesh and collisions. Broken
spans remain visible as stubs and dashed lines on the chart. Set
`SHIP_CITY_RECIPES=1` for the additional set of 96 generated street plans
when running `tests/city_shard.gd`. See the [route gallery](../../docs/evidence/2026-12-13-city-shards/README.md).

### Hollow islands

Land on Meridian Rift (Prism Shoal), Kiln Caldera (Cinder Drift) or Split Choir
(Stillwater Fold). Leave the ship, open the island map with Select or M, choose
the lake and select **Guide me there**. Follow either gate down into the rock.
Use the far end of the lake to cross over, or take the stone sill between the
two pools on Split Choir. Mark **Landing pad** for the return journey.

`scripts/island_trail.gd` and `scripts/formation_mesh.gd` provide shared routing
and geometry for root bridges and caves. `scripts/hollow_formation.gd` samples
the local cross sections for terrain cuts, walking routes, lake outlines and
fall recovery. The surface guide routes through a gate even directly above a
lake. `tests/hollow_island.gd` checks the portals, walkable graph, navigation
and field records. See the [gallery](../../docs/evidence/2026-12-13-hollow-islands/README.md).

### Root archipelagos

Land at Bazaar Island or Reedwater Delta in Lantern Reach, or Raincatch Basin in
Stillwater Fold. Take the lift outside and open the island map with Select or M.
Pick **Heart tree → Guide me there** for the route through Echo grotto. Pick
**Sky well** for the outer bridges, then **Landing pad** to return. Scan the
geode, spring and tree to record them in the library.

`scripts/root_formation.gd` derives a versioned graph from the harbour key
and coastline. The walkable spans, flight obstacles, chart and on-foot guide
share that graph. `tests/root_archipelago.gd` exercises both directions of
every span with the character collider, plus navigation and scan persistence.
See the [route gallery](../../docs/evidence/2026-12-13-root-archipelago/README.md).

### Island light and vegetation

Select an island in the Egregore Atlas to see its biome and local time.
The 13 current islands have seven habitats. Their days last 30–48 real
minutes of active simulation. The local hour follows the shared flight
clock, including while walking or waiting for a ferry. At altitude the
mist thins so the landing approach stays visible.

Habitat revision 1 resolves the berth key and landform separately from
terrain and settlement placement. Both the host and the renderer use
the same Crown trunk positions. Trees, reeds and lights use instanced
meshes, with a simpler skyline above the canopy. See the
[island gallery and checks](../../docs/evidence/2026-12-13-island-biomes/README.md).

### Crown Isle and Everbloom

Land at **Lantern Reach → Crown Isle**. Leave the harbour to encounter
silkmoths and wardens across five connected levels. Each five group defeats
grow another closed flower. Twelve can be present at once. Excess milestones
wait for an opening. **Select / M → Island map** marks one bloom or the pad
on the visor.

Break a bud with the usual field actions. Pilots within 36 m each receive two
types of reserve. Pink nectar restores health, violet pollen restores mana and
blue resin restores shields. See Cargo for counts. On Crown the suit uses one
reserve at or below 20% and restores up to 55% of capacity, with a 12 s cooldown.
A bloom also offers one available plant or ore through the usual daily harvest
journal. The journal and reserve bag persist per profile. The battlefield lasts
for the current session. [Screenshots and checks](../../docs/evidence/2026-12-13-crown-isle/README.md).

### Tide wand

On an island, hold D-pad down and select **Wand** with the stick, or use Q/E.
Aim with the left trigger or right mouse button. Tap the right trigger or
left mouse button to cast. Hold up to 1.15 seconds and release to extend the
current form. Switching gear cancels the charge. Only a cast costs mana.

| While holding the wand | Gamepad | Keyboard |
| --- | --- | --- |
| Change form, including during a charge | D-pad left / right | R |
| Cycle Frost, Arc, Fire, Wind, Growth | R3 | H |
| While charging, choose a secondary or return to the dash | R3 | H |
| Cast | Right trigger | Left click or G |

* **Flow** travels 8–16 m along a line. Frost, Arc and Growth leave a
  briefly active path. Fire has a moving front and Wind widens as it travels.
  Step to the side to avoid it.
* **Link** attaches to a single creature. Aim at empty ground to snare the
  first creature to enter the armed circle. A moving target has half a second
  after contact to dodge. Cover, a gap over 0.95 m or moving over 2.5 m from
  the anchor breaks the thread. A broken link cannot reacquire a target.
  Holding extends the field from 1.6 to 2.7 seconds.
* **AoE** previews a seal on the terrain while charging. Half a second after
  release the entire disc pulses once, including the centre. Holding increases
  the radius from 2 to 4 m. Step outside the outline before it flashes.

Frost briefly freezes an echo. Arc discharges a Prism mark. Fire can thaw a
frozen target for five extra damage. Wind pushes creatures up to 2.4 m where
the terrain allows. Growth sprouts flowers that slow creatures walking through
them. Vines never block a pilot, and wind cannot move a sealed loot bloom.

**Mix in the wand.** Hold the trigger and pick a second element. The HUD
shows both symbols, the result and its effect. Release to cast once. The
next charge starts with your original element. A dash means no added element.

**Mix on the ground.** Aim one pure spell at a fresh trace of another
element. For example, cast Growth at your feet, then aim Wind at the flowers
and hold until the HUD previews Ground · Pollen. This works across pilots on
Crown. A trace lasts 10 seconds of simulation. The nearest visible trace
containing the impact point is replaced. Flow leaves a furrow, Link a small
circle and AoE the full disc. A manual blend takes priority. Spent blends cannot
supply another element. A broken Link leaves no trace before it arms.

Each cast costs 8 mana and has a 3.5 second cooldown, including blends.
Up to three targets receive one direct hit each. Holding changes geometry
or duration only. The room host resolves Crown contacts and traces. Other
rifts are local. Use the same game revision on all peers for new affinities.
[Compare the fifteen casts](../../docs/evidence/2026-12-13-wand-forms/README.md) ·
[Ten recipes and screenshots](../../docs/evidence/2026-12-13-elements/README.md).

### Echo rifts

On other islands, look for the violet diamond near the landing area. Approach the
floating seal and use **Open echo rift**. Two Wisps arrive first. A Warden
and two Wisps follow. A red circle counts down to an impact. Move out of it,
jump clear or roll through the pulse. Leave the area to stop the encounter.
Clearing the second wave restores your suit and lets the seal reform after 14 s.

Prism marks an echo for four seconds. Arc jumps to nearby echoes. Arc, a heavy
strike, a charged Pulse or a landing slam consumes a mark for double damage.
Frost interrupts warnings and freezes nearby enemies for 3.2 s. A defeated echo
restores four mana. These are local encounters. They give no account rewards.
The suit's saved resource pools still belong to the current pilot.

### On-foot suit

The suit uses the SDK character motor, vitals and avatar clips in the cabin, on islands and at stations. The on-foot display shows HP, shield, energy, mana and armor. Start → Controls → Walking shows the bindings for the active controller family.

| Action | Gamepad | Keyboard |
| --- | --- | --- |
| Move / sprint | Left stick / L3 | WASD / Shift |
| Jump / second jump outdoors | South face button | Space |
| Vault / catch an edge outdoors | Jump near a rail / hold jump toward a ledge | Space / hold Space |
| Climb up / drop from a ledge | Jump again / left shoulder | Space again / Ctrl |
| Run along a wall | Hold jump while moving alongside | Hold Space while moving alongside |
| Kick off the wall / cross the gap | Press jump again / keep holding | Tap Space again / keep holding |
| Bullet jump from a ledge | Left shoulder + jump | Ctrl + Space |
| Air dash in the movement direction | Click L3 in midair | Tap Shift in midair |
| Slide on touchdown | Hold left shoulder while moving | Hold Ctrl while moving |
| Roll / crouch or slide | Tap / hold left shoulder | Ctrl to crouch or slide |
| Bullet jump | Left shoulder + south | Ctrl + Space |
| Glide while descending | Aim with Pulse, Prism or the scanner | Right mouse button |
| Jetpack | Right shoulder + hold south | J |
| Restore shield with mana | Right shoulder + west | V |
| Strike / three-hit series / airborne slam | East | B |
| Heavy strike / charged Pulse | R3 | H |
| Switch / aim / use | North / left trigger / right trigger | Z / RMB / LMB |
| Interact / recharge Pulse | West | F / R |
| Arc / Frost | Right shoulder + north / east | 3 / 4 |
| Select power / use selected | D-pad left or right / right shoulder | Direct keys above |

Outdoors, run toward a low fence and jump. A clear landing lets the pilot
vault it. Keep jump held to catch a higher ledge. Once hanging, release
both controls, then jump again to pull up or move away to drop. A wall
run ends when you release jump, turn away or reach the end of the wall.
[Movement captures](../../docs/evidence/2026-12-16-parkour/README.md).

Press jump again within 0.18 s of releasing it on a wall to kick off.
Keep moving forward and hold jump to catch the opposite
wall once before landing. From a hang, press crouch and jump together
to launch away. Steer sideways to angle the launch.

Press sprint in the air to dash once before landing. Holding sprint
from takeoff won't trigger it. Keep moving and hold crouch to slide
on touchdown if there is room ahead. Fall damage still applies.
[See the three combinations](../../docs/evidence/2026-12-16-parkour-chains/README.md).

Full stick runs at 3.45 m/s. Toggle L3 or hold Shift to sprint at 7.4 m/s.
All on-foot movement works with an empty energy bar, including wall kicks,
air dashes, gliding and the jetpack. A slide starts at 6.2 m/s or your
current speed if faster. Tap jump again near the apex for maximum height.
The bullet jump starts at 18.4 m/s and tapers toward 8.6 m/s before touchdown.
See [movement captures](../../docs/evidence/2026-12-16-movement/README.md).

Keep moving into a hard landing to roll if the ground ahead is clear.
Release the stick or movement keys before touchdown to land in place.
Fall damage still applies. The pilot braces when braking and bends down
for samples after successful harvesting or mining. [Captures and checks](../../docs/evidence/2026-12-16-transitions/README.md).

Heavy strikes use energy. A shield pulse costs 10 mana for up to 25 shield. Hard landings and falling off an island damage shields first, then armored HP. Energy, shields and mana recharge on foot. The bunk restores HP and mana. Defeat returns the character to safety. Suit pools are stored with the local pilot's ship save.

## Galley and field rations

Use the station shortcut or walk to the ship’s counter or the Lantern canteen. Browse eight Mise recipes and four local dishes with the D-pad, A and D, the mouse wheel or a click on the illustrated strip. Start cooking to bring the camera to the worktop. Follow the cutting guides, adjust the burner with the three buttons or keys 1–3, and place the toppings on the plate. Back lets you leave a dish unfinished. [Gameplay captures](../../docs/evidence/2026-12-17-galley/README.md).

For the eight pantry recipes, follow the ingredient counts in the cookbook. The daily provision pack supplies the selected recipe once per account per UTC day. Offline practice uses the same techniques. Serving a meal with ingredients puts a portion in the shared inventory.

While exploring on foot, hold D-pad Down, select Rations and release (keyboard U by default). The inventory shows the portion count, its effect and the suit’s current levels. Eating consumes one portion and restores the listed pools up to their caps. A full suit keeps the portion. Reopening after a lost reply resumes the original operation for the same pilot.

## Docking and local services

[Shuttle tickets, port maps and Linden](../../docs/evidence/2026-12-19-port-guide/README.md)

At a shuttle pier, choose the final destination to see each connection. The price includes the return journey. **Buy return ticket** reserves a seat. Before boarding, choose **Cancel ticket** and then **Refund ticket** to get your credits back. On board, follow the route to your next pier.

Choose a stop on the walking map for directions. At the observatory, pick a labelled port to see the flight time, then select **Plot course**.

At **Lantern Biostation**, open **Mission board → Research**, use the research counter or talk to Dr. Neri beside the aquarium. Choose **Accept** for the fish survey or the reedhare sighting. Use **Start → Journal** to track, route or abandon the mission. Return to Neri to file your evidence. Observations, caught fish and prior reports survive abandonment.

**Start → Encyclopedia → Library** keeps discoveries. The Bestiary includes wildlife and fish. Plants go in the Herbarium, ores in Minerals, and places and filed charts in Atlas. **Track** plots a course to a verified site. **Show on scanner** locates an available local plant or vein. Reading alone leaves your course unchanged. [Screens and checks](../../docs/evidence/2026-12-19-research-quests/README.md).

[Shipyard, outfitting and service screens](../../docs/evidence/2026-12-19-station-yard/README.md)

At **Station services → Shipyard**, select a hull to compare it with your ship. Buying a ship parks it at the yard. Board it separately. Select your current hull and move down to a module, or click the slot directly. Back returns to that slot.

In **Outfitting**, check what the module does and compare the parts in your hold with the recipe. A kit takes priority. With enough materials, **Use parts** lets you confirm a zero-credit fitting. If you cannot afford the credit price, the parts option becomes the main button.

In **Repair & refuel**, pick a system or gauge to see the corresponding service. Check the projected levels and balance, then pay using the bottom button. **Partial refuel** shows how much your current balance buys.

[Market, clan, research and trade screens](../../docs/evidence/2026-12-17-port-offices/README.md)

[Warehouse, supply orders and salvage sales](../../docs/evidence/2026-12-18-freight-counters/README.md)

Choose a stock gauge or **View shipment** at a trading partner to inspect a lot. **Accept** at the local supplier loads the pallet. At the buyer it reserves the shipment for pickup. Network orders require a separate loading step. Open the journal to track the delivery. Only the carrier fee is yours when you unload. **Call a local hauler** assigns a departing lot to an available carrier instead.

At a shipyard choose **Sell cargo** in the freight exchange (R1 or `]`). Check the quantity and total, then confirm. The buyer checks demand again before taking any materials. Hull scrap goes to **Salvage foundry**. Check **Production** for input stock, batch time and output. **View supply order** opens a matching inbound order for review.

In Research, check the requested samples or the survey grid before taking the job. At your company, use the portraits and accounts at the top or the shoulder buttons to switch sections. Selecting a card only previews the offer. Confirm the action separately to spend credits or assign a ship.

Landing opens a compact panel in the cockpit. Choose **Station services** or
**Local services**. Repair and refuel at a station, disembark via the lift or
launch. Tap Back to keep the helm, hold the south face button to stand.
After returning to the chair at a port, **Select / M** opens the panel again.
The d-pad still controls flight instruments with the panel closed.

The board lists work funded at this location. Use **L1 / R1** or **[ / ]**
to switch offices, up/down to browse and the east button or Enter to confirm.
Use **Passenger lounge** to take groups, **Freight exchange** for warehouse
operations and **Research** for local field work. Production, outfitting,
repair and staff contacts appear where the port supports them. **Production**
reports output and missing inputs. **Freight exchange** handles consignments.

[Shipyard and service screens](../../docs/evidence/2026-12-17-captain-panels/README.md)
use the captain's current wallet, manifests and flight records.

- **Shipyard** compares the selected hull with your active ship. Purchase and
  boarding require confirmation. On your own hull, click a module or press
  down to enter the six slots. Move between columns and confirm to open that
  module in **Outfitting**. Back returns to the selected slot.
- **Repair & refuel** shows the effect of each service and the balance after
  payment. Pick a gauge or system to review the estimate. The payment button
  performs the work.
- [**Passenger lounge**](../../docs/evidence/2026-12-18-station-counters/README.md)
  previews an entire group in the actual seats. **Accept** brings the group on board.
  **Open journal** leads to its assignment. Select a seat to inspect a listed group.
- **Public transit** shows the piers, shuttles and round-trip fare for your own
  journey. Select a destination to preview the connections. **Buy return ticket**
  pays for both directions. **Refund ticket** returns the fare before boarding.
- **Research** shows sample requirements and survey coverage. At the field camp,
  follow the numbered stops. Collected samples drop out of the route.
- **Start → Journal** holds active jobs. Track one for a gold HUD marker
  pointing to the next place you can act. This leaves the pilot’s target and
  plotted route alone. Open the journal from a booked ticket to manage it.
- **Captain’s log** keeps mail, past jobs, flight results and service receipts.
  Browse with left/right, the wheel over a card or the page arrows.

- [**Port stories**](../../docs/evidence/2026-12-18-port-stories/README.md)
  in the captain’s log collects personal requests from residents. **Contacts**
  at a port with a representative also lists stories you can answer there.
  Read the letter and press **Accept** to begin. **Open journal** selects the
  assignment. At the destination, **Open letter** replaces **Route**. Choose
  a reply on the sheet above the journal. Closing the sheet sends nothing.

On foot, visit a counter or use **Local services** from the port map. A visitor can inspect local jobs, call their ship or join the research
party by public transport. Ship-dependent work requires that ship at the pad.
Open **Ship computer → Reports** for the captain’s log.
Use **Ship stations → Signals** for intercepted calls.

[Docking examples, 14 December 2026](../../docs/evidence/2026-12-14-dock/README.md)

## Regional traffic and captain’s log

The local campaign shares a **Service record** across hulls. Completed jobs update totals once. The last 12 entries and the 24 delivery receipts can roll over without dropping lifetime totals or important encounters. Loading an older home recovers only surviving evidence and never pays again.

At Echo Orchard pier 03, talk to Sella to start [A through ticket](../../docs/evidence/2026-12-16-orchard/README.md). Fly her to Glass Atoll or arrange a private lift. The three clues can be found in any order. The networks stay separate until the [Linden interchange](../../docs/evidence/2026-12-16-linden/README.md)
opens. With a compatible dispatcher, crews can reserve one of eight jobs at a time
and vote on a service once construction is complete. The winning timetable links
Lantern Biostation to Meridian Rift. Each campaign runs its own ferries and keeps
existing tickets. A round trip from Echo Orchard to Glass Atoll costs 24 credits.

After opening, select a port under **Linden interchange** to see visiting workers,
incoming crates and local orders. Workers take regular seats and return home after
their shift. Sealed freight changes boats without entering the transfer warehouse.
At either end of an eligible local shipment, **View order** opens the job without
claiming it. [Timetable comparison and screenshots](../../docs/evidence/2026-12-16-linden-shifts/README.md).

After Daily 49, **My business** on the ship computer opens a
[local workroom](../../docs/evidence/2026-12-16-artel/README.md).
Follow **Workroom** on the wharf to open the same desk in person.
The home island determines whether you handle food, components or samples.
Pack and carry orders yourself or hire a packer and pilot at your home port.
Park a spare ship at a shipyard in that region. Choose a one-off dispatch
or [supply a buyer for three trips](../../docs/evidence/2026-12-16-workrooms/README.md)
when there is a profitable two-unit order. **Stop repeat trips** lets a
flight finish. **Contacts → Company run → Recall ship** turns the pilot
around before delivery and cancels future trips.
The company uses local campaign credits. Crew guests have no spending rights.

[Business desk and sample flight](../../docs/evidence/2026-12-18-business-counter/README.md)

Use the shoulder buttons or `[` and `]` to change sections. Select a row with up/down or the pointer. Left/right changes the highlighted packing method or amount. Confirm on the main button.

- **Orders** shows one card per buyer. Choose **Myself**, **Packer** or **Repeat** when available. The quoted net for a delegated flight includes packing, pilot pay and fuel.
- **Team** shows applicants at your workroom. Hiring is free. A shift or flight incurs the displayed fee.
- **Fleet** shows your own ship and the spare hull. Review a dispatch or visit the pilot from a ship card. Back returns to that ship.
- **Accounts** previews both local balances after a transfer. The available budget per order is the lower of the company balance and the spending cap. Set the cap to zero to pause new paid work.
- **Log** shows the eight most recent business events, completed shifts, delegated deliveries and units sold.

The local terminal shows dispatches and freight available at the current berth. Load a consignment, track its destination and unload it there. Five working vessels share port stock and queue at the commercial moorings. Hailing a vessel gives its current destination. A ship with a damaged drive can request assistance. Its region's lifeboat responds, or the captain can close to 90 m and transfer power for five seconds using Contacts.

Contacts also operates the life scanner and opens encounters. Investigate the Lark capsule in Lantern Reach or the drifting freight case in Cinder Drift. The ship computer keeps the objective, tracking action and outcome of each encounter. Touchdown at Lantern Biostation delivers passengers automatically. Save and exit resumes traffic, cargo and stories for this local profile. Time advances while the world is open and unpaused.

The donor inventory and asset credits are included with the game. [Regional simulation sources](licenses/Regional-simulation.md)

## Scout commissions

From Lantern Reach take the Prism and Cinder corridors to Stillwater Fold. Sounding House has a walk-in hydrography lab, a freight tender and a lifeboat. Its survey counter commissions charts of Raincatch Basin, Split Choir and Copper Steps. Each island has a landing pad and a field instrument you can inspect with the handheld scanner. Lantern Biostation, Wayfarer House and Cinder Exchange also commission surveys of their local islands. From the ship computer, **Survey office** tracks the base for the current region.

Accept a commission while docked. The computer marks the start of the first incomplete strip at 60 m above local ground. **Plot survey entry** recalculates that approach after partial coverage. Adjacent strips start at opposite ends. Autopilot lines up for the pass and hands over. The diamond and the highlighted grid square lead to the next uncovered cell. Only manual passes count towards coverage. Fly parallel passes in normal flight with Sensors powered, keeping 28–85 m above the terrain. The north-up grid on the canopy shows your heading, altitude guidance and covered ground. The local atlas also shows coverage for the selected island. Survey 20 of its 25 cells, dock at the commissioning office and choose **File chart**. The library keeps the finding under Atlas. Use the chart entry to return to the island. The flight map retains the survey footprint.

The world recipe in region_generator.gd gives each island a stable seed, berth key, terrain type, survey objective, instrument and economic role. New cluster recipes append to the catalogue in order. Published slots and seeds are persistent world identifiers. Additional slots inside an existing released layout need a catalogue migration. The current implementation builds terrain during ship loading and activates the visible region’s scene and collision bodies when the captain arrives.

## Passenger lounge and lower deck

[View the upper-deck lounge](../../docs/evidence/2026-11-29-passenger-lounge/upper-deck.webp).

The upper deck seats eight people in two railway-style compartments. Each has two upholstered benches facing each other across a walnut table. The starboard compartment fills first. Approach the aisle end of the table to inspect the passenger manifest, or sit on a free aisle seat. The manifest shows the parties aboard, including the two Lark survivors until they disembark at Lantern Biostation. Take the studio lift down for freight, drive modules, hangar stands and the dock lift. The freight pallet holds the active consignment. The sample shelves and drive-module sockets are on opposite bulkheads. Inspect the pallet or a hangar stand with the interaction button to open the corresponding ship-computer entry.

The window gaskets, folded vents and reading lights follow the punched panels.
The ceiling fixtures travel with the hideable roof. The lift opening controls
which room is drawn during a walk. Photo mode restores both decks immediately.

[Compare the cabin finishes on Flip 2, Odin 2 and Linux](../../docs/evidence/2026-12-15-finishes/README.md).
The reading lamp catches a double brass inlay in the walnut table. The
seat fabric, linen and headrest stitching stay aligned when a part rotates.
The pilot's leather dims with the instruments. On the service deck the pair
of droplet badges identifies the fuel manifold.

### Engineering and independent vehicles

Watch the two drive rings beside the main bus. They turn red when isolated
and brighten under thrust. The shield and shift columns have separate luminous
bands. A dark column with an OFF readout means that its circuit is isolated.
The shift bands brighten during charging. These indicators read the same power
and plant state as the helm. [Interior views and measurements](../../docs/evidence/2026-12-15-refit/README.md).

The six ribbed keys move with the circuits. The axle and guards stay fixed.
The swept fans turn behind stationary crosses and coast down after isolation.
The pilot's chair now has recline bearings, dampers, cable retainers and
sockets under both controls. [Compare the equipment before and after](../../docs/evidence/2026-12-15-fittings/README.md).

**Lower deck.** The two drives, reactor, shield generator and shift core have separate condition readouts. Hits that penetrate the shield can damage these units. Drive damage limits thrust, a damaged bus limits supply, shield damage limits charge capacity and regeneration, and a damaged shift core increases charge time. The 25% emergency output floor applies to damaged units. Switching off a circuit cuts it out. At a damaged unit, choose **Repair to 75%** with the right bumper or E, then hold the right trigger or left mouse button for two seconds. Releasing the trigger interrupts the repair. For full service, make a spacewalk or dock at a station and choose **Station service** at the fuel manifold or in the Ship panel.

**Surface buggy.** Land on an island and use **Surface buggy → Deploy buggy** at the lower hangar. The ship computer also has a shortcut to each vehicle. Drive and reverse with the triggers, steer with the left stick. Use the interaction button to park or stow at the marked bay. In free drive the top face button recovers the buggy and driver. Free trips end on boarding. During a survey at Echo Orchard the persistent buggy carries real instruments and samples instead. Follow the flag, then return to the pad to load the team.

For a field stop the buggy checks both running boards. If both exits are
blocked, move to level ground and try again. Cargo stays aboard until there
is room for the pilot to get out. Stowing at the hangar stays immediate.

**Kite.** From the cockpit open **Ship → Launch Kite** (D-pad right), or visit the fighter cradle. Fly locally from a berth or in normal space, including while the carrier is moving. Leave autopilot and cruise first. Keep communications powered. The pilot controls the fighter remotely, with no extra crew required. The second cradle remains empty.

- Use the same sticks and left bumper as the helm. Left trigger gives thrust, right bumper brakes, L3 boosts and right trigger fires. The top face button or G switches between pulse and lance. On a keyboard use brackets for thrust, Tab to brake, Shift to boost and left click to fire.
- The left face button (**T** in Ship Home, **Y** in standalone) marks a contact for the helm. Within 300 m it also scans catalogued fauna. **Select / M** alternates between carrier hold and follow in space. Watch the amber carrier bearing and range.
- Press the interaction button to recall, or press again to finish recovery immediately. The fighter returns on reaching 12 km, link loss, critical hull or low charge. It cannot jump to other regions independently. The cradle restores charge and can restore a disabled craft to 25% hull. Full repair requires station service.



### Spacewalks and salvage

Leave the pad, disengage cruise and autopilot, recall Kite and brake. Stand up,
then use **Stations → Spacewalk** or walk to the boarding lift below deck.
The carrier holds position. Choose Dawn or Tide with the bumpers or arrow
keys, then confirm the seal with the west face button or F. Both sets include
helmet, flight pack and repair tool. They're shared ship equipment. Returning
to the airlock restores your current appearance without editing your wardrobe.

| Action | Controller | Keyboard and mouse |
| --- | --- | --- |
| Fly and look | Left and right sticks | WASD and mouse |
| Rise or descend | South button or left trigger | Space or right mouse |
| Boost | Hold left stick click | Hold Shift |
| Collect by hand or board | West button | F |
| Repair a marked fault | Hold right trigger | Hold left mouse or G |
| Reel back along the flight path | Select | M |

The tether is 128 m. Aim at a damaged unit within 2.5 m and keep the tool
active for two seconds to restore it to 100%. A spacewalk is local. Loading a
save restores the pilot inside the ship and retains damage, cargo and timers.

### Asteroid belts and derelict ships

In the flight atlas, select a **Belt** or **Hulk** and choose **Fly on autopilot**.
The ship holds clear of the formation. Stand up and choose **Stations → Spacewalk**.
The local chart lists the materials and the number of rocks or decks and rooms.
Each region has two belts and two wrecks generated from a stable region key.

* In a belt, look for ice, bauxite and two of copper, optical quartz and titanium ore. Follow the coloured markers.
* At a wreck, follow the amber marker through the ring. Look for the labelled
  shafts between decks. Side rooms contain magnetite, spare parts and a selection
  of coolant cells, carbon weave and signal relays.
  The amber exit guide points one passage at a time back to the airlock.
* Use **Ship computer → Cargo → Space salvage** to spend one unit. Ice restores
  up to 8 fuel and spares restore up to 25 percentage points to Kite in its cradle.
  Send bauxite or magnetite through the existing sample queue. **View fittings**
  on new cargo opens a compatible upgrade. At a docked shipyard, **Sell one**
  is available while the yard needs supplies and has uncommitted credits.

Each deposit refills independently in saved simulation time. Ice takes five
minutes, bauxite seven, copper eight, magnetite nine, quartz ten, titanium eleven,
spares, coolant and weave twelve, and relays thirteen. Taking cargo from
these sites does not spend the daily sample allowance. Sending ore shares the
island allowance of one sample per mineral per day. Surplus stays aboard.

Loose asteroids, freight and disabled vessels outside these sites still send
the first eligible daily sample directly, then put extra ore in the hold.
The last disabled contact per sector leaves a temporary wreck at its last
position even after it recovers.

### Space contracts

The [mission board](../../docs/evidence/2026-12-18-station-desks/README.md) shows up to six offers at once. Use the shoulders to switch offices, left and right to browse offers, and up and down to change rows. Select a card to inspect the route or objective without booking it.

Choose **Accept** to add the assignment to **Start → Journal**. The current
tracker and flight path stay unchanged. Use **Open journal** on an active
assignment or select it in the journal. **Track** pins its next step. Use
**Route → Plot course** to set a destination separately.

A local supplier loads the pallet on acceptance. A remote or network
shipment is reserved first. Use **Load freight** at the supplier to pick up
a reserved lot. Tab or the indicated controller shortcut opens the journal
entry for an active shipment. Back returns to the same card.

Dock at a station and open **Station services → Mission board**. Pick an
assignment and choose **Accept**. Plot its course from the journal. The card shows the reward in
credits and a map of the actual ship or belt. Gold marks the objective.
Launch and use autopilot to reach the holding point. Leave the chair and select
**Stations → Spacewalk**. Follow the gold task symbol through the wreck.

| Assignment | Field work |
| --- | --- |
| Missing crew | Approach the marked escape pod and press the west button or F. The survivors occupy real seats in the lounge. |
| Flight recorder | Face the recorder and press the west button or F to copy the log. |
| Restore power | Aim at each faulty module. Hold the right trigger or left mouse button for two uninterrupted seconds per module. Restoring the bus and relay powers exit signs for the return trip and 30 minutes after handover. |
| Rare minerals | Use the west button or F at each marked crystal seam. Ordinary stocks and island samples do not count. |

The flight log and fresh minerals appear as sealed consignments under
**Cargo → Contracts**. Once all objectives are complete, reel in with Select
or M. The return course is selected automatically if you kept the assignment
target. You can also replot the route from **Start → Journal**. Dock at the issuing
station to hand over the mission and receive payment. An intermediate landing
retains your crew and progress.

New offers rotate every 30 minutes of regional simulation time. You can take
one assignment at a time and release it before the first completed objective.
Accepted contracts survive a change of watch. Reservations, receipts and
field progress belong to the local campaign. They do not spend Sparks or
require the shared freight service.

### Scheduled passenger runs

At a station, use **Departures** on the airlock wall or open **Station services → Passenger lounge**. Check the destination, party size and time allowance, then choose **Accept** to board the group. Select the trip in the journal to plot a course. The whole group needs free seats. The timetable changes every ten minutes of unpaused regional time. After takeoff, the flight atlas can engage autopilot. At the destination request clearance and land. The group leaves on touchdown, and regional dispatch records whether it arrived on time. An intermediate stop keeps everyone aboard.

### Passengers under way

The lounge follows the captain’s passenger manifest. The two Lark survivors board from the capsule and leave at Lantern Biostation. Passengers sit together, talk and take turns visiting the aquarium or the galley on longer flights. Approach a guest and select **Talk**. Each traveller carries a packed meal. Warming it uses their own provisions and the meal stays spent after reloading.

After takeoff, select an island, station or region in the atlas and choose **Fly on autopilot**. Hold the stand button to leave the helm. The ship crosses the plotted corridors in order, uses drive fuel and holds above the destination pad for the captain. The ship computer shows the active destination and phase. Use the flight controls or **Disengage autopilot** to take over. If the route is obstructed the ship stops and calls for the captain.

## Living Egregore — target design (29 November 2026)

The owner-approved direction is a complete, autonomous living-world system, not a reduced quest MVP: one World Director, NPC economy and reputation, an internal NPC/contract currency, Sparks for premium/global player trade, and a strictly controlled, deliberately unfavorable local-currency-to-Sparks exchange. Reuse compatible working logic from The Space Project and other audited donors. Existing implementation is described above; these are design requirements, not a claim that the full system or production payments are available.

- [World simulation, NPC economy, reputation and integration (RU)](../../docs/EGREGORE_WORLD_ECONOMY_RU.md)
- [Complete contract generator map, families, evidence and scenarios (RU)](../../docs/EGREGORE_CONTRACT_GENERATOR_RU.md)
- [Global Sparks economy](../../docs/ECONOMY_LIVING_SPEC_RU.md), [#279](https://github.com/EriArk/Egregor/issues/12), [#278](https://github.com/EriArk/Egregor/issues/11).

### Local freight reservations

Dock at the requesting port and choose **Accept** on the local mission board. Track the pickup in the journal, or release the reservation before loading. At the origin, **Load freight** transfers the listed quantity (up to four units) to the physical pallet. The captain can also load an open consignment directly there. At the receiving berth, **Unload freight** completes the transfer. The **Delivery log** keeps the last 24 freight and passenger receipts for this captain. Taking freight does not occupy passenger seats.

### Shipyard production

At Lantern Station, Prism Anchorage or Cinder Anchorage, open **Station services → Production**. The report shows each input on hand, freight awaiting pickup or in transit, output reserved for export, and the time left in the current batch. The yard uses two provisions for the shift and two units of samples as feedstock to produce four regional components. Work starts on a 30-second shift boundary when both inputs and output space are available. The active batch completes 60 simulation seconds later, including in an unobserved region. Components enter the same warehouse from which carriers load consignments.

Each yard orders toward a five-batch input buffer while it has room or outbound demand. The commercial dock handles one incoming consignment at a time. Orders respect the outstanding shortage, the supplier’s unreserved stock and the pallet limit. Old cargo keeps its original four-unit quantity. Production uses the regional simulation clock and the captain’s saved world.

## Settlements, megastations and infrastructure — target design (29 November 2026)

The living-world design requires island microcities, functional settlements and intermediate facilities, large multi-sector stations, persistent population and businesses, procedural semantic layouts, public passenger transport and growth. Preserve authored sites, wild islands and free exploration. See [full settlements and infrastructure specification and open-source generator audit (RU)](../../docs/EGREGORE_SETTLEMENTS_INFRASTRUCTURE_RU.md), linked to the World Director and contract generator. This is an approved design direction, not a claim of implemented cities, imported generator code or ready production payments.

### Character scale for 3D fixtures

Fit the ship to the standing and seated captain. The SDK avatar's eye line is 1.15 deck metres. Check worktops against the captain's elbows and fit the seat anchor, cushion and controls together. The galley worktop is 0.70 m high and the saloon cushions are 0.39 m high.

Fit station and island work areas to the local residents. The Bazaar resident-to-player ratio comes from `port_resident.gd`. At deck scale a passenger is about 1.15 m tall. Station worktops sit at 0.66–0.70 m and the biostation eyepieces at 1.05 m. Allow clearance for the visiting captain in doors and aisles. Keep the mesh, collision shape, scanner marker and interaction target aligned when resizing a fixture.

Run `tests/fixture_scale.gd` in Godot to measure the walk collisions after mesh batching.

## Egregore geography, formations and exploration — approved target (30 November 2026)

See [canonical design specification (RU)](../../docs/EGREGORE_FORMATIONS_EXPLORATION_RU.md): shared seeded geography, sparse inhabited zones and luminous spatial fluctuations, diverse layered formations, discovery attribution and publication, scientific expeditions and shared settlement growth, local world-law profiles, optional dangerous profitable PvE/PvP arena worlds, scanner progression, archaeology and functional artifacts, arbitrary-surface shuttle landing and Gravity Rush-inspired mobility with gravity boots, jetpack/Archwing. Keep cozy daily life and existing content; no claim these features or external generator imports are already implemented.

### Pilot instruments and field visibility

The left display opens contacts. The round ENG dial opens Drive and shows speed, drive mode and the engine reserve or shift charge. The raised locator tracks real contacts in three dimensions. The WEP dial opens fire control and shows the selected group and its available charge or seekers. The right display opens power allocation and shows the hull, shield, fuel and distributor. The D-pad retains its flight shortcuts. Hold the modifier for alternate bindings or open the flight guide from Start.

Start → Game settings → Flight display holds field brightness, nearby fibres, effect intensity, frame limit and the optional full bindings strip. These settings persist per profile. Regional flight coordinates drive parallax. The catalogue and routes used by navigation also supply the region origins and Source bearings. [Matched flight captures and performance measurements](../../docs/evidence/2026-12-02-flight-deck-field/README.md)

## Ship Home downloads

Build an independent runtime using the Godot 4.7.2 editor and matching Linux export templates. Choose `arm64` for Armada or `x86_64` for a desktop. Stage the export in an empty location on disk outside the checkout.

```sh
python3 experiences/ship-home/tools/build-software.py --arch x86_64 --godot "$GODOT" --templates "$TEMPLATES" "$EXPORT"
```

Use the [local delivery procedure](../../docs/DELIVERY_RU.md) to assemble a signed test index and its blocks. The OS provides the launcher and checks the current player. Keep game binaries, installers and signing keys outside the public OS repository. Existing development previews continue to use their own desktop entry.

### World interaction cues

Ship Home and Bazaar use the same [SDK interaction cue](../../sdk/godot/interaction_cue.gd).
On foot, use the west face button (Xbox X, Switch Y, PlayStation square)
or F to interact, and south to jump. The icon follows the last deliberate input.
A tap is valid only while the same target and action remain under the prompt.
Run `tests/prompts.gd` after changing bindings or world anchors.
