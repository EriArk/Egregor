# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A walker needs a floor in the same frame as the person. The cabin moves
## with its hull. A pier belongs to a real, landed berth. A moving lift is
## never a respawn point. Recovery does not dock, heal or issue a vessel.
const Route = preload("../school_flight/route.gd")
const Plate = preload("../school_deck/inspection.gd")
const Site = preload("../nearshore/site.gd")
const Dock = preload("../dock_access.gd")
const LABEL := "I’m stuck"
const PAGE := "safe_footing"
const AIR := "Return to the airlock"
const CABIN := "Return to the cabin"
const PORT := "Back to the quay"
const WALK := "Back to solid ground"
const CHANGED := "Your position changed. Try again."
const BOARD := "Board via airlock"
const INSIDE := "Back inside the ship"
const CENTRE := Vector3(0,.08,-.55)
var request := []
var resume_flight := false

static func t(key: String) -> String:
	return preload("../game_language.gd").t(key,"notebook")

static func _on_passage(h) -> bool:
	var p: Dictionary = h.flight.avionics.world.passage
	return not p.is_empty() and p.get("phase","") != "booked"

static func _own(h) -> bool:
	var f = h.flight
	if h.crew.bridge.guest or h.crew.seat != 0 or f.remote_helm or h.store.model != f.hull_type \
			or h.store.owner != h.profile or h.profile.is_empty() or not h.store.recall.is_empty() \
			or _on_passage(h) or h.store.shore_berth not in [-1,f.berth]:
		return false
	var p = h.day.pilot
	if not p:
		return not h.store.pilot and h.store.writable
	if not h.day.ready() or p != h.store.pilot or p.world != f.avionics.world or not h.day.can_board():
		return false
	# A lesson or a visit to the yard is never a ticket to someone else's hull.
	if not p.course.graduated and not p.course.completed("helm"):
		return false
	return Plate.order_matches(p,p.course.serial())

# In 86 a late airborne report wrote shore_berth = berth. The old loader
# then discarded the flight on every login. Trust only an owned, recorded
# crossing and keep every passenger itinerary and recall intact.
static func split_save(h) -> bool:
	var s = h.store
	var trip: Variant = s.systems.get("navigation")
	return s.shore_berth >= 0 and s.shore_berth == s.berth and trip is Dictionary \
		and trip.has_all(["region","point","rotation"]) and not trip.has("expedition") and _own(h)

static func _walking(h) -> bool:
	var w = h.walker
	return h.cabin_ready and not h.closing and not h.transit_locked and not h.suspended_for_focus \
		and not h.crew.bridge.guest and h.crew.seat == 0 and not h.flight.remote_helm \
		and not h.frontier.active and not h.harbour.active and not h.flight.expedition.away() \
		and not h.fighter.active and not h.bay.active and not h.eva.active and not h.rover.driving \
		and not h.fold_space and not h.day.in_tram() and not h.day.opening.busy() \
		and not h.editing and not h.fitting.active and not h.quick.visible and not h.dock.visible \
		and not h.computer.visible and not h.fabricator.visible and not h.galley.visible \
		and not h.speech.visible and not h.comms.visible and not w.seated and not w.helm_transfer.active \
		and not is_instance_valid(h.leisure) and (not w.stationary or h.lift_passage.active) \
		and (not h.riding or h.lift_passage.active)

static func airborne(h) -> bool:
	return h.outside and h.flight.mode == h.flight.Mode.FLYING and not h.eva.active \
		and not h.flight.expedition.away() and not h.fighter.active and not h.bay.active and _own(h)

static func airlock(h) -> bool:
	if not airborne(h) or h.lift_passage.active or h.riding or not h.walker.is_on_floor():
		return false
	var car = h.studio.dock_gate
	var d: Vector3 = h.walker.position - car.platform.position
	return absf(d.y) < .24 and Vector2(d.x,d.z).length() <= car.radius + .09 \
		and not Dock.installation(h,car,h.store.model,h.cabin,h.flight.berth).is_empty()

static func option(h) -> String:
	if not _walking(h):
		return ""
	if not h.outside:
		return CABIN if not h.day.in_school() or h.day.can_board() else ""
	if airborne(h) or not h.day.boarding.stop_ticket(h.day,h.studio.dock_gate).is_empty():
		return AIR
	if h.flight.mode != h.flight.Mode.BERTH or h.visit_berth() < 0:
		return ""
	return PORT if h.day.ashore() or h.visit_berth() != h.flight.berth else WALK

static func _stamp(h, id: String) -> Array:
	var stop := {}
	if id == AIR and h.flight.mode == h.flight.Mode.BERTH:
		stop = h.day.boarding.stop_ticket(h.day,h.studio.dock_gate)
	return [id,h.profile,h.store.pilot,h.store.model,h.flight.berth,h.visit_berth(),h.flight.mode,h.outside,stop]

