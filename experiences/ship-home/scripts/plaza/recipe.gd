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
 "council":"We used to take turns sitting on a packing case.",
 "research":"I can tell when it will rain by the smell of the kettle.",
 "nursery":"There is a cutting in the window for every new neighbour.",
 "range":"The herd comes down as soon as it hears the supper bell.",
 "mine":"We saved the seat by the window for the night shift.",
 "fishery":"We dry the nets upstairs. Mind the low beam.",
 "glass":"We made these cups from the first clear sand we found.",
 "loom":"The stripes on the cloth are a map of the old paths.",
 "homes":"We keep the first slice for whoever knocks.",
 "coolant":"You can hear the pumps through the floor after dark.",
 "lodge":"Three more pilots are coming for breakfast tomorrow.",
 "exchange":"The letters arrived just in time for supper."
}
const STOVE:={
 "council":"That case holds our best cups now.",
 "research":"I just bring the washing in when you put the kettle on.",
 "nursery":"The one on the end has its first leaf today.",
 "range":"One of them can ring the bell with her nose.",
 "mine":"From here you can see the last lamp come up the hill.",
 "fishery":"A little silver fish fell out into my boot once.",
 "glass":"Hold yours up to the light. See the tiny bubble?",
 "loom":"The thread by your thumb leads to my old house.",
 "homes":"There was a little paw print on the door this morning.",
 "coolant":"The spoons tap along if you leave them in the cups.",
 "lodge":"We will need to borrow a chair again.",
 "exchange":"Read the one with the crooked stars first."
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
const FLIGHT:="I brought one cup on that flight. Look at us now!"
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
 return t("I would never have tried that. Save me another cup.")

