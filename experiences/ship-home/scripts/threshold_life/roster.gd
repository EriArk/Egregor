# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local casting is independent of the active captain and the language.
## Keys and occupations also belong to academy_day/voices and the guide.
const Line = preload("../public_line.gd")
const Exchange = preload("../transit_exchange.gd")
const Looks = preload("people/cast.gd")
const HOME := Line.Channel.HOME
const POSTS := {
	"portal":"watch", "reception":"clerk", "clinic":"medic", "dorm":"neighbour",
	"cafe":"classmate", "archive":"historian", "academy":"instructor", "court":"coach",
	"lab":"instruments", "smith":"smith", "range":"marksman", "ring":"blades",
	"yard":"foreman", "quay":"dispatcher", "council":"council", "magic":"guide",
}
const LOCALS := {
	"watch":"relief", "ladle":"cook", "folio":"student", "kite":"student",
	"rivet":"apprentice", "chalk":"scribe", "reed":"newcomer", "cinder":"newcomer",
}

# Role, fitted hair (including its hat), face, clothes, equipment, dye,
# cloth, trim, stature and tempo. Use only pieces already in the common
# wardrobe. These keys never enter the course, manifest or player list.
const CITY := {
	"pipit":  ["post_runner","ladle","ring","deck","satchel","37252b","d94736","ffdf9e",.95,1.15],
	"pear":   ["orchardist","magic","smith","field","apron","e2b782","658337","ecd069",1.02,.92],
	"plume":  ["seed_keeper","archive","clinic","casual","lens","a75838","f7bb77","933d42",.98,1.04],
	"twill":  ["tailor","cafe","reception","staff","scarf","453136","a44571","ffcca9",.97,1.08],
	"larch":  ["caretaker","court","magic","field","tools","ae7256","34526b","99ddc3",1.04,.91],
	"wisp":   ["night_porter","lab","range","watch","radio","e6baca","604381","e9ae72",1.,.95],

	"proof":  ["copyist","range","archive","deck","reader","283b44","6581a6","ebdaa5",1.01,.89],
	"loupe":  ["optician","watch","dorm","field","lens","403733","376c8a","98efe4",.98,.97],
	"coil":   ["simulator_tech","dorm","kite","watch","tools","c76335","dd9439","293d58",1.03,1.06],
	"slate":  ["drafter","reception","lab","casual","satchel","f1ddae","345357","fe997f",.95,1.12],
	"chime":  ["field_student","kite","yard","sport","whistle","b9535c","48b09c","fce982",.99,1.16],
	"lumen":  ["lab_keeper","smith","cafe","flight","radio","30363f","ab5654","d4e8ef",1.02,.94],

	"heron":  ["pond_surveyor","chalk","ring","field","lens","c2dfdd","28736d","f1d9a6",1.01,.90],
	"sorrel": ["gardener","court","reception","staff","apron","482e2c","c67534","b9dc8c",.97,1.07],
	"swift":  ["pacesetter","range","clinic","sport","scarf","d79c59","da4666","fff6d5",1.02,1.18],
	"moss":   ["plant_illustrator","reed","council","casual","reader","72443b","8179b2","c8e48e",.96,.94],
	"elm":    ["groundskeeper","academy","cinder","watch","tools","2d4342","496746","ec9e52",1.03,.99],

	"seal":   ["weigher","magic","watch","staff","reader","644234","bd782b","f7dfbc",1.02,.98],
	"parcel": ["parcel_runner","ladle","chalk","sport","satchel","ae583d","2e879e","dced8c",.97,1.16],
	"tally":  ["checker","dorm","academy","deck","radio","443d46","893a39","f9bd66",1.,1.05],
	"weft":   ["slinger","cafe","smith","flight","tools","292527","ebbc49","405876",1.04,.91],
	"wick":   ["night_sorter","clinic","magic","field","radio","536d75","4e4593","68dee1",.98,.96],

	"flint":  ["welder","court","portal","watch","lens","633a29","a7342a","ffe37f",1.04,.93],
	"ocher":  ["paint_mixer","reception","archive","field","apron","844d32","437682","faa069",.97,1.12],
	"rib":    ["hull_surveyor","range","yard","flight","radio","ddd1af","764456","f1cf93",1.02,1.04],
	"batten": ["lofting_hand","magic","quay","staff","satchel","394963","8c6137","ffad7d",.96,.99],
	"cable":  ["rigger","cafe","lab","field","tools","ba5d37","273f69","f7cd4e",1.035,1.08],
	"spark":  ["crane_spotter","quay","council","watch","radio","482e3e","b76731","a9f4dd",.99,.91],

	"delta":  ["water_tech","lab","chalk","flight","tools","74354d","497ca6","88ecbd",.96,1.1],
	"amp":    ["electrician","archive","reception","field","tools","324448","b6962c","41507e",1.03,.94],
	"reedbed":["filter_tech","watch","cafe","deck","lens","c78f4c","43825d","efbc8f",1.,1.02],
	"fuse":   ["grid_watch","ladle","range","watch","radio","36303e","334262","ef8846",1.015,.96],
}

static func local(id: String) -> Dictionary:
	var post := POSTS.has(id)
	var role: String = CITY[id][0] if CITY.has(id) else (POSTS[id] if post else LOCALS[id])
	return {"id":id, "identity":("academy_day/" if post else "threshold_life/") + id,
			"wanderer":true, "post":post, "role":role}

static func appearance(id: String) -> Dictionary:
	var row: Array = CITY[id]
	var look := Looks.look(row[1])
	var face := Looks.look(row[2])
	for part: String in ["skin","eyes","iris","expression"]:
		look[part] = face[part]
	look.clothes = Looks.KITS[row[3]].duplicate()
	if not look.hat.is_empty():
		look.clothes.append(look.hat)
	look.kit = row[4]
	look.dye = Color(row[5])
	look.fabric = Color(row[6])
	look.trim = Color(row[7])
	look.size = row[8]
	look.tempo = row[9]
	return look

# TransitExchange owns the invitation, the outward seat and the return queue.
# Arrivals set ready = arrival + CHANGE. At shift end ready becomes the time
# the worker joined the homebound queue. Never infer a guest from the clock.
static func ashore(world) -> Dictionary:
	var origin := Line.other(HOME, Line.ALDER)
	var found := {}
	for record: Variant in world.transit.workers:
		if not record is Dictionary:
			return {}
		var row: Dictionary = record
		if row.get("dest") != HOME:
			continue
		if not found.is_empty() or row.size() != 7 or row.get("home") != origin \
				or row.get("site") != HOME or row.get("leg") != -1:
			return {}
		if not row.has_all(["until","ready","paid"]) or row.paid not in [0,1]:
			return {}
		for value: Variant in row.values():
			if not Line.whole(value):
				return {}
		var returning: bool = row.until == -1
		var finish: int = row.ready if returning else row.until
		var landed := finish - Exchange.Service.SHIFT
		if landed <= 0 or landed > world.now or returning != (world.now >= finish):
			return {}
		if not returning and row.ready != landed + Exchange.CHANGE:
			return {}
		var run := Line.service(landed - 1, Line.ALDER)
		if run.origin != origin or run.dest != HOME or run.arrive != landed:
			return {}
		found = row
	return found

static func visitor(row: Dictionary) -> Dictionary:
	var ticket := Exchange.member(row)
	return {"id":ticket.id, "identity":ticket.id, "wanderer":false, "post":false, "role":"fitter",
			"model":ticket.model, "uniform":ticket.uniform}
