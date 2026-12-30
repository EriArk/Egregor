# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Intake = preload("../academy_day/intake.gd")
## One short visit. The port, pilot and actor still belong to Day even when
## a book is open. Don't retain a room, a pilot, or a character across visits.
const Site = preload("../nearshore/site.gd")
const Roster = preload("../threshold_life/roster.gd")
const Places = preload("places.gd")
const Lang = preload("../game_language.gd")
const Line = Roster.Line
enum Traffic { QUIET, FERRY_IN, FERRY_OUT, FREIGHT_IN, FREIGHT_OUT }

# Local feet are in the aisle. The prompt sits on the object, not the feet.
# Keep the south end of the canteen table clear of Folio and Kite. Chalk
# works on the left of the archive table, the loose scroll is on the right.
const TABLE := "break_table"
const BED := "break_bunk"
const RAIL := "break_rail"
const LOCKER := "break_locker"
const CABINET := preload("../nearshore_arch/rooms.gd").LOCKER
const CHART := "break_chart"
const STUDENTS := ["dorm","cafe"]
const SPOTS := {
	LOCKER: {"place":"dorm", "feet":CABINET+Vector3.RIGHT*1.168, "reach":1.16,
		"aim":CABINET+Vector3(.498,1.024,-.296), "title":"Open personal locker"},
	TABLE: {"place":"cafe", "feet":Vector3(-1.64,0,1.98), "reach":1.28,
		"aim":Vector3(-2.57,.85,1.54), "title":"Take a seat"},
	BED: {"place":"dorm", "feet":Vector3(-2.01,0,1.43), "reach":1.21,
		"aim":Vector3(-2.96,.78,1.36), "title":"Rest on your bunk"},
	RAIL: {"place":"dorm", "feet":Vector3(.91,0,-2.37), "reach":1.14,
		"aim":Vector3(.68,1.42,-3.26), "title":"Try on clothes"},
	CHART: {"place":"archive", "feet":Vector3(.33,0,-2.12), "reach":1.31,
		"aim":Vector3(.46,.91,-3.26), "title":"Study the first survey"},
}

var key := ""
var _day: WeakRef
var _pilot := 0
var _owner := ""
var _profile := ""
var _island := 0
var _speaker := 0
var _locale := ""
var _answered := false
var _seat := 0


static func t(source: String) -> String:
	return Lang.t(source,"campus-break")


static func owns(id: String) -> bool:
	return SPOTS.has(id)


static func caption(id: String) -> String:
	return t(SPOTS[id].title)


static func focus(id: String) -> Vector3:
	var spot: Dictionary = SPOTS[id]
	return Site.frame(spot.place) * spot.aim


static func _open(id: String, course) -> bool:
	if not course.completed("rise"):
		return false
	return id not in [BED, LOCKER, RAIL] or course.completed("settle")


static func distance(id: String, feet: Vector3) -> float:
	var spot: Dictionary = SPOTS[id]
	if feet.distance_squared_to(Site.at(spot.place)) > 25.:
		return INF
	var local := Site.frame(spot.place).affine_inverse() * feet
	if not local.is_finite() or absf(local.y) >= .76 or maxf(absf(local.x),absf(local.z)) >= 3.86:
		return INF
	var d := local.distance_squared_to(spot.feet)
	return d if d < spot.reach * spot.reach else INF


static func nearest(day, isle, best: float, contact: String) -> String:
	if not day.pilot.course.completed("rise"):
		return contact
	var feet: Vector3 = isle.origin.to_local(day.h.walker.global_position)
	if not contact.is_empty():
		best = minf(best,feet.distance_squared_to(day.fixtures.objects[contact].at))
	# Day already compared all visible staff. Preserve ties and real fixtures.
	for id: String in SPOTS:
		var d := distance(id,feet)
		if d < best and _open(id,day.pilot.course):
			best = d
			contact = id
	return contact


