# SPDX-License-Identifier: GPL-3.0-or-later
extends "fitout.gd"
## Local Home adapter. A desk can request a review after walking away
## from the helm. It never carries permission to execute a later order.
const D := Quarters.Decks
var review := {}
var _away := {}
var staging: bool:
	get: return _booking or _changing
var moving: bool:
	get: return active and quarters.boarding.lifts.active


func blocked(h, from_desk: bool) -> String:
	var w: ShipWalker = h.walker
	if staging or not _away.is_empty() or not review.is_empty() or not h.is_inside_tree() or h.closing \
			or h.profile.is_empty() or h.profile != h.store.owner or h.crew.bridge.guest \
			or h.crew.seat != 0 or h.flight.remote_helm or h.day.in_school() \
			or h.flight.mode != h.flight.Mode.BERTH or h.flight.berth != h.store.berth \
			or h.flight.hull_type != h.store.model or active != (h.store.model == Fleet.INDUSTRIAL) \
			or h.fitting.active or h.lift_passage.active or moving or h.speech.visible \
			or h.instruments.page != "" or not h.flight.deeds.watch.job.is_empty() \
			or h.galley.visible or h.fabricator.visible or h.eva.active or h.transit_locked:
		return BLOCKED
	if h.studio.machines.running_jobs.any(func(n): return n > 0):
		return BLOCKED
	if w.seated:
		if not from_desk or w.helm_transfer.active or w.transfer.active or w.stationary:
			return BLOCKED
	elif Quarters._busy(h):
		return BLOCKED
	return ""


func step_off(pc, order: Dictionary) -> void:
	var h = pc.ship
	if not blocked(h, true).is_empty() or not h.walker.seated or not h._leave_pilot():
		pc.notice.text = h.walker.helm_transfer.NO_ROOM
		return
	review = {"owner": h.profile, "from": h.store.model, "to": order.vessel,
		"site": order.at, "parked": h.store.parked[order.vessel]}
	h.return_to_dock = false
	pc.close()


func resume_desk(h, intent: Dictionary) -> void:
	if not is_same(intent, review):
		return
	review = {}
	if intent.is_empty() or not is_instance_valid(h) or not h.is_inside_tree() or h.paused \
			or h.suspended_for_focus or h.walker.seated or h.outside or h.computer.visible \
			or h.profile != intent.owner or h.store.model != intent.from \
			or not is_same(h.store.parked.get(intent.to), intent.parked):
		return
	var pc = h.computer
	if pc.freight_port() != intent.site or not Fleet.boarding_block(pc, intent.to).is_empty():
		return
	h.walker.walking = false
	pc.open_terminal()
	if not pc.visible or pc.page != pc.SERVICES or "fleet" not in pc.portal.keys:
		pc.close()
		h.walker.walking = true
		return
	pc.open_service("fleet")
	if not pc.visible or pc.page != pc.FLEET or pc.yard.selected != intent.to \
			or pc.index < 0 or pc.index >= pc.items.size() or pc.items[pc.index].id != intent.to \
			or not pc.action.visible or pc.action.disabled or pc.instrument != pc.public_yard \
			or pc.public_yard.mode not in ["", "cash"] or pc.terminal != intent.site \
			or not pc.confirmation.is_empty() or not Fleet.owned(h.store, intent.to):
		pc.close()
		h.walker.walking = true
		return
	h.get_viewport().disable_3d = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# First click on the *new* desk opens its normal cancel-first review.
	pc.request_action()


func arrive(h) -> void:
	if h.outside:
		h.studio.set_exit_height(h.flight.GROUND_Y)
		return
	var w: ShipWalker = h.walker
	if not active:
		h.studio.set_exit_height(h.Art.LOWER_Y)
	w.stop_maneuvers()
	w.velocity = Vector3.ZERO
	w.position = D.BOARD + Vector3.UP * .01 if active else Vector3(0., .08, -.55)
	w.yaw = 0.
	w.pitch = -.12
	w.pivot.rotation = Vector3(w.pitch, w.yaw, 0.)
	w.visual.rotation.y = PI
	w.require_neutral = true
	w.reset_physics_interpolation()


func docked(h) -> bool:
	return not h.crew.bridge.guest and not h.flight.remote_helm and h.flight.mode == h.flight.Mode.BERTH \
		and h.visit_berth() == h.flight.berth and h.day.can_board()


func lift_action(outer: bool) -> StringName:
	var pair := quarters.boarding.lifts
	return pair.action(pair.dock if outer else pair.bridge, quarters.room.to_local(quarters.boarding.walker.global_position))


func use_lift(h) -> void:
	if not active or h.crew.bridge.guest or moving:
		return
	if not quarters.boarding.interact(PackedVector3Array(h._pilot_aisle()), docked(h)):
		h.notify(h.DeckText.t(h.lift_passage.WAIT))
		return
	h.study.suspend()
	h.weapons.suspend()
	if quarters.boarding.lifts.rider:
		h.riding = true
		h.ride_platform = quarters.boarding.lifts.car.platform


func advance(h, dt: float) -> void:
	var pair := quarters.boarding.lifts
	var rider := pair.rider != null
	var aboard: bool = h.outside and rider and pair.car.outer
	if not quarters.boarding.advance(dt, PackedVector3Array(h._pilot_aisle()), docked(h)) or not rider:
		return
	h.riding = false
	h.ride_platform = null
	if aboard and not h.outside and h.store.shore_berth >= 0:
		h.store.shore_berth = -1
		if not h.store.save(h.rows):
			h.notify(h.store.error)


