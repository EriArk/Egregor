# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One real corridor. The optional stop at Lantern Station is a turn-around
## point, not a second mandatory landing or a waypoint in the saved itinerary.
const Channel = preload("../nearshore/channel.gd")
const HOME := Channel.HOME
const BERTH := Channel.BERTH
const SECTOR := Channel.SECTOR
const LANTERN := 0


static func corridor(origin: int, destination: int) -> bool:
	return (origin == SECTOR and destination == LANTERN) \
		or (origin == LANTERN and destination == SECTOR)


static func selected(f) -> int:
	var a = f.avionics
	if f.autopilot.mark_sector >= 0:
		return -1
	return a.arrival_target if a.route >= 0 else a.target


static func outbound(f, id: int) -> bool:
	var a = f.avionics
	return a.sector == SECTOR and id in a.Regions.PORT_CONTACT \
		and a.CATALOG[id].sector == LANTERN and a.CATALOG[id].kind == "station" \
		and a.Regions.linked(SECTOR, LANTERN)


static func on_course(f, id: int) -> bool:
	# Plot route on the regional chart leads to the entry station, whereas
	# plotting the yard itself continues to the island after the same gate.
	var a = f.avionics
	if id < 0 or selected(f) != id:
		return false
	if a.route < 0:
		return a.sector == SECTOR and id == HOME
	if not corridor(a.sector, a.route) or not a.Regions.linked(a.sector, a.route):
		return false
	return outbound(f, id) if a.sector == SECTOR else id in [HOME, a.Regions.GATE_CONTACT[SECTOR]]


static func allowed_leg(f, course) -> bool:
	# Service and local manoeuvres remain possible, including a second
	# final. Do not let a through route use Lantern as a free first hop.
	var a = f.avionics
	if a.route < 0:
		# The default yard target is the local service station. A station
		# may select a different neighbour when resetting its instruments.
		if f.mode == f.Mode.BERTH and f.berth == BERTH:
			return selected(f) == HOME or f.autopilot.service_port(f, selected(f))
		if f.autopilot.active() and f.autopilot.destination >= 0:
			return f.autopilot.destination == HOME or f.autopilot.service_port(f, f.autopilot.destination)
		return true
	if a.sector == SECTOR:
		return not course.completed("transit") and on_course(f, selected(f))
	if a.sector == LANTERN:
		return on_course(f, selected(f))
	# A pilot already away from the corridor must still be able to return.
	var path: Array = a.Regions.passage(a.sector, SECTOR)
	return not path.is_empty() and path[0] == a.route and selected(f) in [HOME, a.Regions.GATE_CONTACT[SECTOR]]


static func next_contact(f, course, picked := -1) -> int:
	var a = f.avionics
	if a.sector != SECTOR or course.completed("transit"):
		return HOME
	# A checkpoint can survive a failed lesson save. Recover the real ship
	# first so the missing release can be repeated from its assigned pad.
	if not course.completed("undock") and (f.mode == f.Mode.FLYING or (f.mode == f.Mode.BERTH and f.berth != BERTH)):
		return HOME
	var id := selected(f)
	# A deliberate abort is safe. Once the pilot has stopped over the yard
	# without a crossing, the next course must lead out again. The ordinary
	# landing selector remains available independently of this suggestion.
	if id == HOME and (f.mode == f.Mode.LANDING or (picked == HOME and f.mode == f.Mode.FLYING \
			and (f.autopilot.active() or not f.in_approach(BERTH)))):
		return HOME
	return id if outbound(f, id) else a.Regions.GATE_CONTACT[LANTERN]


# Follow the same estimate as passage_pilot. Carry the next leg's admission
# threshold, including its one-unit reserve, through the first leg. No assumed
# pump purchase, refit, boost, direct jump outside range or change to the ship.
static func quote(f, id: int) -> Dictionary:
	var a = f.avionics
	var ap = f.autopilot
	if id != HOME and not outbound(f, id):
		return {}
	var sector: int = a.CATALOG[id].sector
	var path: Array = a.Regions.passage(a.sector, sector)
	if sector != a.sector and path.is_empty():
		return {}
	var goal: Vector3 = ap.contact_goal(f, id)
	var first: Dictionary = ap.estimate(f, a.sector, f.location, f.velocity.length(), sector, goal)
	var need: int = first.need
	var jumps: int = first.jumps
	var cruise: float = first.cruise
	if id != HOME:
		var back: Dictionary = ap.estimate(f, sector, goal, 0.0, SECTOR, ap.contact_goal(f, HOME))
		need = maxi(need, ceili(first.burn + back.need))
		jumps += back.jumps
		cruise += back.cruise
	# Keep the ordinary AP quotation intact. A pilot using thrusters instead
	# of cruise only spends shift fuel, including the return crossing.
	var shift: float = jumps * a.JUMP_COST
	return {"contact": id, "path": path, "jumps": jumps, "need": need,
		"fuel": a.fuel, "cruise": cruise, "shift": shift, "span": first.span, "can_shift": a.fuel >= shift,
		"enough": a.fuel >= need, "possible": need <= a.TANK, "leg": first.need}


static func reserve(f) -> int:
	var a = f.avionics
	var id: int = a.Regions.GATE_CONTACT[LANTERN] if a.sector == SECTOR else HOME
	var plan := quote(f, id)
	return plan.get("need", int(a.TANK) + 1)


static func at_yard(f) -> bool:
	return f.mode == f.Mode.BERTH and f.berth == BERTH and f.avionics.sector == SECTOR \
		and f.location.distance_to(f.landing_point(BERTH)) < 0.02 and f.velocity.is_zero_approx()


# A pump is a station, never the open island pad. The normal local station
# pilot can run on the thrusters even with an empty tank or shift drive off.
static func refuge(f) -> int:
	var a = f.avionics
	if f.mode == f.Mode.BERTH and f.Regions.BERTH_CONTACT[f.berth] in f.Regions.PORT_CONTACT \
			and a.CATALOG[f.Regions.BERTH_CONTACT[f.berth]].kind == "station":
		return f.Regions.BERTH_CONTACT[f.berth]
	return f.autopilot.nearest_service(f)


static func local_recovery(f, home: Dictionary) -> bool:
	# The standard autopilot needs reserve even for the final metres. The
	# actual landing controller needs working thrusters, not shift fuel.
	return f.mode == f.Mode.FLYING and f.avionics.sector == SECTOR and home.get("contact") == HOME \
		and (not home.enough or not f.avionics.enabled[4]) \
		and f.location.distance_to(f.landing_point(BERTH)) <= f.avionics.HAIL_RANGE


static func return_contact(f) -> int:
	var home := quote(f, HOME)
	if local_recovery(f, home):
		return HOME
	if home.is_empty() or not home.enough or not f.avionics.enabled[4]:
		return refuge(f)
	return HOME