# Day.use has just checked the station against the single live prompt.
static func use(day, id: String) -> bool:
	if id in STUDENTS:
		var visit := new()
		if visit.bind(day,id):
			visit._introduce()
		return true
	if not owns(id):
		return false
	if id == LOCKER:
		day.desk.open("locker")
	elif id == RAIL:
		day.desk.open("mirror")
	else:
		day.desk.open("recess",id)
	return true


func bind(day, id: String) -> bool:
	if not key.is_empty() or not (owns(id) or id in STUDENTS) or not day.ready():
		return false
	var isle = day.grounds()
	if not isle:
		return false
	key = id
	_day = weakref(day)
	_island = isle.get_instance_id()
	_pilot = day.pilot.get_instance_id()
	_profile = day.pilot.profile
	_owner = day.pilot.actor
	_locale = Lang.current()
	if id in STUDENTS:
		var who: Node3D = day._cast.get(id)
		if not is_instance_valid(who) or who.get_meta("wanderer",false) != true \
				or who.get_meta("traveller","") != Roster.local(id).identity:
			return false
		_speaker = who.get_instance_id()
	return current()


func current() -> bool:
	var day = _day.get_ref() if _day != null else null
	if not day or not day.ready() or day.pilot.get_instance_id() != _pilot \
			or day.pilot.actor != _owner or day.pilot.profile != _profile or not day.ashore() \
			or day.opening.busy() or not _open(key,day.pilot.course) or _locale != Lang.current():
		return false
	var h = day.h
	var isle = day.grounds()
	if not isle or isle.get_instance_id() != _island or day._ward != _island \
			or h.transit_locked or h.suspended_for_focus or h.closing or h.riding or isle.tram.riding() \
			or not is_instance_valid(h.walker) or h.walker.seated:
		return false
	var feet: Vector3 = isle.origin.to_local(h.walker.global_position)
	if key not in STUDENTS:
		return distance(key,feet) < INF
	var who: Node3D = day._cast.get(key)
	if not is_instance_valid(who) or who.get_instance_id() != _speaker or who.is_queued_for_deletion() \
			or not who.is_visible_in_tree():
		return false
	var there: Vector3 = isle.origin.to_local(who.global_position)
	return absf(there.y-feet.y) < 1. and there.distance_squared_to(feet) < 2.22 * 2.22 \
			and there.distance_squared_to(isle.trail.staff(key)) < .8 * .8


# The kettle is the communal meal already on the table. A well-supplied
# kitchen is generous with fresh garnish. Read only uncommitted provisions.
# No galley portion, export, currency, energy or professional credit is minted.
static func fresh(world) -> bool:
	var home := Site.Channel.HOME
	var food: int = world.Food.FOOD
	var stock: Array = world.ports[str(home)].stock
	return stock[food] > world.reserved_exports(home,food)


func lunch() -> bool:
	return fresh(_day.get_ref().pilot.world)


# Sample only when the player listens. Alder lifts and settles over its
# own pier during the outer 12% of the crossing (PassengerFerry.cabin_origin).
static func traffic(world) -> Traffic:
	var home := Site.Channel.HOME
	var clock: float = world.now + world.fraction
	var run := Line.service(world.now,Line.ALDER,world.corridor)
	if not run.docked:
		var lift: float = (run.arrive-run.leave)*.12
		if run.dest == home and clock >= run.arrive-lift:
			return Traffic.FERRY_IN
		if run.origin == home and clock < run.leave+lift:
			return Traffic.FERRY_OUT
	# A booking or a ship waiting at the scales makes no engine noise.
	# Use the current leg and the regional fleet's actual flight position.
	for id: int in world.R.nearshore.fleet:
		var ship: Dictionary = world.ships.get(str(id),{})
		if ship.get("phase") != "flight" or ship.site == ship.to or home not in [ship.site,ship.to] \
				or clock < ship.start or clock >= ship.until:
			continue
		var order: Dictionary = world.jobs.get(ship.job,{})
		if order.get("owner") != id or order.get("phase") not in ["claimed","aboard"]:
			continue
		var port: Vector3 = world.port_position(home,id)
		if port.distance_to(world.position(id)) <= Site.RADIUS:
			return Traffic.FREIGHT_IN if ship.to == home else Traffic.FREIGHT_OUT
	return Traffic.QUIET


