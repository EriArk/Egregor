# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Species=preload("field_species.gd")
const Garden=preload("res://scripts/botanical_garden.gd")
const Mine=preload("res://scripts/ore_outcrop.gd")
const Fish=preload("res://scripts/shore_catch.gd")
const Survey=preload("res://scripts/orchard_survey.gd")
const CATEGORIES=["All entries","Wildlife","Flora","Minerals","Field signs","Technology","Places"]
const ENTRIES={
 "herd-spring":["Places","Herd spring","Look for circles in the shallow water. On hot afternoons the herd follows the low trails here to drink. Stand back to watch them approach."],
 "rain-bower":["Flora","Rain bower","A broad canopy of overlapping fans. Herds shelter here in downpours and sleep under the leaves at night. A fleeing herd will leave cover."],
 "sun-cup":["Flora","Sun cup","Coral petals spread in bright daylight. Watch the flowers near a spring for visiting insects. Dense clouds close the cups."],
 "moon-lace":["Flora","Moon lace","Violet petals unfold at dusk. Nocturnal lantern moths work the open blooms while the bees sleep."],
 "rain-bell":["Flora","Rain bell","The blue bud opens in showers. Heavy rain sends delicate insects back to the hive, but moist soil helps the next crop grow."],
 "crown-raven":["Wildlife","Canopy raven","Look for a pair of amber eyes above the brass perches. These birds watch the bridges from the guild, the lookout and the supply roost."],
 "crown-guild":["Places","Raven lodge","The carved raven faces the landing lights. Hunters pick up local work here before heading north into the fen."],
 "crown-beacon":["Technology","Bloom finder","Defeat five moths to grow a bloom. The hanging lamps show the current count. The lens points to the nearest unopened bloom."],
 "crown-stores":["Places","Supply roost","The freight clerk on the high bridge and the wharf below draw from one store of provisions."],
 "crown-cap":["Flora","Moon shelf","Teal fans thrive on the damp side of the old trees. Their amber fringes mark the entrance to the rope bridges."],
 "table-lens":["Technology","Horizon telescope","The fork carries a twin brass drive. Its split roof turns with the lens as the crew plots a new heading."],
 "table-bloom":["Flora","Lantern orchid","A ring of amber pollen sits inside each violet flower. The folded leaves hold a pool of condensed mist."],
 "table-rays":["Wildlife","Ribbon ray nursery","The young turn by folding one wing and trailing their long tails. Adults gather off the basalt pier at Table Isle."],
 "table-slides":["Places","Table field laboratory","The staff preserve field samples in sealed tubes. The laboratory and the waterfront ship from the same stock."],
 "meridian-hall":["Places","Meridian Council","The three regions share a hall above the prism caverns. The registrar at the centre posts local missions."],
 "meridian-records":["Places","Survey archives","The north gallery stores reports from the Confederation. Survey files leave on the same freight ledger as the quay."],
 "meridian-flags":["Places","Embassy walk","The number of rays identifies each region. Ask a delegate about the islands, their exports and the route home."],
 "meridian-orrery":["Technology","Tidal orrery","Three intersecting rings mark the founding regions. Follow the northern pool to the archives or the southern one to the delegations."],
 "iris-pier":["Places","Iris express","Pier 04 links Meridian Rift and Glass Atoll. The fare covers the trip home. Your ship waits where you parked it."],
 "atoll-clock":["Places","Tide clock","This clock keeps Glass Atoll time. Residents set out from home at different hours and return by the two canal bridges."],
 "atoll-cafe":["Places","Canal cafe","Look for the green awning on the west bank. The morning delivery comes across the high bridge from the bakehouse."],
 "atoll-oven":["Places","Glass bakehouse","The striped counter shares its stock with the freight quay. The bakers set aside orders before offering loaves for collection."],
 "cinderhorn":["Wildlife","Cinderhorn","A broad-eared grazer with ivory horns and a warm copper coat. Ember Isle herders ring the eastern bell before milking."],
 "rillwool":["Wildlife","Rillwool","Its crimped fleece holds air against the cold wind on the spurs. The western bell draws the flock to fresh hay."],
 "ember-dairy":["Places","Ember Hill Dairy","The herders pack milk and wool together. Laboratory supplies from the port keep the dairy running at full capacity."],
 "duskbrush":["Wildlife","Duskbrush","A russet brush-tail of the orchards. Walk slowly to watch it feed. In Vesper it follows lantern moths to newly pollinated flowers."],
 "goldwing":["Wildlife","Goldwing","A ground bird with gold markings. Flocks gather around fresh seed. When the orchard stirs they also visit the conservatory."],
 "glass-ribbon":["Wildlife","Glass ribbon","A sinuous hunter from the marshes, mesas and glass reefs. Its bands break up its outline as it moves."],
 "dew-weaver":["Wildlife","Dew weaver","Look in forests, volcanic soil and reefs."],
 "veilfin":["Wildlife","Veilfin","A hovering reef fish of Brine Cathedral. Sailfins loosen the rich coral spores that sustain it."],
 "vesper-ark":["Places","Vesper Conservatory","An empty orchard suspended in Cinder Drift. Its three garden levels face independent solar vanes."],
 "vesper-ark-flora":["Flora","Sundrop","The flowers unfurl as light returns to the gallery. Nectar collects at the tips of their luminous petals."],
 "vesper-ark-fauna":["Wildlife","Lantern moth","A pair of glowing feelers leads this pollinator from flower to flower. The moths gather at a lit perch."],
 "brine-ark":["Places","Brine Cathedral","Four reef terraces surround the ribs of an abandoned tide engine in Stillwater Fold."],
 "brine-ark-flora":["Flora","Bell coral","The branching cups open when the lock restores the current. Bright tips lure small sailfins."],
 "brine-ark-fauna":["Wildlife","Sailfin","Ribbon tails trail behind broad fins. Sailfins feed around coral in the sheltered field of the cathedral."],
 "heart-meridian-engine-0":["Technology","Meridian heart","Inside the dial, a second clock measures the separation of the floating bridge segments. The fixed arc is its reference."],
 "heart-inverted-archive-0":["Technology","Archive solar heart","Two chambers nest in one mark on the dial. Their bridge plates drift into alignment in opposite directions."],
 "heart-inverted-archive-1":["Technology","Archive lunar heart","The last wheel keeps turning while the span is broken. Its rim carries a path back to the moon dial."],
 "dial-meridian-engine-0":["Technology","Meridian sun dial","The two stairs land on different faces of the engine. The gold hand always points back to the first axis."],
 "dial-inverted-archive-0":["Technology","Archive sun dial","Every step in this dial has a matching step on the other side of the fold."],
 "dial-inverted-archive-1":["Technology","Archive moon dial","The upper and lower terraces appear in the same reflection. Here, height runs in circles."],
 "echo-script":["Field signs","Archive tablets","Rows of missing strokes recur on opposite walls. These tablets once indexed a street by the sound of each crossing."],
 "echo-chime":["Technology","Suspended chime","Five chimes hang on the upper landing. There is no striker. Each pipe resonates when the broken dial turns through the field."],
 "echo-tide":["Field signs","Glass tide","A moving trace of a harbour at low tide. In the reflection, a second street climbs past the edge of the suspended city."],
 "echo-noon":["Field signs","Lost noon","The last imprint in the kiln district records two shadows moving in opposite directions beneath the meridian."],
 "fold-meridian-engine":["Field signs","Meridian axis","A ring the width of a doorway holds a sequence of bridges. The lattice fixes a different down direction for each crossing."],
 "fold-inverted-archive":["Field signs","Inverted memory","The archive stores directions as well as records. A floor is a wall in the next chamber, and the ceiling carries a lighter field."],
 "meridian-engine":["Field signs","Meridian Engine","An escapement without a clock. Each suspended orbit takes its impulse from the deck beneath it. The last closes the distance back to the dock."],
 "inverted-archive":["Field signs","Inverted Archive","The vault hangs from the void. Its tablets remember pairs of signs in the order they first received light. Reconnect them to fold the last hall into the first."],
 "echo-bells":["Field signs","Copper chorus","Each copper fleck carries the last note of a vanished crossing. The pattern preserves the connections between the older streets."],
 "spring-eye":["Places","Spring eye","Under the floating sea a second water table collects in the rock. The bright ring marks the warm upwelling at the edge."],
 "lantern-cap":["Flora","Lantern cap","The glowing gills of this colony feed on mineral seepage. Pale young caps hug the rock near the damp shore."],
 "choir-stone":["Minerals","Choir stone","A fan of hollow mineral tubes at the far end of the chamber. Its tone rises as water fills the lower pipes."],
 "root-geode":["Minerals","Resonant geode","Pale crystals line the inner walls of a hollow shelf. Follow the low, luminous seam to the far opening."],
 "sky-well":["Places","Sky well","Water gathers at a root junction and feeds the reservoir below. This open trail bypasses the grotto."],
 "heart-tree":["Flora","Heart tree","The oldest tree grows on the highest shelf. Its braided roots carry water between floating outcrops."],
 "crown-bud":["Flora","Everbloom","Five fallen moths feed a new bud. Break its shell near your crew. Nectar restores health, pollen restores mana and resin restores shields automatically when low on Crown Isle."],
 "crown-moth":["Wildlife","Crown silkmoth","Swarming nectar feeders. Step out of the bright circle before their wings close. The harbour by the landing pad is sheltered."],
 "orchard-water":["Field signs","Lagoon water","The shore sampler records a fresh reading of suspended material from the lagoon."],
 "orchard-sand":["Minerals","Beach sand","The sediment tray separates dark grains from the pale beach sand."],
 "orchard-pollen":["Flora","Orchard pollen","The pollen trap records what the wind carried from the flowering orchard."],
 "veil-ray":["Wildlife","Veil ray","Prism Shoal's large field glider transmits a low, paired harmonic call."],
 "lantern-calf":["Wildlife","Lantern calf","A small field glider near Lantern Biostation. Its paired call is higher than the adult ray's."],
 "reedhare":["Wildlife","Reedhare","Grazes between feeding patches and seeks cover in reeds when startled."],
 "herd-trail":["Field signs","Herd tracks","Follow fresh prints in the direction shown. Aim Pulse at an extra adult for wild steak. Guardians and calves are protected. The herd recovers while feeding."],
 "hunter-trail":["Field signs","Hunting trail","A trail from a den may end in an ambush. Stand by a threatened nest or burrow until the hunter retreats to protect its food stores."],
 "reedhare-prints":["Field signs","Reedhare tracks","Look for paired prints. Scan an individual track to read its freshness and the animal's heading."],
 "microscope":["Technology","Field microscope","The biostation keeps reference slides here. Compare scale impressions from the orchard fish survey."],
 "core-scanner":["Technology","Core scanner","Cinder Exchange uses this station to examine ore cores from Kiln Caldera."],
 "orrery":["Technology","Route orrery","The moving display at Wayfarer House charts the route to Glass Atoll."],
 "orchard-pier":["Places","Echo Orchard fishing pier","Reeds shelter small shoals near the pier. Cast beyond the shelf for copper loach."],
 "table-pier":["Places","Table Isle fishing pier","Basalt marks the deep inlet. Ribbon rays take the bait beyond the shallows."],
}

