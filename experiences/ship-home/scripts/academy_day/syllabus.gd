# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Ordered by teaching route. Only explicit edges constrain early credit.
## Proof tokens describe the physical result, never the button or screen.
const STEPS = {
	# arrival
	"fall": {"chapter":"arrival", "place":"portal", "proof":"mat_contact", "needs":[]},
	"rise": {"chapter":"arrival", "place":"portal", "proof":"stood_up", "needs":["fall"]},
	"register": {"chapter":"arrival", "place":"reception", "proof":"appearance_confirmed", "needs":["rise"]},
	"stabilize": {"chapter":"arrival", "place":"clinic", "proof":"stable_reading", "needs":["register"]},
	"badge": {"chapter":"arrival", "place":"reception", "proof":"kit_issued", "needs":["stabilize"]},
	# tour
	"harbor": {"chapter":"tour", "place":"quay", "proof":"passenger_line", "needs":["rise"]},
	"contracts": {"chapter":"tour", "place":"council", "proof":"job_inspected", "needs":["rise"]},
	"atlas": {"chapter":"tour", "place":"council", "proof":"neighbor_located", "needs":["rise"]},
	"hull": {"chapter":"tour", "place":"yard", "proof":"frame_number", "needs":["register"]},
	"pin": {"chapter":"tour", "place":"council", "proof":"academy_marked", "needs":["rise"]},
	"clear": {"chapter":"tour", "place":"council", "proof":"route_removed", "needs":["pin"]},
	"repin": {"chapter":"tour", "place":"council", "proof":"route_restored", "needs":["clear"]},
	"reach": {"chapter":"tour", "place":"academy", "proof":"door_reached", "needs":["rise"]},
	# suit
	"equip": {"chapter":"suit", "place":"academy", "proof":"suit_worn", "needs":["rise"]},
	"power": {"chapter":"suit", "place":"academy", "proof":"charge_checked", "needs":["rise"]},
	"tool": {"chapter":"suit", "place":"academy", "proof":"tool_drawn", "needs":["rise"]},
	"jump": {"chapter":"suit", "place":"court", "proof":"lifted", "needs":["rise"]},
	"dash": {"chapter":"suit", "place":"court", "proof":"dashed", "needs":["rise"]},
	"grapple": {"chapter":"suit", "place":"court", "proof":"anchor_tension", "needs":["rise"]},
	"boots": {"chapter":"suit", "place":"court", "proof":"boots_locked", "needs":["rise"]},
	"invert": {"chapter":"suit", "place":"court", "proof":"reverse_support", "needs":["boots"]},
	"glide": {"chapter":"suit", "place":"court", "proof":"jet_flight", "needs":["rise"]},
	"touchdown": {"chapter":"suit", "place":"court", "proof":"pad_contact", "needs":["glide"]},
	"return_pad": {"chapter":"suit", "place":"court", "proof":"start_contact", "needs":["touchdown"]},
	# field
	"scan": {"chapter":"field", "place":"lab", "proof":"loose_reading", "needs":["rise"]},
	"source": {"chapter":"field", "place":"lab", "proof":"lamp_feed", "needs":["rise"]},
	"mark": {"chapter":"field", "place":"lab", "proof":"feed_marked", "needs":["source"]},
	"collect": {"chapter":"field", "place":"lab", "proof":"loose_taken", "needs":["scan"]},
	"handoff": {"chapter":"field", "place":"lab", "proof":"sample_received", "needs":["scan"]},
	# arms
	"blade": {"chapter":"arms", "place":"smith", "proof":"steel_drawn", "needs":["rise"]},
	"firearm": {"chapter":"arms", "place":"smith", "proof":"gun_drawn", "needs":["rise"]},
	"aim_hit": {"chapter":"arms", "place":"range", "proof":"aimed_target", "needs":["firearm"]},
	"reload": {"chapter":"arms", "place":"range", "proof":"rounds_loaded", "needs":["firearm"]},
	"close": {"chapter":"arms", "place":"ring", "proof":"gun_to_blade", "needs":["firearm","blade"]},
	"strike": {"chapter":"arms", "place":"ring", "proof":"dummy_hit", "needs":["blade"]},
	"block": {"chapter":"arms", "place":"ring", "proof":"blow_stopped", "needs":["rise"]},
	"evade": {"chapter":"arms", "place":"ring", "proof":"blow_evaded", "needs":["rise"]},
	"parry": {"chapter":"arms", "place":"ring", "proof":"blow_deflected", "needs":["rise"]},
	"switch_back": {"chapter":"arms", "place":"ring", "proof":"blade_to_gun", "needs":["close"]},
	# ship
	"match_hull": {"chapter":"ship", "place":"yard", "proof":"plate_matched", "needs":["hull","badge"]},
	"fox": {"chapter":"ship", "place":"deck", "proof":"companion_linked", "needs":["match_hull"]},
	"cabin": {"chapter":"ship", "place":"deck", "proof":"cabin_entered", "needs":["match_hull"]},
	"hold": {"chapter":"ship", "place":"deck", "proof":"hold_inspected", "needs":["match_hull"]},
	"locker": {"chapter":"ship", "place":"deck", "proof":"locker_inspected", "needs":["match_hull"]},
	"armory": {"chapter":"ship", "place":"deck", "proof":"rack_inspected", "needs":["match_hull"]},
	"lower": {"chapter":"ship", "place":"deck", "proof":"lower_reached", "needs":["match_hull"]},
	"rescue": {"chapter":"ship", "place":"deck", "proof":"rescue_checked", "needs":["match_hull"]},
	"systems": {"chapter":"ship", "place":"deck", "proof":"fittings_checked", "needs":["match_hull"]},
	"stow": {"chapter":"ship", "place":"deck", "proof":"item_stored", "needs":["match_hull"]},
	"helm": {"chapter":"ship", "place":"deck", "proof":"pilot_seated", "needs":["match_hull"]},
	# pilot
	"fuel": {"chapter":"pilot", "place":"deck", "proof":"reserve_checked", "needs":["match_hull"]},
	"assist": {"chapter":"pilot", "place":"deck", "proof":"aid_selected", "needs":["match_hull"]},
	"start": {"chapter":"pilot", "place":"deck", "proof":"engines_running", "needs":["helm"]},
	"undock": {"chapter":"pilot", "place":"flight", "proof":"berth_cleared", "needs":["start"]},
	"thrust": {"chapter":"pilot", "place":"flight", "proof":"speed_gained", "needs":["undock"]},
	"brake": {"chapter":"pilot", "place":"flight", "proof":"speed_reduced", "needs":["undock"]},
	"heading": {"chapter":"pilot", "place":"flight", "proof":"course_set", "needs":["helm"]},
	"cruise": {"chapter":"pilot", "place":"flight", "proof":"cruise_engaged", "needs":["undock"]},
	"transit": {"chapter":"pilot", "place":"flight", "proof":"gate_crossed", "needs":["undock"]},
	"approach": {"chapter":"pilot", "place":"flight", "proof":"cleared_approach", "needs":["transit"]},
	"land": {"chapter":"pilot", "place":"flight", "proof":"gear_contact", "needs":["approach"]},
	"dock": {"chapter":"pilot", "place":"flight", "proof":"dock_locked", "needs":["land"]},
	# magic
	"guide": {"chapter":"magic", "place":"magic", "proof":"lesson_accepted", "needs":[]},
	"channel": {"chapter":"magic", "place":"magic", "proof":"mana_flow", "needs":["guide"]},
	"release": {"chapter":"magic", "place":"magic", "proof":"flow_stopped", "needs":["channel"]},
	"wand": {"chapter":"magic", "place":"magic", "proof":"wand_bound", "needs":["release"]},
	# optional
	"rest": {"chapter":"optional", "place":"cafe", "proof":"break_taken", "needs":["rise"]},
	"neighbour": {"chapter":"optional", "place":"dorm", "proof":"greeting_returned", "needs":["rise"]},
	"sketch": {"chapter":"optional", "place":"archive", "proof":"coast_sketch", "needs":["rise"]},
	"casting": {"chapter":"optional", "place":"yard", "proof":"early_joint", "needs":["rise"]},
	"effect": {"chapter":"optional", "place":"magic", "proof":"basin_changed", "needs":["wand"]},
	"weave": {"chapter":"optional", "place":"magic", "proof":"paired_effect", "needs":["effect"]},
}

