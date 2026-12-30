# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared cabins stay in the local ship frame. The host owns one instance
## of each hull type and cannot switch hulls in Crew. Bind the approved
## visit to both authenticated members, the generation and that vessel.
const Fleet = preload("fleet.gd")
const L = preload("game_language.gd")
const Wire = preload("res://addons/avatar/world_session.gd")


static func installation(h, car, model: String, cabin: Node, site: int) -> Dictionary:
	if not is_instance_valid(cabin) or not cabin.is_inside_tree():
		return {}
	var f = h.flight
	var ship = h.exterior
	var heavy := model == Fleet.INDUSTRIAL
	if model not in Fleet.MODELS or not is_instance_valid(ship) or not ship.local_ship or ship.get_parent() != h \
			or not ship.transform.is_equal_approx(Transform3D.IDENTITY) \
			or ship.industrial != heavy or h.art.trim.industrial != heavy \
			or not is_instance_valid(car) or car != h.studio.dock_gate or not car.outer \
			or not is_instance_valid(car.platform) or car.platform != h.studio.exit_lift \
			or not car.platform.is_inside_tree() or car.platform.get_parent() != h \
			or not is_equal_approx(car.lower,f.GROUND_Y) \
			or not is_equal_approx(car.upper,h.Art.LOWER_Y):
		return {}
	var body: Node3D = ship.freighter if heavy else ship.get_node_or_null("Hull")
	if not is_instance_valid(body) or body.get_parent() != ship or not body.is_visible_in_tree():
		return {}
	var here: Vector3 = ship.to_local(car.platform.global_position)
	if Vector2(here.x,here.z).distance_to(h.studio.EXIT_CENTER) > .025 \
			or here.y < car.lower-.04 or here.y > car.upper+.04:
		return {}
	return {"berth": f.berth, "site": site, "hull": body.get_instance_id(), "gate": car.get_instance_id(),
		"outside": car.platform.get_instance_id(), "inside": cabin.get_instance_id()}


static func reachable(h, car) -> bool:
	var walker = h.walker
	if not walker.is_on_floor() or not walker.position.is_finite() \
			or absf(walker.position.y - (car.lower if h.outside else car.upper)) > .23 or not h.lift_passage.available(car,walker.position):
		return false
	var from: Vector3 = walker.global_position + Vector3.UP * .82
	var to: Vector3 = car.platform.global_position
	to.y = from.y
	if from.distance_squared_to(to) < .001:
		return true
	var ray := PhysicsRayQueryParameters3D.create(from,to,7 | h.flight.WALK_LAYER | h.exterior.HULL_COLLISION,
		[walker.get_rid(),car.platform.get_rid(),car.barrier.get_rid()])
	return h.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func binding(bridge) -> Dictionary:
	var link = bridge.net
	if not link.admitted or link.releasing or link.legacy or bridge.crew.captain \
			or link.generation.is_empty() or link.host == link.visit or not link.members.has(link.host) \
			or not link.members.has(link.visit) or bridge.crew.group.is_empty():
		return {}
	var manifest: Dictionary = bridge.details.get(link.host,{})
	var hull: String = manifest.get("vessel","")
	# The first heartbeat and the reliable interior can arrive in either
	# order. Never borrow the guest's cabin while waiting for the captain.
	if hull not in Fleet.MODELS or not manifest.has("layout"):
		return {}
	return {"crew":bridge.crew.group,"epoch":link.generation,"captain":link.host,
			"visitor":link.visit,"hull":hull}


static func ticket(bridge, car) -> Dictionary:
	var h = bridge.h
	var link = bridge.net
	var f = h.flight
	if not bridge.guest or not bridge.docked or not bridge.plan_ready or not link.linked \
			or not link.last_snapshot or Time.get_ticks_msec()-link.last_snapshot > Wire.SILENCE_MS \
			or bridge.visit.is_empty() or bridge.visit != binding(bridge) or bridge.epoch != link.generation \
			or f.mode != f.Mode.BERTH or f.remote_helm or f.berth != h.visit_berth() \
			or not is_instance_valid(bridge.layout) or bridge.layout.get_parent() != h.cabin:
		return {}
	# CrewStations._restore validates the snapshot's site, attitude and
	# sector. Require the current passenger clearance on both landings.
	var state: Dictionary = bridge.crew.telemetry
	if not state.has("vessel") or state.roles[0] != link.host or not state.vessel[0] \
			or int(state.vessel[1]) != f.berth or int(state.sector) != f.avionics.sector \
			or link.visit not in state.ashore:
		return {}
	var stamp := installation(h,car,bridge.visit.hull,bridge.layout,f.berth)
	if stamp.is_empty(): return {}
	return {"visit":bridge.visit,"shore":h.outside,"installation":stamp}


static func reject(h) -> void:
	h.notify(L.t("Waiting for lift clearance from the captain.","crew-access"))