static func entry(key:String) -> Array:
 if ENTRIES.has(key):
  var rig=Species.LABELS.find_key(key)
  if rig!=null:
   var row:Array=ENTRIES[key].duplicate()
   row[2]+=" "+Species.habits(rig)
   return row
  return ENTRIES[key]
 if Species.KINDS.has(key):return Species.entry(key)
 if key.begins_with("dig-"):return preload("res://scripts/egregore_regions.gd").clusters.entries.get(key,[])
 if key.begins_with("instrument-"):
  for marker:Dictionary in preload("res://scripts/egregore_regions.gd").frontier.markers.values():
   if marker.key==key:return marker.entry
 if Fish.SPECIES.has(key):
  return ["Wildlife",Fish.SPECIES[key][0],Survey.NOTES.get(key,"A broad, ribbon-tailed ray found in the deeper water off Table Isle.")]
 var i:=Garden.PLANTS.find(key)
 if i>=0:return ["Flora",Garden.NAMES[i],"The refinery extracts "+Garden.COLORS[i]+" pigment from this flower."]
 i=Mine.ORES.find(key)
 if i>=0:return ["Minerals",key.capitalize(),"The refinery processes this ore into "+Mine.METALS[i]+"."]
 return []

# Keep extraction, pickup receipts and hold labels on the same recipe.
static func product(key:String) -> String:
 var ore:=Mine.ORES.find(key)
 if ore>=0:return Mine.METALS[ore]
 var flower:=Garden.PLANTS.find(key)
 return str(Garden.COLORS[flower]).capitalize() if flower>=0 else ""

static func use_note(key:String) -> String:
 var result:=product(key)
 if key in Mine.ORES:return "Make %s at the refinery. Load the cartridge into the fabricator."%result
 if key in Garden.PLANTS:return "Extract %s dye at the refinery. Use the cartridge in the fitting room."%result
 return ""

static func technique(key:String) -> String:
 if key in Mine.ORES:return "Approach the vein. Fire the cutter as it crosses each of the three rings."
 if key in Garden.PLANTS:return "Approach the patch. Pick two open flowers with pollen and leave the closed buds."
 return ""

static func cargo_note(group:String,key:String) -> String:
 match group:
  "Samples":return use_note(key)
  "Cartridges":return "Load this material in the fabricator to make items from your blueprints."
  "Colours":return "Choose a piece of clothing and apply this colour in the fitting room."
  "Blueprints":return "Select this plan in the fabricator to see the materials and print time."
  "Clothing":return "Change into this piece at the fitting room on the upper deck."
  "Ingredients":return "Check the galley for recipes that use this ingredient."
  "Equipment":return "Choose Systems → Outfitting at the ship computer to fit this kit."
 return ""
