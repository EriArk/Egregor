# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Local controller boundary. No movement, input, rendering or shared rewards.
const Case = preload("case.gd")
const Trail = preload("trail.gd")
const Readings = preload("readings.gd")
const FLORIST := "orchard/florist"
var pilot := ""
var _land_id := 0
var _trail := Trail.new()

func bind(h) -> void:
	pilot = h.profile
	_land_id = 0
	_trail = Trail.new()

func _owner(h) -> bool:
	return pilot != "" and pilot == h.profile and pilot == h.store.owner and not h.crew.bridge.guest \
		and not h.crew.seat and not h.flight.remote_helm

func _shore(h) -> bool:
	return h.outside and not h.frontier.active and not h.harbour.active and not h.transit_locked \
		and h.flight.mode == h.flight.Mode.BERTH and h.passage_site() == Case.SITE

func _available(h) -> bool:
	if not _owner(h): return false
	var w = h.flight.avionics.world
	var row = w.record.get("search_party")
	if not Case.valid(row, w.now): return false
	if not row.is_empty() or w.record.memories.has("thanks"): return true
	# A separate field lead after the first settlement, also for the cargo-free voyage.
	var book = h.training.trip.payday
	return book.owner_here() and (book.facts.has("delivery") or book.research_done())

func journal(h) -> Dictionary:
	if not _available(h): return {}
	return Case.journal(h.flight.avionics.world.record.search_party)

func footpath() -> PackedVector3Array:
	return _trail.path

func _land(h):
	if not _shore(h): return null
	var land = h.wildlife.ranges
	if not is_instance_valid(land) or land.is_queued_for_deletion() or not land.initialized or not land.is_visible_in_tree(): return null
	if land.contact != Case.SITE or land.model.key != Case.PLACE or land.biome != "orchard": return null
	if _land_id != land.get_instance_id():
		if not _trail.build(PackedVector3Array(land.model.points), land.model.links, land.rhythm.bower, land.rhythm.spring):
			return null
		var p := _trail.person
		p.y = land.plan.floor_height(Vector2(p.x, p.z))
		if not p.is_finite(): return null
		_trail.person = p
		_land_id = land.get_instance_id()
	return land

static func _driving(h) -> bool:
	return h.rover.driving and h.rover.is_visible_in_tree() and h.bay.actor != h.rover \
		and h.rover.island() and (h.rover.touring() or h.rover.surveying()) \
		and h.walker.global_position.distance_to(h.rover.global_position) < 2.

static func _witness(h) -> bool:
	var worker = h.flight.quay_workers.get(h.visit_berth())
	return is_instance_valid(worker) and worker.identity == FLORIST and h.at_quay() \
		and Readings.actor_visible(h, worker.person) and worker.person.global_position.distance_to(h.walker.global_position) < 3.5

## Physical contact for a prompt or a live conversation. The modal holds
## the walker still, so kit.available() applies only before and after it.
func speaker(h, identity: String, actor: Node3D = null) -> Node3D:
	if identity != FLORIST and (identity != Case.PERSON or not is_instance_valid(actor)): return null
	if h.riding or h.editing or h.rover.driving or not _shore(h) or not _available(h): return null
	var phase := Case.stage(h.flight.avionics.world.record.search_party)
	if phase not in ["search", "decide", "return", "done"]: return null
	var land = _land(h)
	if not land: return null
	if identity == FLORIST:
		if phase != "search" or not _witness(h): return null
		var worker = h.flight.quay_workers[h.visit_berth()]
		if worker.is_queued_for_deletion() or (actor != null and actor != worker.person): return null
		return worker.person
	return actor if Readings.conversation(h, land, _trail, actor) else null

static func _transport(h) -> Dictionary:
	# A tour buggy parked beside the missing person isn't a return. A visitor
	# off Reed cannot use the lift of a private ship still at another port.
	if _driving(h):
		return {"kind":"buggy", "point":h.flight.to_global(h.rover.origin() + h.rover.garage()),
			"here":h.rover.distance(h.rover.garage()) <= 5. and absf(h.rover.speed) < .1}
	if h.visit_berth() == h.flight.berth and h.store.recall.is_empty():
		return {"kind":"lift", "point":h.studio.exit_lift.global_position,
			"here":h.lift_passage.available(h.studio.dock_gate, h.walker.position)}
	var line: int = h.flight.avionics.world.Line.pier_for(Case.SITE)
	if line < 0 or line >= h.lines.size() or not is_instance_valid(h.lines[line]): return {}
	return {"kind":"reed", "point":h.lines[line].gate_world(Case.SITE), "here":h.nearby_pier() == line}

static func _approach(h) -> Vector3:
	# The only vehicle lane surveyed by the Orchard commission. The visitor
	# chooses where to stop and uses SurfaceBuggy's own clear-side exit.
	var f = h.flight
	var base: Vector3 = f.BERTHS[h.visit_berth()] + Vector3.UP * f.GROUND_Y
	var local: Vector3 = f.to_local(h.rover.global_position) - base
	var ahead: Vector3 = f.coast.track_point(Vector2(local.x, local.z - 7.))
	return f.to_global(base + ahead)

