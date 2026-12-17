# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Field guide and habitat generator share stable, save-safe keys. Each row
## describes a local population, not an individual coat or a quest reward.
const Gene=preload("res://addons/avatar/fauna/genome.gd")
const LABELS={
 "fox":"duskbrush","crow":"goldwing","snake":"glass-ribbon",
 "spider":"dew-weaver","fish":"veilfin"}
const PLACES={
 "orchard":"orchards","autumn":"amber groves","reed":"reed marshes",
 "steppe":"ochre mesas","ember":"ash calderas","prism":"glass reefs",
 "fen":"the drowned forest","canopy":"hanging gardens","reef":"coral nurseries"}
# Habitat, body plan, size, coat, accent, observation.
const KINDS={
 "pearpuff":["orchard","hare",.71,"e6a673","96f3ad","The pale ears tip forward just before a hop."],
 "pip-skink":["orchard","skink",.79,"5ab572","ffbb45","Its short legs carry a long, fruit-coloured tail."],
 "honey-loop":["orchard","coil",.84,"e89132","ffeb8b","Count the bright rings rippling behind its head."],
 "petal-bee":["orchard","bee",.86,"ffb640","ffda98","The stripes stay level as its clear wings beat."],
 "applecrest":["orchard","chick",.90,"df5948","9de077","A leaf-like crest bobs above its short beak as it pecks."],
 "orchard-wisp":["orchard","spore",.72,"bc638a","ffec91","Drifting spores orbit a living cap."],

 "bracken-fawn":["autumn","stag",1.09,"b26340","ffbc4c","Forked antlers grow above a pair of soft, swivelling ears."],
 "copper-sail":["autumn","sail",.91,"cd602d","ffb834","The fan along its back folds into a long tapering tail."],
 "maple-hood":["autumn","hood",.86,"b64339","ffa960","It wears a wide collar the colour of fallen leaves."],
 "silk-lantern":["autumn","moth",1.02,"ab4f52","ffd288","A second pair of wings fans out below the first."],
 "acorn-owl":["autumn","owl",1.07,"9b603e","ffd57c","Its ear tufts turn with its head while its feet stay planted."],
 "dapple-drift":["autumn","bell",.89,"ea833c","f7e580","A little floating bell trails a fringe of soft feelers."],

 "rushback":["reed","shell",.96,"538746","cbe881","The domed shell rises above the stems as it grazes."],
 "pool-frill":["reed","gill",1.06,"44959a","ff90ad","Six feathery gills wave beside its cheeks."],
 "rush-knot":["reed","tassel",.93,"498369","c6e859","Follow the nodding lure at the very end of the tail."],
 "rain-darner":["reed","darter",1.01,"267eac","7ffad4","A long abdomen balances two pairs of narrow wings."],
 "shell-stilt":["reed","wader",1.06,"699ba3","ffa25e","It bends its long neck to probe the reeds."],
 "reed-skipper":["reed","kite",.83,"528c83","acffb1","Paired fins carry this flat grazer over marsh grass."],

 "crag-curl":["steppe","ram",1.19,"cf9350","ffe1a1","A pair of heavy curled horns frames the face."],
 "sun-bib":["steppe","frill",.94,"f0992f","ec5632","Look for the bright rays around its throat."],
 "sand-crown":["steppe","horn",1.07,"b57c45","ffe387","A pair of swept horns breaks the outline of its head."],
 "drum-scarab":["steppe","beetle",1.14,"326997","ffcc6e","Six legs carry a split metallic shell and a forked horn."],
 "dust-runner":["steppe","chick",1.1,"d7814b","ffe979","A striped crest stands out against bare stone."],
 "sun-orbit":["steppe","orb",.94,"bf623e","ffdf79","A small satellite circles the living centre of a tilted ring."],

 "kiln-ram":["ember","ram",1.32,"78425a","ff8146","Its coiled horns have warm, ember-coloured ends."],
 "basalt-sail":["ember","sail",1.28,"504762","ff6436","The dark plates along its back are edged in fire."],
 "coal-knot":["ember","tassel",1.12,"543446","ff7c32","A coal-bright lure bobs at the tip of a dark tail."],
 "forge-bee":["ember","bee",1.13,"ef643d","ffb951","Its broad abdomen is banded like layers of volcanic rock."],
 "ash-diver":["ember","swift",1.12,"734068","ff9c3b","Its long, pointed bill reaches flowers from a hover."],
 "cinder-cap":["ember","spore",1.04,"b44038","ffcc51","Glowing motes circle a red umbrella of living tissue."],

 "quartz-prong":["prism","stag",.96,"5974ad","84f9ff","Blue branching antlers catch the light from the reef."],
 "opal-skink":["prism","skink",1.15,"7663c9","6af1fa","Bright markings continue from its sides to its tail."],
 "mirror-hood":["prism","hood",1.1,"505bc4","77fcf0","Its broad hood is patterned like a mineral fan."],
 "shard-darner":["prism","darter",1.27,"7760c7","95ecff","Glass-coloured wings move in opposing pairs."],
 "lens-owl":["prism","owl",.81,"7165b1","81efff","Watch the tufts above its two pale eye discs."],
 "split-halo":["prism","orb",1.09,"5741a6","69fff6","Its luminous moons rise and fall in a tilted orbit."],

 "bog-puff":["fen","hare",.86,"627b75","a8f893","The ears twitch first when this marsh jumper pauses."],
 "mire-bib":["fen","frill",1.12,"486b68","cf73fc","Violet frills surround a low, long-snouted head."],
 "thorn-knot":["fen","horn",1.24,"395351","c1f26a","Two pale thorns mark the head of this dark crawler."],
 "ghost-silk":["fen","moth",1.3,"574477","7bffd5","Pale eyespots flash on four broad wings."],
 "lantern-stilt":["fen","wader",1.22,"49536c","ffb066","Its orange bill dips between the roots on long legs."],
 "wake-bell":["fen","bell",1.17,"6850aa","64faff","Long luminous tendrils hang just above the undergrowth."],

 "fern-plate":["canopy","shell",.83,"3c977c","e1ef80","A ring of leaf blades grows on its arched shell."],
 "bloom-frill":["canopy","gill",.83,"d66d91","ffdb77","Its pink gills spread like a second set of petals."],
 "vine-loop":["canopy","coil",1.14,"2a8868","ffd579","Pale bands travel in a wave between the blossoms."],
 "pearl-scarab":["reef","beetle",.88,"3f99ab","f1a7fe","Pink horns rise between two glossy wing cases."],
 "tide-swift":["reef","swift",.86,"128ea2","ffb581","The long bill reaches coral without the wings touching it."],
 "coral-skate":["reef","kite",1.21,"625dc1","76f0fb","The entire edge of each fin flexes as it drifts."]
}
# Nursery populations also have an outdoor range. Access never depends on
# rolling a particular relic layout or repeatedly reloading a single tier.
const RANGES={
 "orchard":["bloom-frill"],"autumn":["fern-plate"],"reed":["vine-loop","tide-swift"],
 "prism":["pearl-scarab","coral-skate"],"canopy":["pearpuff","applecrest","silk-lantern"],
 "reef":["pool-frill","rain-darner","mirror-hood"]}
