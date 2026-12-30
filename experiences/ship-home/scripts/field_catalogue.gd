# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Species=preload("field_species.gd")
const Language=preload("game_language.gd")
const Garden=preload("res://scripts/botanical_garden.gd")
const Mine=preload("res://scripts/ore_outcrop.gd")
const Fish=preload("res://scripts/shore_catch.gd")
const Survey=preload("res://scripts/orchard_survey.gd")
const CATEGORIES=["All entries","Wildlife","Flora","Minerals","Field signs","Technology","Places"]
const ENTRIES={
 "herd-spring":["Places","Herd spring","On hot afternoons, watch for rings on the shallows. Stand well back and you can see the whole herd coming down the low trails to drink."],
 "rain-bower":["Flora","Rain bower","One fan of leaves overlaps the next, all the way across the roof. The herd sleeps here and sits out downpours, unless something sends it running."],
 "sun-cup":["Flora","Sun cup","In full sun the coral petals spread wide. Watch a cup near the spring for visiting insects before thick clouds close it up again."],
 "moon-lace":["Flora","Moon lace","Just as the bees turn in, the violet petals loosen. Lantern moths have the night shift."],
 "rain-bell":["Flora","Rain bell","A shower opens the blue bud. In a downpour the little visitors hurry back to the hive, but the next crop gets a good soaking."],
 "crown-raven":["Wildlife","Canopy raven","Look up from the brass perch. Two amber eyes have been watching you cross the bridge. There’s a raven on guard at the lodge, one at the Watch tree and one at the Supply roost."],
 "crown-guild":["Places","Raven lodge","The carved raven looks straight into the landing lights. Hunters stop under its beak to take a local contract before heading north into the fen."],
 "crown-beacon":["Technology","Bloom finder","The lamps on the Watch tree count the moths the hunters bring down. On the fifth, the lights go out and a bud grows. The lens turns to the nearest bud still closed."],
 "crown-stores":["Places","Supply roost","Ask the quartermaster on the high bridge how many sacks are left. The clerk down on the wharf will give you the very same number. Same sacks."],
 "crown-cap":["Flora","Moon shelf","Find the damp side of an old trunk and look for blue-green fans with amber fringes. The rope bridges start there."],
 "table-lens":["Technology","Horizon telescope","When the crew plots a new heading, watch the two brass drives in the fork. The lens swings round and takes both halves of the roof with it."],
 "table-bloom":["Flora","Lantern orchid","Inside each violet bloom, a ring of amber pollen. Part the folded leaves below and there’s a tiny pool where the mist has settled."],
 "table-rays":["Wildlife","Ribbon ray nursery","A young ray folds one wing to turn. Its long tail is still drawing the curve when the body is already straight. The adults gather off the basalt pier at Table Isle."],
 "table-slides":["Places","Table field laboratory","The lab seals each field sample in a tube. Order a shipment here or down on the waterfront and the tubes come off the same shelf."],
 "meridian-hall":["Places","Meridian Council","Three regions meet under one roof above the prism caverns. For work close to home, make for the middle of the hall. That’s where the registrar posts local missions."],
 "meridian-records":["Places","Survey archives","Reports from all over the Confederation end up in the north gallery. A survey file sent from here gets a line in the very same freight book as a crate on the quay."],
 "meridian-flags":["Places","Embassy walk","Count the rays on a banner to tell which region sent the delegate. Ask about the islands back home, what goes into the holds of outbound ships and how to get there."],
 "meridian-orrery":["Technology","Tidal orrery","Three rings cross here, one for each founding region. Walk along the north pool for the archives. Along the south pool you’ll meet the delegations."],
 "iris-pier":["Places","Iris express","Pier 04, Meridian Rift to Glass Atoll. Leave your wallet in your pocket on the way back. One fare covers both legs, and your ship waits where you left it."],
 "atoll-clock":["Places","Tide clock","Set your watch by this clock for local time on Glass Atoll. Everyone seems to leave the house at a different hour, but they all come home across the two canal bridges."],
 "atoll-cafe":["Places","Canal cafe","Follow the morning bread across the high bridge from the bakehouse. It goes straight to the green awning on the west bank."],
 "atoll-oven":["Places","Glass bakehouse","First the bakers put aside every loaf that’s spoken for. What’s left is yours to collect at the striped counter, from the same stock the quay ships out."],
 "cinderhorn":["Wildlife","Cinderhorn","The eastern bell on Ember Isle rings just before milking. Watch for broad ears among the ivory horns and a sea of coppery backs."],
 "rillwool":["Wildlife","Rillwool","The wind cuts across the ridges, but each curl of fleece traps a pocket of warm air. The western bell brings the flock in for fresh hay."],
 "ember-dairy":["Places","Ember Hill Dairy","Milk and wool leave the hill in the same shipment. To keep the dairy at full tilt, the herders need lab supplies coming up from the port."],
 "duskbrush":["Wildlife","Duskbrush","Go softly through the orchard and you may catch that russet brush bobbing at a meal. In Vesper, follow the fox following the lantern moths to a freshly pollinated flower."],
 "goldwing":["Wildlife","Goldwing","Fresh seed brings a flock down to the ground, gold flecks bobbing in the grass. Once the orchard stirs, look for them in the conservatory too."],
 "glass-ribbon":["Wildlife","Glass ribbon","In the marshes, on the mesas and out on the glass reefs, try tracing this hunter from head to tail. One twist and the bands break up the outline."],
 "dew-weaver":["Wildlife","Dew weaver","Look for a thread stretched low across your path. This spider spins in the woods, on volcanic ground and even out on the reefs."],
 "veilfin":["Wildlife","Veilfin","It hangs almost still above the reef in Brine Cathedral. The sailfins do the stirring, shaking loose the rich coral spores it lives on."],
 "vesper-ark":["Places","Vesper Conservatory","An empty orchard hangs in Cinder Drift. You can let the sun into one of its three gardens and leave the other two in the dark. Each level has its own vane."],
 "vesper-ark-flora":["Flora","Sundrop","Let light back into the gallery and the flowers uncurl. The bright bead at the tip of a glowing petal is nectar."],
 "vesper-ark-fauna":["Wildlife","Lantern moth","Two pinpricks of light travel from flower to flower. Those are the feelers of a moth carrying pollen. At a lit perch you can see a whole gathering of them."],
 "brine-ark":["Places","Brine Cathedral","Count four terraces of reef in Stillwater Fold. The ribs rising through the middle belong to a tide engine long since abandoned."],
 "brine-ark-flora":["Flora","Bell coral","Release the tide lock and the current opens the cups along each branch. Soon there are little sailfins nosing round the bright tips."],
 "brine-ark-fauna":["Wildlife","Sailfin","A sweep of broad fins and a ribbon of tail comes streaming after. Inside the cathedral’s sheltered field the shoal feeds among the coral."],
 "heart-meridian-engine-0":["Technology","Meridian heart","There’s a second clock inside the dial. It measures the gaps between the floating sections of bridge. Read it against the one arc that never moves."],
 "heart-inverted-archive-0":["Technology","Archive solar heart","A single notch on the dial can hold two chambers. When it does, the bridge plates in the second swing into line the other way round."],
 "heart-inverted-archive-1":["Technology","Archive lunar heart","Even with the bridge in pieces the last wheel keeps turning. Follow its rim and you can walk all the way back to the moon dial."],
 "dial-meridian-engine-0":["Technology","Meridian sun dial","Take the other stair and you’ll come out on a different face of the engine. From either side, the gold hand points back to the first axis."],
 "dial-inverted-archive-0":["Technology","Archive sun dial","Count the steps around this dial. Across the fold you’ll find a twin for every one."],
 "dial-inverted-archive-1":["Technology","Archive moon dial","The upper terrace and the lower one fit in a single reflection. Climb high enough here and height itself comes round again."],
 "echo-script":["Field signs","Archive tablets","A whole row of strokes is missing. On the opposite wall the gaps fall in exactly the same places. Once, you could look up a street here by the sound of its crossings."],
 "echo-chime":["Technology","Suspended chime","Five pipes hang above the landing upstairs. Look as long as you like, you won’t find a striker. The broken dial sets each pipe singing as it turns through the field."],
 "echo-tide":["Field signs","Glass tide","The harbour is caught at low tide, still moving. In its reflection another street climbs on past the very edge of the hanging city."],
 "echo-noon":["Field signs","Lost noon","The kiln district left one last impression of noon. Beneath the meridian, two shadows set off in opposite directions."],
 "fold-meridian-engine":["Field signs","Meridian axis","A whole succession of bridges fits inside a ring the width of a door. At every crossing the lattice decides anew which way is down."],
 "fold-inverted-archive":["Field signs","Inverted memory","The archive files directions alongside its records. Step into the next chamber and the floor is a wall. Up on the ceiling the pull is gentler."],
 "meridian-engine":["Field signs","Meridian Engine","The escapement is here. Where’s the clock? Each hanging orbit gets a push from the deck below. The last one brings the dock within a step."],
 "inverted-archive":["Field signs","Inverted Archive","The vault hangs from empty space. Its tablets remember which pairs of signs first caught the light, and in what order. Link them in that order and the last hall folds into the first."],
 "echo-bells":["Field signs","Copper chorus","Each fleck of copper holds the last note of a vanished crossing. Put the notes together and you can hear where the old streets used to meet."],
 "spring-eye":["Places","Spring eye","Beneath the floating sea there’s water again, held in the rock. At the edge, a bright ring gives away the spot where warm water wells up."],
 "lantern-cap":["Flora","Lantern cap","The light comes from under the caps, where the gills feed on minerals seeping through the rock. Pale little ones huddle against the damp shore stone."],
 "choir-stone":["Minerals","Choir stone","At the far end of the chamber the rock fans out into hollow pipes. As water climbs the lower pipes, the whole choir sings a little higher."],
 "root-geode":["Minerals","Resonant geode","The ledge is hollow, its walls lined with pale crystals. Keep the glowing seam by your feet in sight and it will lead you to the far opening."],
 "sky-well":["Places","Sky well","Where the roots meet, water pools before draining into the reservoir below. Take the open path past the well to skirt the grotto."],
 "heart-tree":["Flora","Heart tree","The oldest tree has the highest ledge to itself. Follow its plaited roots down to see how water crosses from one floating crag to the next."],
 "crown-bud":["Flora","Everbloom","Five fallen moths feed one bud. Let your crew catch up before you crack the shell. On Crown Isle, a dose kicks in automatically when you run low. Nectar for health, pollen for mana, resin for shields."],
 "crown-moth":["Wildlife","Crown silkmoth","A whole swarm comes for the nectar. See a bright circle underfoot? Get out of it before the wings snap shut. The harbour by the landing pad is safe."],
 "orchard-water":["Field signs","Lagoon water","Hold lagoon water up to the light. The specks that stay afloat are what the shore sampler measures each time."],
 "orchard-sand":["Minerals","Beach sand","The beach looks pale all the way to the water. In the sediment tray, dark grains separate out from the rest."],
 "orchard-pollen":["Flora","Orchard pollen","The orchard is in bloom. The trap keeps a record, grain by grain, of what the wind brings in from the trees."],
 "veil-ray":["Wildlife","Veil ray","Listen for two low notes in harmony over Prism Shoal. That’s the call of the great ray gliding on the field."],
 "lantern-calf":["Wildlife","Lantern calf","Near Lantern Biostation you can hear the same two notes, pitched higher. Look for a little glider where you’d expect a full-grown ray."],
 "reedhare":["Wildlife","Reedhare","A mouthful here, a few hops, another mouthful. One fright and the hare is back under cover in the reeds."],
 "herd-trail":["Field signs","Herd tracks","Scan a fresh track and follow the heading. For wild steak, aim Pulse at an adult that isn’t guarding the herd. Guardians and calves are protected. The herd recovers as it grazes."],
 "hunter-trail":["Field signs","Hunting trail","Tracks leading from a den can end in an ambush. If the hunter is after a nest or burrow, stand guard beside it until the hunter gives up. That’ll save the food inside."],
 "reedhare-prints":["Field signs","Reedhare tracks","The prints come in pairs. Scan just one and you’ll know how fresh it is and which way the hare went."],
 "microscope":["Technology","Field microscope","A scale leaves a print as fine as a fingerprint. Compare the ones from the Echo Orchard fish survey with the reference slides kept here at the biostation."],
 "core-scanner":["Technology","Core scanner","A narrow cylinder of ore brings a slice of Kiln Caldera to Cinder Exchange. This is where the staff scan those cores."],
 "orrery":["Technology","Route orrery","At Wayfarer House you can watch a whole voyage in miniature. The moving model traces the route to Glass Atoll."],
 "orchard-pier":["Places","Echo Orchard fishing pier","Little shoals tuck in among the reeds right by the pier. For copper loach, send the bait past the lip of the shelf."],
 "table-pier":["Places","Table Isle fishing pier","The basalt marks the deep inlet. Get the bait clear of the shallows here and a ribbon ray may take it."],
}

