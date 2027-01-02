# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional conversations at real work stops. Day owns the single prompt
## and checks equipment first. The cast owns identity and the live shift.
const Company = preload("company.gd")
const Lang = preload("../game_language.gd")
const Site = Company.Rounds.Site
const PREFIX := "resident/"
const REACH := 1.8
const VISITS := {
	"kite": {
		"place":"court", "actions":["practice"], "name":"Kite",
		"title":"Kite · Cadet",
		"pages":["I jumped too soon last time. Gold ring first, then fasten the suit. Then we jump!"]
	},
	"coil": {
		"place":"studios", "actions":["fit","check"], "name":"Coil",
		"title":"Coil · Simulator technician",
		"reverse_on":"check",
		"pages":[
			"Both cabins are free. One bar means flight practice. Past the second ring? Keep that brake down till you’re under 1 m/s.",
			"Two bars for emergencies. In the storm drill, get the shields up to 3 before the storm hits. Once it’s past, engines back to 3."
		]
	},
	"chime": {
		"place":"studios", "actions":["study","sketch"], "name":"Chime",
		"title":"Chime · Field student",
		"pages":[
			"In the one-bar cabin I could fly anywhere except through a ring. Then I tried short bursts straight at the diamond. That did it!",
			"I keep going back for the rescue drill. Two bars on the cabin, see? Brake about 35 m from the pod. You can practise for free in either one."
		]
	}
}

static func _text(source: String) -> String:
	return Lang.t(source,"studio-visits")

static func owns(key: String) -> bool:
	return key.begins_with(PREFIX) and VISITS.has(key.trim_prefix(PREFIX))

static func _speaker(company: Company, id: String) -> Company.Wanderer:
	var visit: Dictionary = VISITS[id]
	return company.resident_at(id,visit.place,visit.actions)

static func _distance(body: Node3D, feet: Vector3, place: String) -> float:
	var local := body.get_parent_node_3d().to_local(feet)
	if absf(local.y-body.position.y) >= .76:
		return INF
	# Talk from the pupil's side. Keep the entire approach to the fitting ring free.
	if place == "court" and local.z > body.position.z:
		return INF
	if place == "studios":
		# Keep the long boarding aisle free of prompts, and never reach
		# through the model table or the back of the emergency bench.
		var fork := Site.at(place)
		if local.x < fork.x or absf(local.z-fork.z) > 3.04:
			return INF
	return local.distance_squared_to(body.position)

static func nearby(company: Company, feet: Vector3) -> String:
	var best := REACH*REACH
	var key := ""
	for id: String in VISITS:
		var body := _speaker(company,id)
		if not body or body.listening:
			continue
		var distance := _distance(body,feet,VISITS[id].place)
		if distance < best:
			best = distance
			key = PREFIX+id
	return key

static func target(company: Company, key: String) -> Variant:
	if not owns(key):
		return null
	var body := _speaker(company,key.trim_prefix(PREFIX))
	return body.global_position + Vector3.UP*.86 if body else null

static func caption(key: String) -> String:
	return _text(VISITS[key.trim_prefix(PREFIX)].title) if owns(key) else ""

static func _present(company: Company, id: String, body: Node3D, walker: Node3D) -> bool:
	return is_instance_valid(walker) and is_instance_valid(body) and _speaker(company,id) == body \
			and _distance(body,walker.global_position,VISITS[id].place) < REACH*REACH

static func begin(company: Company, key: String, walker: Node3D, speech) -> bool:
	if not owns(key) or not is_instance_valid(walker) or nearby(company,walker.global_position) != key:
		return false
	var id := key.trim_prefix(PREFIX)
	var body := _speaker(company,id)
	var visit: Dictionary = VISITS[id]
	var pages: Array[String] = []
	for line: String in visit.pages:
		pages.append(_text(line))
	if body.activity == visit.get("reverse_on",""):
		pages.reverse()
	var options := {"species":"Citizen", "mood":"warm", "height":body.portrait_height(),
			"range":REACH, "alive":_present.bind(company,id,body,walker)}
	return speech.begin(body.identity,_text(visit.name),pages,body,options)
