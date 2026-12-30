# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The kitchen takes produce from its own pantry. Every blend can be served,
## even in a brand-new town with no cargo, money or compression module.
const Lang=preload("../game_language.gd")
const Map=preload("../atlas_region_plan.gd")
const Neighbour=preload("../transfers/manifest.gd")
const Shelf=preload("../districts/survey.gd")
const HOUSE:={
 "orchard":["Pear and honey","Blossom leaves","Redcurrant"],
 "autumn":["Baked apple","Maple shoots","Rose hips"],
 "reed":["Melon slices","Reed mint","Water cherries"],
 "prism":["Glassfruit","Silver basil","Blue starberries"],
 "fen":["Marsh plum","Sweet flag","Cloudberries"],
 "steppe":["Wild apricot","Feather grass","Sea buckthorn"],
 "ember":["Roasted fig","Copper thyme","Cinderberries"]
}
const DISH:={
 "orchard":"Orchard turnovers","autumn":"Pumpkin buns","reed":"Rice dumplings",
 "prism":"Crystal wafers","fen":"Reed cakes","steppe":"Millet bread","ember":"Hearth cakes"
}
const FLAVOURS:=["Sweet fruit","Aromatic leaves","Tart berries"]
const TEMP:=[55,72,90]
const HINTS:=["Just warm","Steaming","Near a boil"]
const KEYS:=["fruit","leaves","berry"]
const COMPANY:={
 "council":"Clerk","research":"Weather reader","nursery":"Gardener","range":"Herder",
 "mine":"Miner","fishery":"Net maker","glass":"Glassblower","loom":"Weaver",
 "homes":"Baker","coolant":"Pump keeper","lodge":"Innkeeper","exchange":"Courier"
}
const MEET:={
 "council":"We used to have a seating rota. One packing crate between us.",
 "research":"One sniff of steam from the kettle and I can tell if rain’s coming.",
 "nursery":"Every new neighbour gets a cutting. I start them on the windowsill.",
 "range":"Ring for supper and the whole herd comes down. They think it’s for them.",
 "mine":"We keep the window seat for whoever’s just come off nights.",
 "fishery":"We dry the nets upstairs. Mind the low beam.",
 "glass":"We made these cups from the first clear sand we found.",
 "loom":"Trace the stripes on the tablecloth. Those are the old footpaths.",
 "homes":"First slice goes to whoever knocks at the door. Whoever it is.",
 "coolant":"After dark I can hear the pumps right through these floorboards.",
 "lodge":"Let me count again. That’s three more pilots for breakfast tomorrow.",
 "exchange":"Letters! Made it just in time for supper."
}
const STOVE:={
 "council":"Mind you don’t sit on that crate now. We keep our best cups in it.",
 "research":"My forecast? You put the kettle on, I bring the washing in.",
 "nursery":"See the cutting on the end? First leaf today!",
 "range":"One of them can ring the supper bell herself now. With her nose.",
 "mine":"I watch the hillside from here till the last lamp comes up.",
 "fishery":"Once, a little silver fish dropped out of a net straight into my boot.",
 "glass":"Hold yours up to the light. See the tiny bubble?",
 "loom":"Follow the thread by your thumb and you’ll come to my old front door.",
 "homes":"Does a little tap count? There was a tiny paw print on the door this morning.",
 "coolant":"Leave your spoon in the cup. It’ll tap in time with the pumps.",
 "lodge":"Three more? We’ll have to borrow a chair again.",
 "exchange":"The letter with the crooked little stars. Read that one first."
}
const CHEERS:={
 "orchard":"To the next harvest!",
 "autumn":"To one more golden autumn!",
 "reed":"To the first boat through the reeds!",
 "prism":"To the light we caught in our cups!",
 "fen":"To dry socks on a wet night!",
 "steppe":"To the wind that brings our friends home!",
 "ember":"To the last warm coal in the hearth!"
}
const FLIGHT:="I packed one cup for that flight. Look how many we need now!"
static func t(line:String)->String:return Lang.t(line,"frontier-table")
static func mix(biome:String,flavour:int)->String:return t(HOUSE[biome][flavour])
static func stamp(id:int)->String:
 return Map.VERSION+str(floori(id/6.))+"/"+Map.LABELS[id%6]

static func favourite(id:int,biome:String)->int:
 # Climate influences availability, each household still has its own taste.
 var roll:=(stamp(id)+"/pantry").hash()%10
 if roll<5:return {"orchard":0,"autumn":0,"reed":1,"prism":2,"fen":2,"steppe":1,"ember":1}[biome]
 return (roll-5)%3

static func setting(id:int,flavour:int)->int:
 # On each island the house has a distinct recipe for each blend.
 var order:=(stamp(id)+"/steep").hash()
 return (order+flavour*(1+(order%2)))%3

static func degrees(id:int,flavour:int)->int:return TEMP[setting(id,flavour)]
static func request(id:int,flavour:int)->String:
 var i:=setting(id,flavour)
 return t(HINTS[i])+"  ·  "+str(TEMP[i])+" °C"

static func occupation(entry:Dictionary)->String:
 return entry.get("district",Shelf.COLONIES[entry.habitat.biome])

static func meal(biome:String)->String:return t(DISH[biome])

static func first_taste(id:int,entry:Dictionary,flavour:int)->String:
 var biome:String=entry.habitat.biome
 if flavour==favourite(id,biome):return t("Just the way we make it at home.")
 return t("I’d never have picked that blend. Any chance of another cup?")