static func t(source:String) -> String:
 return Language.t(source,"field-catalogue")

# Only the display copy gets a local name and description. The category is a lookup key.
static func display_row(source:Array) -> Array:
 return [source[0],t(source[1]),t(source[2])]

# Use the same instrument names and strata as frontier_relic._reading.
static func dig_row(key:String) -> Array:
 const Regions=preload("res://scripts/egregore_regions.gd")
 var sites:Dictionary=Regions.clusters
 var source:Array=sites.entries.get(key,[])
 if source.is_empty() or Language.current()=="en":return source
 var parts:=key.rsplit("-",true,1)
 var site:Dictionary=sites.contacts[sites.keys_list.find(parts[0])]
 var profile:Array=Regions.Clusters.PURPOSES[site.purpose]
 var prefix:String=Regions.Clusters.NAMES[site.sector]+" · "
 var nameplate:=prefix+Language.t(profile[0],"frontier-relic")
 if parts[1]=="core":
  var neighbour:String=Regions.CONTACTS[site.cluster[2]].name
  return [source[0],nameplate,t("The two strata share a field circuit with %s. The short passage returns to the landing pier.")%t(neighbour)]
 var layer:=parts[1].to_int()
 var instrument:=prefix+Language.t(profile[1+layer],"frontier-relic")
 var observation:=Language.t(profile[3+layer],"frontier-relic")
 return [source[0],instrument,t("%s · %d cycles ago. %s")%[nameplate,site.age*100-layer*70,observation]]