## World coordinates. Poll with the journal/visor, not from the save callback.
## The NPC anchor is for placement, not an instruction to mark it on the HUD.
func field(h) -> Dictionary:
	if not _available(h): return {}
	var row: Dictionary = h.flight.avionics.world.record.search_party
	var phase := Case.stage(row)
	if phase in ["offer", "later"]: return {}
	var land = _land(h)
	if not land: return {}
	var driving := _driving(h)
	var transport := _transport(h)
	var at: Vector3 = land.to_local(h.walker.global_position)
	var info := {"stage":phase, "person":land.to_global(_trail.person), "spring":land.to_global(_trail.spring),
		"bower":land.to_global(_trail.bower), "transport":transport, "driving":driving,
		"controller":h.flight.avionics.world.devices.online("buggy-bay"),
		"hour":land.rhythm.hour, "rain":land.rhythm.rain, "scanner":Readings.scanner(h),
		"target":Vector3.INF, "hint":"", "boots":[], "animals":[]}
	if phase == "field": return info
	if phase == "done":
		# The same scientist can receive the comparison on a later visit.
		info.hint = Case.journal(row).follow
		if info.hint != "": info.target = info.bower if row.has("study") else info.spring
		return info
	if phase == "return":
		if row.has("buggy") and not driving and h.rover.is_visible_in_tree() and not transport.get("here", false):
			info.hint = "rover"
			info.target = h.rover.global_position
		elif not transport.is_empty():
			info.hint = transport.kind
			info.target = transport.point
		return info
	info.animals = Readings.animals(h, land, _trail)
	if phase == "decide":
		info.hint = "person" if row.has("observe") else "herd-spring"
		info.target = info.person if row.has("observe") else info.spring
		return info
	info.boots = Readings.boots(h, land, _trail, row.enter[0])
	var desk: Variant = h.flight.quay_desks.get(h.visit_berth())
	if desk is Vector3: info.witness = h.flight.to_global(desk)
	if driving:
		info.hint = "park" if h.rover.distance(h.rover.clearing()) < 6. else "track"
		info.target = _approach(h)
	elif at.distance_to(_trail.person) <= Traits.inverse(Traits.current(h), "rescue", "call_threshold", 5.):
		info.hint = "person"
		info.target = info.person
	elif info.scanner or row.has("witness") or row.has("boot") or row.has("observe"):
		info.hint = "herd-spring" if info.scanner else "trail"
		info.target = land.to_global(_trail.toward(at))
	elif info.boots.is_empty() and info.has("witness"):
		info.hint = "witness"
		info.target = info.witness
	elif not info.boots.is_empty() and (at.distance_to(_trail.bower) < 6. or info.boots.size() < _trail.prints.size()):
		info.hint = "boot"
		info.target = info.boots[0].point
	else:
		info.hint = "rain-bower"
		info.target = info.bower
	return info

# Re-sample every action. UI state, cached bearings and the permanent list
# of known species are never proof that an object or person is actually here.
func _candidate(h, row: Dictionary, op: String, actor) -> Dictionary:
	var now: int = h.flight.avionics.world.now
	if op in ["accept", "later", "resume"]: return Case.advance(row, op, now)
	if row.is_empty() or row.has("later") or h.paused or h.riding or h.editing: return {}
	var land = _land(h)
	if not land: return {}
	var driving := _driving(h)
	if not driving and (h.rover.driving or not h.kit.available()): return {}
	var proof := []
	match op:
		"enter":
			proof = ["buggy" if driving else "foot"]
		"buggy":
			if not driving or h.rover.distance(h.rover.garage()) < 8.: return {}
		"return":
			var transport := _transport(h)
			if not transport.get("here", false): return {}
			proof = [transport.kind]
		_:
			if driving or not row.has("enter"): return {}
			if actor is Vector3 and (not Readings.scanner(h) or not actor.is_finite() \
					or h.kit.aim(op,actor,h.walker).is_empty()): return {}
			match op:
				"witness":
					if not _witness(h): return {}
				"boot", "animal":
					var signs := Readings.boots(h, land, _trail, row.enter[0]) if op == "boot" else Readings.animals(h, land, _trail)
					var sign := Readings.nearest(h, land, signs)
					if sign.is_empty(): return {}
					if actor is Vector3 and not actor.is_equal_approx(sign.point + Vector3.UP * .045): return {}
					proof = [sign.age, sign.bearing, sign.kind]
				"observe", "compare":
					var water := op == "observe" or not row.has("study")
					if actor is Vector3:
						var place: Vector3 = land.to_global(_trail.spring if water else _trail.bower)
						if not actor.is_equal_approx(place + Vector3.UP * (.16 if water else 1.92)): return {}
					proof = Readings.observation(h, land, water)
					if proof.is_empty(): return {}
				"meet", "study", "relay":
					if not is_instance_valid(actor) or not actor is Node3D: return {}
					if not Readings.conversation(h, land, _trail, actor): return {}
				_: return {}
	return Case.advance(row, op, now, proof)

func possible(h, op: String, actor = null) -> bool:
	return _available(h) and h.store.writable and not _candidate(h, h.flight.avionics.world.record.search_party, op, actor).is_empty()

func act(h, op: String, actor = null) -> bool:
	if not _available(h) or not h.store.writable: return false
	var record = h.flight.avionics.world.record
	var before: Dictionary = record.search_party
	var next := _candidate(h, before, op, actor)
	if next.is_empty(): return false
	var prior: Dictionary = h.store.region_state
	var pin: String = h.store.tracked_job
	var deed = preload("../pilot_deeds/deeds.gd").watch(h,"search")
	record.search_party = next
	if pin == Case.KEY and op in ["later", "return", "compare"]: h.store.tracked_job = ""
	if deed.save(): return true
	record.search_party = before
	h.store.region_state = prior
	h.store.tracked_job = pin
	return false