static func confirm(menu) -> void:
	var h = menu.ship
	var id := option(h)
	menu.heading(t(LABEL))
	menu.button(t("Back"),menu.back,menu.COLORS[0])
	if id == "":
		menu.footer(t(CHANGED))
		return
	var context := _stamp(h,id)
	menu.button(t(id),_select.bind(menu,context),menu.COLORS[1])
	match id:
		AIR:
			menu.footer(t("You’ll stay on this ship. Your equipment and cargo will stay where you left them.") if h.flight.mode == h.flight.Mode.BERTH \
				else t("The ship will stay on its current course. You’ll keep your cargo and progress."))
		CABIN: menu.footer(t("You’ll stay on this ship. Your equipment and cargo will stay where you left them."))
		_: menu.footer(t("You’ll return to a safe spot nearby. You’ll keep your things and your progress."))

static func _select(menu, context: Array) -> void:
	var h = menu.ship
	if not h.paused or menu.page != PAGE:
		return
	if context != _stamp(h,option(h)):
		menu.build(PAGE)
		return
	h.footing.request = context
	h._pause(false)

# Last input wins only at the menu. Movement and queries run in physics.
func step(h) -> bool:
	if resume_flight:
		if not h.outside or h.flight.mode == h.flight.Mode.BERTH:
			resume_flight = false
		elif airborne(h) and not h.transit_locked and not h.closing:
			resume_flight = false
			request = []
			indoors(h,true)
			return true
	if request.is_empty():
		return false
	var expected := request
	request = []
	var id := option(h)
	if expected != _stamp(h,id):
		h.notify(t(CHANGED))
		return false
	if h.lift_passage.active:
		h.lift_passage.abort(h)
	if id in [AIR,CABIN]:
		indoors(h,id==AIR)
	else:
		shore(h)
	return true

static func _place(h, at: Vector3) -> void:
	var w = h.walker
	w.stop_maneuvers()
	w.stationary = false
	w.velocity = Vector3.ZERO
	w.global_position = at
	w.require_neutral = true
	h.wait_neutral = true
	w.reset_physics_interpolation()

static func indoors(h, air: bool) -> void:
	if h.lift_passage.active:
		h.lift_passage.abort(h)
	if air:
		h.store.shore_berth = -1
		h.studio.set_exit_height(h.Art.LOWER_Y)
		h._outside(false)
		_place(h,h.studio.exit_lift.global_position+Vector3.UP*.06)
		if h.flight.mode == h.flight.Mode.BERTH and not h.store.save(h.rows):
			h.notify(h.store.error)
			return
	else:
		var at := CENTRE
		for spot: Vector3 in [CENTRE,Vector3(0,.08,-2.56),Vector3(.44,.08,-.55),Vector3(-.44,.08,-.55)]:
			if h.walker.can_stand(spot):
				at = spot
				break
		_place(h,h.to_global(at))
	h.notify(t(INSIDE))

# Probe the real walking surface beside the ship, not the height of its
# moving car. Keep the rider out of hull parts, rails, walls and props.
static func _apron(h) -> Vector3:
	var f = h.flight
	var space: PhysicsDirectSpaceState3D = h.get_world_3d().direct_space_state
	var car = h.studio.dock_gate
	var base: Vector3 = f.to_global(f.landing_point(f.berth)) + Vector3.UP*f.GROUND_Y
	var centre: Vector3 = car.platform.global_position
	centre.y = base.y
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.height=1.34
	body.radius=.29
	q.shape=body
	q.exclude=[h.walker.get_rid(),car.platform.get_rid(),car.barrier.get_rid()]
	q.collision_mask=f.WALK_LAYER|h.exterior.HULL_COLLISION
	for r: float in [1.64,2.45,3.7]:
		for i in 12:
			var at := centre + Vector3.BACK.rotated(Vector3.UP,TAU*i/12.)*r
			var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.25,at-Vector3.UP*.4,f.WALK_LAYER,q.exclude)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < .85:
				continue
			q.transform=Transform3D(Basis.IDENTITY,hit.position+Vector3.UP*.755)
			if space.intersect_shape(q,1).is_empty():
				return hit.position + Vector3.UP*.075
	return Vector3.INF

static func shore(h) -> void:
	if h.visit_berth() != h.flight.berth or _on_passage(h):
		h.restore_shore()
		return
	if h.day.ashore() and h.day.in_school() and h.day.grounds():
		var p = h.day.pilot
		var place: String = p.anchor
		if place not in Site.OUTDOORS or place == "deck":
			place = "yard" if p.course.completed("clearance") else "portal"
		_place(h,h.day.grounds().origin.to_global(Site.stop(place)+Vector3.UP*.09))
		return
	var safe := _apron(h)
	if safe.is_finite():
		_place(h,safe)
	else:
		h.restore_shore()