static func entry(key:String) -> Array:
 if ENTRIES.has(key):
  var row:=display_row(ENTRIES[key])
  var rig=Species.LABELS.find_key(key)
  if rig!=null:row[2]+=" "+Species.habits(rig)
  return row
 if Species.KINDS.has(key):return Species.entry(key)
 if key.begins_with("dig-"):return dig_row(key)
 if key.begins_with("instrument-"):
  for marker:Dictionary in preload("res://scripts/egregore_regions.gd").frontier.markers.values():
   if marker.key==key:
    var card:=display_row(marker.entry)
    match key:
     "instrument-raincatch-basin":
      card[2]=t("The gauge by the landing pad on Raincatch Basin looks like a comb with just four pale green teeth.")+" "+card[2]
     "instrument-split-choir":
      card[2]=t("Two pale prongs at the edge of the landing pad. From a distance the receiver on Split Choir looks like a tuning fork.")+" "+card[2]
     "instrument-copper-steps":
      card[2]=t("Even the survey post on Copper Steps has steps. Three copper-coloured discs, the smallest on top.")+" "+card[2]
    return card
 if Fish.SPECIES.has(key):
  var note:=t(Survey.NOTES.get(key,"Wide wings, a long ribbon of tail. Cast into deep water off Table Isle or well out into Reedwater Delta."))
  if key=="glassfin":
   note=t("A flash of blue along the flank, then a pale V as the tail flicks away.")+" "+note
  elif key=="loach":
   note=t("At Echo Orchard, look for dark bars across a slender back.")+" "+note+" "+t("In Reedwater Delta, try 12 m. At 14 m the rays take over.")
  return ["Wildlife",Language.t(Fish.SPECIES[key][0],"goods"),note]
 var i:=Garden.PLANTS.find(key)
 if i>=0:
  var flower:String=[
   "On Echo Orchard, count six golden petals round a dusting of pollen.",
   "Five blue-green petals, the colour of glass worn smooth by the tide. Look on Table Isle or in Reedwater Delta.",
   "Eight violet petals make a little star. Look for it in Cinder Garden or on Glass Atoll."][i]
  return ["Flora",Language.t(Garden.NAMES[i],"goods"),t(flower)]
 i=Mine.ORES.find(key)
 if i>=0:
  var ore:String=[
   "The pale seam stands out against rust-red rock on Table Isle, in Meridian Rift and on Ember Isle.",
   "Look for a silver-blue line in dark stone at Cinder Garden or Kiln Caldera."][i]
  return ["Minerals",Language.t(key.capitalize(),"goods"),t(ore)]
 return []

