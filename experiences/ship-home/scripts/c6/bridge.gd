# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/pilot_transfer.gd"
## Mount once under Decks.build(). No scene, input polling or second flight
## simulation. The existing ShipWalker owns the physics tick and hand IK.
const D := preload("decks.gd")
const C := preload("command_chair.gd")
const Instruments := preload("bridge_instruments.gd")
const ORIGIN := D.RAIL + C.AXLE + Vector3(0., .02, -.03)
var root: Node3D
var art: ShipInterior
var instruments := Instruments.new()
var _pilot: ShipWalker
var _old_helm: ShipInterior
var _old_transfer


func _init(room: Node3D, builder: ShipInterior = null) -> void:
	if room.has_node("Command") or (builder and (is_instance_valid(builder.helm_root)
			or not builder.helm_keys.is_empty() or not builder.helm_dials.is_empty())):
		push_error("C6 requires an unoccupied cabin and helm binding")
		return
	art = builder if builder else ShipInterior.new()
	art.trim.industrial = true
	root = Node3D.new()
	root.name = "Command"
	root.transform = D.mount("helm")
	art.helm_root = Node3D.new()
	art.helm_root.name = "Rail"
	art.helm_root.transform = root.transform.affine_inverse() * D.mount("rail")
	root.add_child(art.helm_root)
	var press := C.Press.new(art)
	var seat := C.new()
	art.chair = seat
	seat.build(press)
	instruments.build(press)
	press.free()
	art.register_helm_body(art.helm_root)
	root.ready.connect(seat.cache_bounds, CONNECT_ONE_SHOT)
	room.add_child(root)


# The stock transfer and SDK mix walking positions and world coordinates.
# Refuse a scaled or displaced gameplay frame instead of warping the pilot.
func attach(w: ShipWalker) -> bool:
	if not is_instance_valid(root) or not root.is_inside_tree() or is_instance_valid(_pilot) \
			or not is_instance_valid(w) or not w.is_inside_tree() or w.seated or w.stationary \
			or w.helm_transfer.active or w.transfer.active or root.get_world_3d() != w.get_world_3d() \
			or not root.global_transform.is_equal_approx(D.mount("helm")) \
			or not w.transform.is_equal_approx(w.global_transform):
		return false
	_pilot = w
	_old_transfer = w.helm_transfer
	_old_helm = w.helm
	others = _old_transfer.others
	w.helm = art
	w.helm_transfer = self
	return true


func detach() -> bool:
	if active:
		return false
	if is_instance_valid(_pilot):
		if _pilot.seated or _pilot.helm_transfer != self or _pilot.helm != art:
			return false
		_pilot.helm = _old_helm
		_pilot.helm_transfer = _old_transfer
	_pilot = null
	_old_helm = null
	_old_transfer = null
	others = Callable()
	return true


## Only the port approach is available. Do not invite a pilot standing on
## the lift or someone passing the same XZ location on the lower deck.
func station(feet: Vector3) -> String:
	if active or not feet.is_finite() or feet.y < D.UPPER - .002 or feet.y > D.UPPER + .045:
		return ""
	var p := Vector3(feet.x, D.UPPER, feet.z)
	if not D.supports(p) or p.x > -.12:
		return ""
	for i in [1, 2]:
		if Geometry3D.get_closest_point_to_segment(p, D.PILOT[i], D.PILOT[i + 1]).distance_to(p) <= .15:
			return "pilot"
	return ""


func plan(w, entering: bool) -> bool:
	if active or not is_instance_valid(_pilot) or w != _pilot or not is_instance_valid(root) \
			or w.helm != art or w.helm_transfer != self or w.transfer.active:
		return false
	if entering and (not w.can_explore() or w.motor.crouched or w.gear_open or w.pad_overlay
			or w.require_neutral or w.parkour.mode != "" or station(w.position).is_empty()):
		return false
	side = -1
	start = w.position if entering else D.PILOT[1]
	behind = D.PILOT[2]
	edge = D.PILOT[3]
	if start.distance_to(edge) < .355 or start.x < -.47:
		behind = start.lerp(edge, .49)
	return clear(w)


func clear(w) -> bool:
	# Include hidden visitors at the C6 seat as well as the common path,
	# floor, capsule, moving obstacles and hinge sweeps checked by the base.
	if others.is_valid():
		for guest: Vector3 in others.call():
			if not guest.is_finite() or (absf(guest.y - D.UPPER) < 1.30 and
					guest.slide(Vector3.UP).distance_to(ORIGIN.slide(Vector3.UP) + Vector3.BACK * .28) < .72):
				return false
	return super.clear(w)


func finish(w, seated: bool) -> void:
	super.finish(w, seated)
	if seated:
		# sit() has a fixed walking origin. The rig and its measured eyes
		# already track the real pelvis, the anonymous pilot uses fixed offsets.
		var correction: Vector3 = w.position - ORIGIN
		w.position = ORIGIN
		if w.skeleton:
			w.visual.position += correction
			w.pilot_pivot.position += correction
		else:
			w.guest_pose(1., 1.)
		w.reset_physics_interpolation()


func camera(w, walking: Vector3, load: float) -> void:
	# Keep first-person, fov, near plane and the exact seated endpoints.
	# The tall saucer orbit would cross the C6 roof and the aft bulkhead.
	super.camera(w, walking, load)
	if first_person:
		return
	var cam: Camera3D = w.pilot_camera
	var focus := walking.lerp(art.chair.pivot.global_position, load) + Vector3.UP * .82
	var at := Vector3(-.85, 1.418, -2.48).lerp(Vector3(-.66, 1.469, -3.69),
		smoothstep(.42, .82, t))
	var aim := focus.lerp(Vector3(0., 1.043, -4.88), smoothstep(.52, .81, t))
	var shoulder := Transform3D(Basis.looking_at(aim - at), at)
	var blend := smoothstep(0., .28, t) * (1. - smoothstep(.75, .96, t))
	cam.global_transform = cam.global_transform.interpolate_with(shoulder, blend)
