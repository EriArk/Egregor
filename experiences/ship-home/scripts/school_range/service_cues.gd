# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One step for the existing practice ribbon. Coach owns lesson priority,
## glyphs and bearings. Only the live service knows which effects landed.
const Service = preload("../practice_art/service_targets.gd")
const L = preload("../game_language.gd")

const TRAVEL := {
	"range":"Borrow this again at the range",
	"ring":"Borrow this again at the ring"
}
const TOOLS := {
	"bow":{"id":"service_signal","effect":"thread"},
	"crossbow":{"id":"service_signal","effect":"beacon"},
	"beam":{"id":"service_seam","effect":"weld"},
	"ion":{"id":"service_circuit","effect":"bridge"},
	"experimental":{"id":"service_soil","effect":"seed"},
	"whip":{"id":"service_handle","effect":"latch"},
	"chain":{"id":"service_handle","effect":"anchor"}
}
const APPROACH := {
	"service_signal":"8 m lane · Lantern",
	"service_seam":"18 m lane · Cracked plate",
	"service_circuit":"18 m lane · Copper contacts",
	"service_soil":"32 m lane · Planter",
	"service_handle":"Stand by the left banner"
}
const STEPS := {
	"tethered":{"action":"Shoot a thread arrow at the lantern","done":"Signal line secured"},
	"lit":{"action":"Fire a beacon at the lantern","done":"Beacon lit"},
	"sealed":{"action":"Hold the beam on the seam","done":"Seam welded"},
	"powered":{"action":"Bridge the copper contacts","done":"Circuit bridged"},
	"sprouted":{"action":"Shoot a seed into the soil","done":"Seed sprouted"},
	"pulled":{"action":"Hook the red handle","done":"Handle pulled"}
}


static func _hint(text: String, cmd := "", goal := Vector3.INF) -> Dictionary:
	return {"cmd":cmd, "text":L.t(text,"service-cues"), "goal":goal}


static func cue(item: Dictionary, area: String, feet: Vector3, service) -> Dictionary:
	if area not in ["range","ring"] or not feet.is_finite() or item.get("source","loan") != "loan":
		return {}
	var tool: Dictionary = TOOLS.get(item.get("sku",""),{})
	if tool.is_empty() or not service is Object or not is_instance_valid(service) \
			or not service.has_method("state"):
		return {}
	var id: String = tool.id
	var target: Dictionary = Service.TARGETS[id]
	var handle := id == "service_handle"
	# Crossing the boundary returns the loan. Never offer a strike or shot
	# on the wrong ground, or aim the walking arrow at the exposed face.
	var destination := "ring" if handle else "range"
	if area != destination:
		return _hint(TRAVEL[destination],"",target.feet)
	var flag: String = target.effects[tool.effect]
	var step: Dictionary = STEPS[flag]
	var state: Dictionary = service.state(id)
	if state.get(flag,false):
		return _hint(step.done)
	if not Service.at(id,feet):
		return _hint(APPROACH[id],"",target.feet)
	# Fighter maps these two inputs to the alternate action for each family.
	return _hint(step.action,"strike" if handle else "heavy")
