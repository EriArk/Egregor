# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Field guide and habitat generator share stable, save-safe keys. Each row
## describes a local population, not an individual coat or a quest reward.
const Gene=preload("res://addons/avatar/fauna/genome.gd")
const Language=preload("game_language.gd")
const LABELS={
 "fox":"duskbrush","crow":"goldwing","snake":"glass-ribbon",
 "spider":"dew-weaver","fish":"veilfin"}
const PLACES={
 "orchard":"orchards","autumn":"amber groves","reed":"reed marshes",
 "steppe":"ochre mesas","ember":"ash calderas","prism":"glass reefs",
 "fen":"the drowned forest","canopy":"hanging gardens","reef":"coral nurseries"}
# Habitat, body plan, size, coat, accent, observation.
const KINDS={
 "pearpuff":["orchard","hare",.71,"e6a673","96f3ad","When those pale ears tip forward, the hop is coming."],
 "pip-skink":["orchard","skink",.79,"5ab572","ffbb45","All that tail, the colour of ripe fruit, on four very short legs."],
 "honey-loop":["orchard","coil",.84,"e89132","ffeb8b","Try counting the bright rings. A ripple starts just behind the head."],
 "petal-bee":["orchard","bee",.86,"ffb640","ffda98","The clear wings are a blur. The stripes stay perfectly level."],
 "applecrest":["orchard","chick",.90,"df5948","9de077","With each peck of the little beak, a leaf seems to nod on its head."],
 "orchard-wisp":["orchard","spore",.72,"bc638a","ffec91","What looks like a halo around the living cap is a little orbit of spores."],

 "bracken-fawn":["autumn","stag",1.09,"b26340","ffbc4c","Under the forked antlers, two soft ears turn this way and that."],
 "copper-sail":["autumn","sail",.91,"cd602d","ffb834","The fan on its back narrows to a fine point at the end of a long tail."],
 "maple-hood":["autumn","hood",.86,"b64339","ffa960","Its wide collar could pass for a fallen maple leaf."],
 "silk-lantern":["autumn","moth",1.02,"ab4f52","ffd288","Watch just below the wings. A second pair opens like a fan."],
 "acorn-owl":["autumn","owl",1.07,"9b603e","ffd57c","Head and ear tufts turn together. The feet haven’t budged."],
 "dapple-drift":["autumn","bell",.89,"ea833c","f7e580","A tiny bell floats past, trailing a fringe of soft feelers."],

 "rushback":["reed","shell",.96,"538746","cbe881","As it grazes, a dome of shell rises above the stems."],
 "pool-frill":["reed","gill",1.06,"44959a","ff90ad","Six gills, soft as feathers, wave beside its cheeks."],
 "rush-knot":["reed","tassel",.93,"498369","c6e859","That nodding lure is the very tip of its tail."],
 "rain-darner":["reed","darter",1.01,"267eac","7ffad4","Two pairs of slender wings, balanced by a long abdomen."],
 "shell-stilt":["reed","wader",1.06,"699ba3","ffa25e","A bend of that long neck sends its bill deep into the reeds."],
 "reed-skipper":["reed","kite",.83,"528c83","acffb1","A pair of fins lifts this flat grazer clear of the marsh grass."],

 "crag-curl":["steppe","ram",1.19,"cf9350","ffe1a1","Two heavy horns curl down either side of its face."],
 "sun-bib":["steppe","frill",.94,"f0992f","ec5632","Look under the chin for a little sunburst of bright rays."],
 "sand-crown":["steppe","horn",1.07,"b57c45","ffe387","Even in silhouette you can see the two horns swept back from its head."],
 "drum-scarab":["steppe","beetle",1.14,"326997","ffcc6e","Six legs under a split shell with a metallic sheen. The horn forks at the tip."],
 "dust-runner":["steppe","chick",1.1,"d7814b","ffe979","On bare stone the striped crest gives it away."],
 "sun-orbit":["steppe","orb",.94,"bf623e","ffdf79","A small moon circles a living heart inside a tilted ring."],

 "kiln-ram":["ember","ram",1.32,"78425a","ff8146","Follow the curl of either horn right to the tip. There’s a coal still burning, or so it looks."],
 "basalt-sail":["ember","sail",1.28,"504762","ff6436","Each dark plate on its back has a thin rim the colour of flame."],
 "coal-knot":["ember","tassel",1.12,"543446","ff7c32","An ember dances in the ash. Look closely and you’ll see the dark tail working the lure."],
 "forge-bee":["ember","bee",1.13,"ef643d","ffb951","The bands on that plump belly could have been cut from the rock of the crater wall."],
 "ash-diver":["ember","swift",1.12,"734068","ff9c3b","It hangs in the air above a flower. Only the tip of that long bill dives in."],
 "cinder-cap":["ember","spore",1.04,"b44038","ffcc51","A few sparks keep circling the same red parasol. Both the parasol and the sparks are alive."],

 "quartz-prong":["prism","stag",.96,"5974ad","84f9ff","Light off the reef runs up the blue antlers to the last little fork."],
 "opal-skink":["prism","skink",1.15,"7663c9","6af1fa","Where does the tail begin? The bright pattern runs straight on from the flanks."],
 "mirror-hood":["prism","hood",1.1,"505bc4","77fcf0","Its hood opens into a fan, each fold picked out like a facet in cut stone."],
 "shard-darner":["prism","darter",1.27,"7760c7","95ecff","One pair of glassy wings comes up just as the other goes down."],
 "lens-owl":["prism","owl",.81,"7165b1","81efff","Two pale discs give it a scholarly air. Then you notice the tufts sticking up above them."],
 "split-halo":["prism","orb",1.09,"5741a6","69fff6","Its bright little moons dip low on one side of their orbit and climb high on the other."],

 "bog-puff":["fen","hare",.86,"627b75","a8f893","Between hops it can sit perfectly still. The ears always give in first."],
 "mire-bib":["fen","frill",1.12,"486b68","cf73fc","It carries its head low, the long snout poking out of a violet ruff."],
 "thorn-knot":["fen","horn",1.24,"395351","c1f26a","Two pale thorns are moving together. That’s the head. The rest is dark and very close to the ground."],
 "ghost-silk":["fen","moth",1.3,"574477","7bffd5","For a moment you feel watched. Pale eyes wink from four broad wings."],
 "lantern-stilt":["fen","wader",1.22,"49536c","ffb066","Those long legs straddle the roots with ease. The orange bill goes fishing in the gaps."],
 "wake-bell":["fen","bell",1.17,"6850aa","64faff","The long threads of light hanging from the bell almost brush the tops of the shrubs."],

 "fern-plate":["canopy","shell",.83,"3c977c","e1ef80","A whole wreath of leaves goes by, growing out of a small domed shell."],
 "bloom-frill":["canopy","gill",.83,"d66d91","ffdb77","Among the flowers its pink gills look like an extra row of petals."],
 "vine-loop":["canopy","coil",1.14,"2a8868","ffd579","A ripple of pale bands passes between the blossoms. Try to follow just one band."],
 "pearl-scarab":["reef","beetle",.88,"3f99ab","f1a7fe","Look between the glossy wing cases for a glimpse of pink horn."],
 "tide-swift":["reef","swift",.86,"128ea2","ffb581","The bill is just long enough to reach the coral without grazing it with a wing."],
 "coral-skate":["reef","kite",1.21,"625dc1","76f0fb","It seems to drift until you see the wave running all the way along each fin."]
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
 "kite":"It can carry seeds a whole clearing away. Watch the little ones for snags. A quick cut through the silk can save them.",
 "bell":"You can tell when one of these little bells has come through. The hives nearby are stronger for the visit.",
 "orb":"It draws water out of the mist. Watch for fresh grazing along the trails nearby.",
 "spore":"It feeds the hives nearby and leaves the earth richer. Its young sometimes get tangled in silk."}