const ALTERNATIVES = {
	"handoff": ["data_received"],
	"assist": ["manual_selected", "auto_selected"],
	"dock": ["assisted_lock", "auto_lock"],
}
const ON_FOOT = [
	"portal", "reception", "clinic", "dorm", "cafe", "archive", "academy", "court",
	"lab", "range", "ring", "smith", "yard", "quay", "council", "magic",
]
# Fixed exhibits per pilot. These are local inspection notes, never wire IDs.
const OBJECTS = {
	"old_mat": "portal", "mirror": "dorm", "shore_sketch": "archive",
	"early_joint": "yard", "loose_glass": "lab", "lamp_glass": "lab",
	"weapon_stamp": "smith", "basin": "magic",
}
const ELSEWHERE = {
	"pin": ON_FOOT, "clear": ON_FOOT, "repin": ON_FOOT,
	"atlas": ["academy", "deck", "quay"],
	"equip": ["court", "dorm", "deck"], "power": ["court", "deck"], "tool": ["court", "lab", "deck"],
	"jump": ["academy", "quay"], "dash": ["academy", "quay"],
	"blade": ["ring", "range"], "firearm": ["ring", "range"],
	"close": ["range"], "switch_back": ["range"],
	"fuel": ["flight"], "assist": ["flight"],
	"heading": ["deck"], "land": ["deck"], "dock": ["deck"],
	"rest": ["dorm"], "neighbour": ["cafe"],
}