const SETTLERS={
 "orchard":["pearpuff","applecrest"],"autumn":["copper-sail","applecrest"],
 "reed":["rushback","shell-stilt"],"steppe":["sun-bib","dust-runner"],
 "ember":["basalt-sail","ash-diver"],"prism":["opal-skink","tide-swift"],
 "fen":["bog-puff","lantern-stilt"]}
# A second silhouette for selected species within a body plan.
const DISTINCT=[
 "bog-puff","quartz-prong","kiln-ram","fern-plate",
 "opal-skink","basalt-sail","bloom-frill","mire-bib",
 "vine-loop","mirror-hood","coal-knot","thorn-knot",
 "forge-bee","ghost-silk","shard-darner","pearl-scarab",
 "dust-runner","lens-owl","lantern-stilt","tide-swift",
 "cinder-cap","wake-bell","coral-skate","split-halo"]
# A single flight order at both ends of the stream. Existing native colonies
# keep their keys, ancestry and ecology even before the first contact.
const ARRIVALS:=["coral-skate","wake-bell","split-halo","orchard-wisp","reed-skipper","sun-orbit","cinder-cap","dapple-drift"]
const CURRENT_NOTES:={
 "kite":"Carries seeds to a second clearing. Cut the silk before its young are lost.",
 "bell":"Moves through webs to shelter young and strengthen hives.",
 "orb":"Condenses mist. Look for new forage along neighbouring trails.",
 "spore":"Leaves rich soil and feeds nearby hives. Young can get caught in webs."}

