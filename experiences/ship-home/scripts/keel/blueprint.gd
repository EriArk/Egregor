# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A station address and its existing Crown determine three distinct uses
## of the lower ring. Local X points across the deck, +Z out into the lane.
const Crown := preload("../anchorages/crown/crown.gd")
const Biome := preload("../island_biome.gd")
const Island := Crown.Island
const Seed := Island.Generator
const ROOTS := {"prism":Vector2(44,-37.35), "cinder":Vector2(46,-4.35), "sounding":Vector2(54,-12.35)}
# The two settled Atlas v2 basins where terracing changes the B climate.
# Keep the survey small. The native test compares every entry with its live
# region plan so a new atlas need not be generated when mounting a single hub.
const BASINS := ["egregore/atlas-v2/sounding-v1/209/B","egregore/atlas-v2/sounding-v1/211/B"]
# Width, keel depth and reach of the supply house. Dry-country rack carriers
# stack vertically. The fen and reed coasters use broader, shallower cradles.
const CUTS := {"fen": Vector3(1.09,.84,.95), "reed": Vector3(1.04,.88,1.),
	"orchard": Vector3(1.,.91,.98), "autumn": Vector3(.94,1.,.93),
	"ember": Vector3(.86,1.08,.89), "steppe": Vector3(.91,1.04,.97),
	"prism": Vector3(.95,1.01,1.)}
const TRADE := ["seed_vault","freight","survey"]
const WATCH := Vector3(25.6,1.1,-7.2)
const DOOR := 12.4

static func spoke(angle: float, r: float, level: float) -> Transform3D:
	var axes := Basis(Vector3.UP,angle)
	return Transform3D(axes,axes.z*r+Vector3.UP*level)

static func _bearing(family: String, slot: int, hand: float, sample: float) -> float:
	# Three spokes, never the -X apron. Leave the diagonal flues alone and
	# follow the gaps in the inclined meridian and the hydrophone braces.
	var angle := slot*PI*.5
	match family:
		"prism":
			return angle+lerpf(-.19,.14,sample) if slot==1 else angle+lerpf(.07,.32,sample)
		"cinder": return angle+lerpf(-.039,.039,sample)
		_:
			if slot==0: return hand*lerpf(.239,.335,sample)
			return angle+lerpf(-.23,.062 if slot==1 else .22,sample)

static func _part(key: String, pose: Transform3D, reach: float) -> Dictionary:
	return {"key":key,"pose":pose,"reach":reach}

static func plan(entry: Dictionary, family: String) -> Dictionary:
	if entry.get("kind")!="station" or not ROOTS.has(family): return {}
	var address: String = entry.key
	var key := address+"/keel/"
	var crown := Crown.layout(entry,family)
	# Like Crown, use the B island's original coastal survey. Terracing
	# cannot change the local industry or move the berth on a later visit.
	var shore := Island.candidate(address.get_base_dir()+"/B")
	var biome: String = Biome.describe(shore.key,"crown" if shore.key in BASINS else shore.form).biome
	var cargo: int = shore.export
	var shop: int = Crown.WORKS[family].find(crown.works.trim_prefix(family+"_"))
	var primary := posmod(shop+cargo+floori(crown.angle*1.9),3)
	var berth := posmod(primary+int(crown.hand),3)
	var tender := 3-primary-berth
	var bearing := _bearing(family,berth,crown.hand,Seed.sample(key+"fairway"))
	var side: float = crown.hand
	if family=="prism": side = -1. if berth==1 else 1.
	var root: Vector2 = ROOTS[family]
	var radius := 96.2+Seed.sample(key+"berth")*(4.1 if family=="prism" else 8.2)
	var drop := 1.7+Seed.sample(key+"drop")*2.46
	var dock := spoke(bearing,radius,root.y-drop)
	var offset := Vector3(side*WATCH.x,WATCH.y,WATCH.z)
	var watch := dock*Transform3D(Basis.looking_at(Vector3(-offset.x,0,-offset.z)),offset)
	var slip := spoke(bearing,root.x,root.y)
	slip.basis = slip.basis.scaled_local(Vector3(1.,(8.+drop)/10.,(radius-DOOR-root.x)/42.))
	var across := dock*Transform3D(Basis.from_scale(Vector3(side,1.,1.)),Vector3.ZERO)
	var turning := _bearing(family,primary,crown.hand,Seed.sample(key+"workface"))
	var ledge := Vector2(69.,-4.35) if family=="prism" else root
	var yard := spoke(turning,ledge.x,ledge.y)
	var stretch := lerpf(.815,1.,Seed.sample(key+"loft"))
	yard.basis = yard.basis.scaled_local(Vector3(crown.hand,1,1)*stretch)
	var other := _bearing(family,tender,crown.hand,Seed.sample(key+"supply"))
	var service := spoke(other,root.x,root.y)
	service.basis = service.basis.scaled_local(Vector3(-crown.hand,1,1)*CUTS[biome]*lerpf(.76,1.07,Seed.sample(key+"span")))
	var style := family+("_a" if shop in [0,2] else "_b")
	var sections: Array[Dictionary] = [
		_part(style,yard,8400.), _part(TRADE[cargo],service,4100.),
		_part("pier",slip,7400.), _part("berth",dock,7400.),
		_part("bridge",across,2850.), _part("davit",across,1690.),
		_part("lookout",watch,2850.)]
	return {"dock":dock,"watch":watch,"hand":side,"sections":sections,"works":crown.works,
			"cargo":cargo,"biome":biome,"phase":TAU*Seed.sample(key+"shift")}