# Keep extraction, pickup receipts and hold labels on the same recipe.
static func product(key:String) -> String:
 var ore:=Mine.ORES.find(key)
 if ore>=0:return Mine.METALS[ore]
 var flower:=Garden.PLANTS.find(key)
 return str(Garden.COLORS[flower]).capitalize() if flower>=0 else ""

static func use_note(key:String) -> String:
 var result:=product(key)
 if key in Mine.ORES:return t("The refinery turns this ore into %s. The cartridge goes in the fabricator.")%Language.t(result,"shore")
 if key in Garden.PLANTS:
  var dye:=result if Language.current()=="en" else Language.t(Garden.COLORS[Garden.PLANTS.find(key)],"shore")
  return t("The refinery draws out the dye called %s. Take the cartridge to the fitting room.")%dye
 return ""

static func technique(key:String) -> String:
 if key in Mine.ORES:return t("Get close to the vein. Fire the cutter as it passes through each ring, three in all.")
 if key in Garden.PLANTS:return t("Get close enough to see the pollen. Pick the two open flowers and leave the buds.")
 return ""

static func cargo_note(group:String,key:String) -> String:
 match group:
  "Samples":return use_note(key)
  "Cartridges":return t("Feed this cartridge into the fabricator to print from your blueprints.")
  "Colours":return t("Pick something to dye in the fitting room, then apply this colour.")
  "Blueprints":return t("Open this blueprint in the fabricator to see what you need and how long the print takes.")
  "Clothing":return t("Try this on in the fitting room on the upper deck.")
  "Ingredients":return t("The galley has recipes that call for this ingredient.")
  "Equipment":return t("Fit this kit at the ship computer under Systems → Outfitting.")
 return ""