const YARD = {"reserve":"register", "frame":"hull", "paint":"match_hull", "trial":"helm"}
const WAND = "wand"


# A row is one outcome in the book. Its evidence stays in the ordinary
# ledger. The signature belongs to the issue receipt, never to a lesson.
const GOALS = {
	"arrival": {"chapter":"arrival", "facts":["fall","rise","register","stabilize","badge"]},
	"campus": {"chapter":"tour", "facts":["reach"]},
	"suit": {"chapter":"suit", "facts":["equip","jump","dash"]},
	"rope": {"chapter":"suit", "facts":["grapple"]},
	"gravity": {"chapter":"suit", "facts":["boots","invert"]},
	"landing": {"chapter":"suit", "facts":["glide","touchdown"]},
	"glass": {"chapter":"field", "facts":["scan"]},
	"report": {"chapter":"field", "facts":["handoff"]},
	"shot": {"chapter":"arms", "facts":["firearm","aim_hit"]},
	"blade": {"chapter":"arms", "facts":["blade","strike"]},
	"guard": {"chapter":"arms", "facts":["block","evade","parry"], "either":true},
	"bridge": {"chapter":"ship", "facts":["hull","match_hull","helm"]},
	"launch": {"chapter":"pilot", "facts":["start","undock"]},
	"speed": {"chapter":"pilot", "facts":["thrust","brake"]},
	"crossing": {"chapter":"pilot", "facts":["heading","transit"]},
	"berth": {"chapter":"pilot", "facts":["approach","land","dock"]},
	"graduate": {"chapter":"handover", "facts":[]},
}


static func achieved(goal: String, done: Dictionary, issued := false) -> bool:
	if goal == "graduate":
		return issued
	var row: Dictionary = GOALS[goal]
	if row.get("either", false):
		for fact: String in row.facts:
			if done.has(fact):
				return true
		return false
	return done.has_all(row.facts)


static func eligible(done: Dictionary) -> bool:
	for goal: String in GOALS:
		if goal != "graduate" and not achieved(goal, done):
			return false
	return true


static func goal_for(event: String) -> String:
	for goal: String in GOALS:
		if event in GOALS[goal].facts:
			return goal
	return "graduate" if event == "graduate" else ""


static func group(event: String) -> String:
	if STEPS[event].chapter == "magic":
		return "magic"
	var goal := goal_for(event)
	if goal.is_empty():
		return "optional"
	return "choice" if GOALS[goal].get("either", false) else "required"


static func at(event: String, place: String) -> bool:
	return place == STEPS[event].place or place in ELSEWHERE.get(event, [])


static func accepts(event: String, proof: String) -> bool:
	return proof == STEPS[event].proof or proof in ALTERNATIVES.get(event, [])


static func needs_serial(event: String) -> bool:
	return event == "hull" or STEPS[event].chapter in ["ship", "pilot"]