static func t(source:String)->String:
 return Language.t(source,"field-species")

static func report(key:String,discovered:bool)->String:
 var origin:=t("Lumi · Pale Harbour" if discovered else "Unknown current")
 return origin+"   ·   "+t(CURRENT_NOTES[KINDS[key][1]])+" "+entry(key)[2]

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
  note=" "+t("Follow the young to their new nest." if kind else "Follow the young to their new burrow.")
 # Deduplicate the original habitats before giving each locale its own phrasing.
 var range_text:=t(homes[0])
 if homes.size()==3:
  range_text=t("%s, %s and %s")%[range_text,t(homes[1]),t(homes[2])]
 else:
  for i in range(1,homes.size()):
   range_text=t("%s and %s")%[range_text,t(homes[i])]
 var title:=key.capitalize() if Language.current()=="en" else t(key.left(1).to_upper()+key.substr(1))
 return ["Wildlife",title,t(data[5])+" "+habits(data[1])+" "+t("Look in %s.")%range_text+note]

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
 "grazer":"Crops the grass close and manures the patch. A heavy grazer can walk right through a web.",
 "browser":"Nibbles the shoots here, drops the seeds at the next feeding ground. New cover grows there.",
 "gardener":"Seeds travel under the shell. The next patch grows a little thicker for it.",
 "stalker":"Runs down smaller animals on the ground. In thick cover they get a moment longer to dodge.",
 "ambush":"After a meal it waits for prey to come to it. Even a web weaver can end up on the menu.",
 "burrower":"Strikes from cover at close range, sometimes right beside a spider colony.",
 "pouncer":"Springs on insects and spiders. Where it hunts, the colonies of weavers dwindle.",
 "basker":"Strips the tender shoots bare. The soil is richer after it feeds.",
 "raider":"Picks a path through sticky threads without getting caught. It’s hunting the weavers.",
 "filter":"Strains out drifting spores and returns their nutrients to the meadow.",
 "pollinator":"Flits from bloom to bloom. Flowers grow back sooner and small insects come to visit.",
 "recycler":"Breaks down fallen litter. Even a patch grazed bare can feed the herd again.",
 "interceptor":"Snatches pollinators and spores in flight. A strand of silk can catch it in turn.",
 "sower":"Seeds spill along the paths between feeding grounds. Small prey can hide in what sprouts.",
 "disperser":"Rides the wind with a cargo of seeds. Where they land, food and shelter grow.",
 "mycelium":"Spreads a living carpet underfoot. It feeds the next crop and hides small prey.",
 "condenser":"Brings moisture back to every feeding patch in the clearing.",
 "nurse":"Goes straight through webs. Under its care the cover grows thicker and the young grow up sheltered.",
 "weaver":"Catches prey on the wing and on the ground. Every catch thickens the nest. Shoot through the silk to free a captive."}

static func habits(rig:String)->String:
 return t(NOTES[preload("res://addons/avatar/fauna/ecology.gd").ROLES[rig]])