func listen() -> Traffic:
	return traffic(_day.get_ref().pilot.world)


func name_on_card() -> String:
	return _day.get_ref().pilot.card.name


func rested() -> bool:
	if key not in [TABLE,BED] or not current():
		return false
	var day = _day.get_ref()
	return day.pilot.course.completed("rest") or day.note("rest",SPOTS[key].place,"break_taken")


# A bench also counts as floor to the motor. Leave both pupils their seats
# and check the step around the end of the table without moving the walker.
static func _table_step(walker: CharacterBody3D, room: Node3D, tread: Vector3) -> bool:
	var up := room.global_basis.y.normalized()
	var feet := walker.global_position
	if absf((feet-tread).dot(up)) > .08 or walker.get_floor_normal().dot(up) < .9:
		return false
	var ray := PhysicsRayQueryParameters3D.create(tread+up*.1,tread-up*.1,walker.collision_mask,[walker.get_rid()])
	ray.hit_from_inside = true
	var floor_hit := walker.get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or up.dot(floor_hit.normal) < .9:
		return false
	var from := walker.global_transform
	from.origin += up*.02
	return not walker.test_move(from,tread-feet,null,walker.safe_margin,true)


# The avatar steps from the aisle to the cushion. Its standing capsule stays
# on the same piece of floor for the whole visit, even across interruptions.
func settle(h) -> bool:
	if key not in [TABLE,BED] or _seat or h.paused or not current() or _day.get_ref() != h.day \
			or not h.day.pilot.course.completed("rest") or not h.walker.can_explore() \
			or not h.walker.is_on_floor() or is_instance_valid(h.leisure):
		return false
	var place: String = SPOTS[key].place
	var room: Node3D = h.day.grounds().rooms.get(place)
	var seat := Places.mount(room,place)
	if not seat or not seat.is_visible_in_tree():
		return false
	var tread := room.to_global(Places.tread(place))
	if key == TABLE and not _table_step(h.walker,room,tread):
		return false
	_seat = seat.get_instance_id()
	h.leisure = seat
	h.walker.velocity = Vector3.ZERO
	h.walker.rest_at(seat,tread)
	return true


func occupied(h) -> bool:
	return is_instance_valid(h.leisure) and h.leisure.get_instance_id() == _seat \
			and h.leisure.is_visible_in_tree() and not h.leisure.is_queued_for_deletion() \
			and h.walker.campus_rest and h.walker.stationary and not h.paused and current()


func stand(h, animate: bool) -> void:
	if is_instance_valid(h.leisure) and h.leisure.get_instance_id() != _seat:
		return
	if is_instance_valid(h.walker) and h.walker.campus_rest:
		var step: Variant = null
		if animate and occupied(h):
			step = h.leisure.get_parent_node_3d().to_global(Places.tread(SPOTS[key].place))
		h.walker.finish_rest(step is Vector3,null,step)
		h.walker.wait_for_release = true
	h.leisure = null


func compared() -> bool:
	if key != CHART or not current():
		return false
	var day = _day.get_ref()
	# The local observation and the portable lesson have distinct lifetimes.
	# If a write fails, a second comparison resumes at the missing record.
	if not day.pilot.course.examined("shore_sketch") and not day.pilot.visit("archive","shore_sketch"):
		return false
	return day.pilot.course.completed("sketch") or day.note("sketch","archive","coast_sketch")


# Bind the visit itself as an argument so Talk owns it through its last line.
static func _present(visit) -> bool:
	return visit.current()