func approach(h, id: String) -> bool:
	var w: ShipWalker = h.walker
	if not active or moving or h.outside or w.seated or w.stationary or h.crew.bridge.guest:
		return false
	# Quick access stops on fixed deck. Boarding either car still requires
	# the actual feet, floor, door and shaft checks of Boarding.interact.
	if id == "dock_lift":
		if h.exit_ready() and D.safe_deck(quarters.room, D.BOARD):
			arrive(h)
			w.yaw = atan2(D.BOARD.x - D.DOCK.x, D.BOARD.z - D.DOCK.y)
			w.pivot.rotation.y = w.yaw
			w.visual.rotation.y = w.yaw + PI
		return false
	var reader: bool = id in h.studio.readers and not h.flight.avionics.world.devices.online(id)
	var at := quarters.approach(id, reader)
	var point := quarters.target(id, reader)
	if not at.is_finite() or not point.is_finite():
		return false
	for occupant in h._pilot_aisle():
		if at.distance_to(occupant) < .55:
			return false
	var old := w.position
	var look := Vector2(w.yaw, w.pitch)
	var delta := point - at - Vector3.UP * ShipWalker.AVATAR_EYE_HEIGHT
	w.position = at
	w.yaw = atan2(-delta.x, -delta.z)
	w.pitch = clampf(atan2(delta.y, delta.slide(Vector3.UP).length()), -.75, .45)
	if id in Quarters.Comms.IDS:
		w.pitch = quarters.comms.pitch_to(id, reader)
	elif id in Quarters.Workshop.IDS:
		w.pitch = quarters.workshop.pitch_to(id, reader)
	if h._station() != id or (reader and not quarters.at_reader(id)):
		w.position = old
		w.yaw = look.x
		w.pitch = look.y
		return false
	w.velocity = Vector3.ZERO
	w.pivot.rotation = Vector3(w.pitch, w.yaw, 0.)
	w.visual.rotation.y = w.yaw + PI
	w.reset_physics_interpolation()
	return true


var _home_items: Node3D


func enter(ship) -> bool:
	if active:
		return super.enter(ship)
	if not super.enter(ship):
		return false
	ship.studio.mount_lifts(quarters.boarding.lifts)
	_home_items = ship.furnishings
	ship.furnishings = Node3D.new()
	quarters.room.add_child(ship.furnishings)
	return true


func leave(ship) -> bool:
	if not can_leave(ship):
		return false
	var items: Node3D = ship.furnishings
	ship.studio.restore_lifts()
	ship.furnishings = _home_items
	if not super.leave(ship):
		ship.furnishings = items
		ship.studio.mount_lifts(quarters.boarding.lifts)
		return false
	_home_items = null
	return true


# Only on profile retirement. A sale or boarding is never allowed to
# interrupt a ride, a card exchange, a manufacturing job or a split pulse.
func retire(h) -> bool:
	review = {}
	_away = {}
	if not active:
		return true
	var pair := quarters.boarding.lifts
	if pair.active:
		pair.car.pose(pair.origin)
		pair.rider = null
		pair.car = null
	var chamber := quarters.racks.chamber
	if chamber.remaining > 0.:
		chamber.motor.stop()
		chamber._idle()
	h.instruments.clear()
	h.pressing = ""
	h.walker.stop_maneuvers()
	return leave(h)


# A legacy crew visit owns a temporary layout, never the captain's local
# hardware. Park the personal deck for that existing renderer. Its caller
# deletes layout and clears guest *after* show_hull on the return path.
func local_view(h) -> bool:
	var link = h.crew.bridge
	if not link.guest:
		return active
	if link.visit.is_empty():
		if not _away.is_empty():
			_resume_owner.call_deferred(h, _away)
			return true
		return active
	if not active:
		return false
	if not can_leave(h) or not is_instance_valid(link.layout) or link.layout.get_parent() != _mount:
		_cancel_visit.call_deferred(h, link.layout)
		return true
	var carry: Array[Node] = [link.layout]
	for seat in h.crew.seats:
		if is_instance_valid(seat) and seat.get_parent() == _mount:
			carry.append(seat)
	var state := {"profile": h.profile, "lift": link.parked.lift, "exit": link.parked.exit}
	for node in carry:
		node.reparent(_original, false)
	if not leave(h):
		for node in carry:
			node.reparent(_mount, false)
		_cancel_visit.call_deferred(h, link.layout)
		return true
	_away = state
	h.furnishings.hide()
	h.furnishings.process_mode = Node.PROCESS_MODE_DISABLED
	h.passengers.hide()
	h.studio.lift.position.y = 0.
	h.studio.set_exit_height(h.Art.LOWER_Y)
	return false


func _cancel_visit(h, layout) -> void:
	if is_instance_valid(h) and active and h.crew.bridge.guest and h.crew.bridge.layout == layout:
		h.crew.bridge.return_home(BLOCKED)
		if not moving:
			var pair := quarters.boarding.lifts
			pair.bridge.pose(pair.bridge.phase)
			pair.dock.pose(pair.dock.phase)
		quarters.sync_view()


func _resume_owner(h, state: Dictionary) -> void:
	if not is_instance_valid(h) or not is_same(state, _away) or h.crew.bridge.guest \
			or not h.is_inside_tree() or h.closing or h.profile != state.profile \
			or h.store.owner != state.profile or h.store.model != Fleet.INDUSTRIAL:
		return
	_away = {}
	h.studio.lift.position.y = 0.
	h.studio.set_exit_height(h.Art.LOWER_Y)
	if not enter(h):
		h._pause(true)
		h.notify(BLOCKED)
		return
	var pair := quarters.boarding.lifts
	pair.bridge.pose(1. if is_equal_approx(state.lift, pair.bridge.lower) else 0.)
	pair.dock.pose(1. if is_equal_approx(state.exit, pair.dock.lower) else 0.)
	h.apply_hull()
	h._draw_furniture()
	h._sync_service_deck()