static func report(key:String,discovered:bool)->String:
 var origin:="Lumi · Pale Harbour" if discovered else "Unknown current"
 return origin+"   ·   "+CURRENT_NOTES[KINDS[key][1]]+" "+entry(key)[2]

static func entry(key:String)->Array:
 var data:Array=KINDS[key]
 var homes:PackedStringArray=[PLACES[data[0]]]
 for region in RANGES:
  if key in RANGES[region]:homes.append(PLACES[region])
 var note:=""
 for region in SETTLERS:
  var kind:int=SETTLERS[region].find(key)
  if kind<0:continue
  if not homes.has(PLACES[region]):homes.append(PLACES[region])
  note=" Follow the young to a new "+("nest." if kind else "burrow.")
 return ["Wildlife",key.capitalize(),data[5]+" "+habits(data[1])+" Look in "+" and ".join(homes)+"."+note]

static func local_keys(biome:String)->Array:
 var keys:=[]
 for key in KINDS:
  if KINDS[key][0]==biome:keys.append(key)
 keys.append_array(RANGES.get(biome,[]))
 return keys

static func specimen(key:String,diet:String)->Dictionary:
 var row:Array=KINDS[key]
 var size:float=row[2]
 return {"key":key,"rig":row[1],"size":size,"alternate":key in DISTINCT,"diet":diet,"cap":1,
  "pigment":Color(row[3]),"light":Color(row[4]),"shy":2.25/size,
  "basal":.61+.09*size,"motion":.29,"meal":.40*size,"fitness":1.}

static func residents(biome:String,site:String,diet:String)->Array:
 var keys:=local_keys(biome)
 keys.sort_custom(func(a,b):return Gene.unit(site,a)<Gene.unit(site,b))
 return [specimen(keys[0],diet),specimen(keys[1],diet)]

const NOTES={
 "grazer":"Grazes a patch down and fertilises the soil. Heavy grazers can tear a web.",
 "browser":"Browses shoots and carries seeds to another feeding spot, creating cover.",
 "gardener":"Ferries seeds under its shell. The next patch grows a little denser.",
 "stalker":"Chases smaller ground prey. Thick cover gives prey more time to react.",
 "ambush":"Waits for passing prey after a meal. Can catch a web weaver.",
 "burrower":"Hunts from cover at short range, including near spider colonies.",
 "pouncer":"Pounces on insects and spiders. Weaver colonies shrink when it hunts.",
 "basker":"Strips tender growth and leaves rich soil behind.",
 "raider":"Picks through webs without sticking and hunts the weavers.",
 "filter":"Filters spores and returns nutrients to the meadow.",
 "pollinator":"Crosses between blooms, speeding regrowth and attracting small insects.",
 "recycler":"Breaks down litter, restoring even depleted feeding sites.",
 "interceptor":"Intercepts pollinators and floating spores. Can be caught in silk.",
 "sower":"Drops seeds between feeding sites and helps prey find shelter.",
 "disperser":"Carries seeds on the wind, adding food and shelter.",
 "mycelium":"Spreads a living carpet that feeds new growth and hides prey.",
 "condenser":"Returns moisture to every feeding site in the clearing.",
 "nurse":"Moves freely through webs and helps young grow under thicker cover.",
 "weaver":"Catches fliers and ground prey. Each catch thickens the nest. Shoot through silk to free prey."}

static func habits(rig:String)->String:
 return NOTES[preload("res://addons/avatar/fauna/ecology.gd").ROLES[rig]]