func _say(chat: Dictionary, callback: Callable) -> bool:
	var day = _day.get_ref()
	var who: Node3D = day._cast[key]
	chat.options["height"] = who.portrait_height()
	chat.options["alive"] = _present.bind(self)
	chat.options["done"] = callback
	return day.h.speech.begin(chat.identity,chat.name_tag,chat.pages,who,chat.options)


func _introduce() -> void:
	var course = _day.get_ref().pilot.course
	var chat: Dictionary = course.conversation(key)
	if chat.is_empty() or chat.identity != Roster.local(key).identity:
		return
	# The optional proofs are shared between rooms. Only a finished
	# exchange at this post means this particular student knows us.
	var familiar: bool = course.met(key)
	if key == "cafe":
		if not familiar and course.completed("rest"):
			chat.pages = [t("I’m Nima. Want to squeeze in by the window with me?")]
		chat.options["choices"] = [
			{"id":"hum", "title":t("Can you tell ships apart by ear?")},
			{"id":"quiet", "title":t("Mind if we just sit quietly for a bit?")},
		]
		_say(chat,_reply.bind(self,false))
		return
	if not course.completed("settle"):
		chat.pages = [Intake.t("Looking for somebody? If you’ve just come through the portal, Orri’s right there beside it, at reception.")]
		chat.options.erase("choices")
		_say(chat,_early.bind(self))
		return
	if not familiar and course.examined("met_pip"):
		chat.pages = [Intake.t("Oh, it’s you! So you’re the one next door! I’m Pip. Two taps on the wall means hello.")]
	elif not familiar:
		chat.pages = [t("I’m Pip. We share a wall. Hear a little tap-tap through it, that’s me saying hi.")]
	chat.options["choices"] = [
		{"id":"tap", "title":t("Tap twice in reply") if familiar else t("Hi! Two knocks for hello?")},
		{"id":"wave", "title":t("Give a quiet wave")},
	]
	_say(chat,_reply.bind(self,familiar))


static func _early(answer: String, visit) -> void:
	if answer != "done" or visit._answered or not visit.current():
		return
	visit._answered = true
	var pilot = visit._day.get_ref().pilot
	if not pilot.course.completed("settle") and not pilot.course.examined("met_pip"):
		pilot.visit("dorm","met_pip",true)


static func _reply(answer: String, visit, familiar: bool) -> void:
	var allowed := ["tap","wave"] if visit.key == "dorm" else ["hum","quiet"]
	if answer not in allowed or visit._answered or not visit.current():
		return
	visit._answered = true
	var day = visit._day.get_ref()
	var chat: Dictionary = day.pilot.course.conversation(visit.key)
	if chat.is_empty() or chat.identity != Roster.local(visit.key).identity:
		return
	var line := "I’ll wave back! If you wave from your room, I bet I’ll hear your sleeve. The walls are as thin as notebook paper."
	if answer == "hum":
		line = "I let the spoon on the long table tell me. One low hum? Freighter. Two little pings against the cup? Ferry."
	elif answer == "quiet":
		line = "Of course. See that sunny spot at the end of the table? It’s all yours."
	elif answer == "tap":
		line = "Two for hello. If you hear three, come quick. The buns are out of the oven!"
		if familiar:
			line = "Tap-tap to you too! Now that’s what I call a soft landing."
	chat.pages = [t(line)]
	chat.options["mood"] = "pleased"
	chat.options.erase("choices")
	visit._say(chat,_goodbye.bind(visit))


static func _goodbye(answer: String, visit) -> void:
	if answer != "done" or not visit._answered or not visit.current():
		return
	visit._answered = false
	var day = visit._day.get_ref()
	if not day.pilot.course.met(visit.key) and not day.pilot.visit(visit.key):
		day.h.notify(t("Couldn’t save the greeting. Say hello again."))
		return
	if not day.pilot.course.completed("neighbour") \
			and not day.note("neighbour",visit.key,"greeting_returned"):
		day.h.notify(t("Couldn’t save the greeting. Say hello again."))
