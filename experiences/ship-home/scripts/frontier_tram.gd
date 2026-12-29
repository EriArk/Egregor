# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local, interruptible passenger view. The caller alone commits the new
## expedition position, selects a signal, restores helm and owns this node.
const Audio := preload("rail_audio/ride.gd")
const Lane := preload("tram/lane.gd")
const Car := preload("tram/carriage.gd")
var duration := Lane.DURATION
var elapsed := 0.
var destination := Vector3.ZERO
var lens: Camera3D
var lane := Lane.new()
var car: Car
var guest := -1
var cabin: Audio
var _dolly: Node3D
var _active := false


func build(ship, trip, target_slot: int, identity := "", role := -1) -> bool:
	if lens or not is_inside_tree() or get_parent() != ship or not trip or not trip.plan:
		return false
	if not is_instance_valid(trip.model) or not trip.model.is_inside_tree():
		return false
	if not lane.plan(trip.plan.echoes, trip.bounds, trip.selected, target_slot):
		return false
	destination = lane.finish
	# One transform for the entire shot. Atlas and its sky stay untouched.
	global_transform = trip.model.global_transform
	_dolly = Node3D.new()
	_dolly.name = "Tracking"
	add_child(_dolly)
	car = Car.new()
	car.name = "ObservationCar"
	_dolly.add_child(car)
	car.mount(ship, identity, role)
	_markers()
	lens = Camera3D.new()
	_dolly.add_child(lens)
	# Set after add_child, since Home configures new exterior cameras there.
	lens.cull_mask = 1 | Car.LIGHT_LAYER
	lens.near = .19
	lens.far = 72000.
	_active = true
	step(0.)
	lens.make_current()
	return true


func depart(ship, trip, target_slot: int) -> void:
	if not _active or cabin:
		return
	cabin = Audio.new()
	add_child(cabin)
	cabin.build(ship, self, trip.plan.echoes[trip.selected], trip.plan.echoes[target_slot])


func _markers() -> void:
	# Real stationary beacons either side of the line. The full assembly
	# stays inside the 41 m envelope, including the height of each shaft.
	for info: Vector3 in [Vector3(1.16, -27., 1.55), Vector3(2.42, -28., 1.9),
			Vector3(3.79, 26., 2.7), Vector3(10.74, 24., 2.7),
			Vector3(12.31, -28., 2.1), Vector3(13.96, 13.4, 1.24)]:
		var mast := car.piece(self, "mast", car.finish)
		mast.transform = lane.frame(lane.progress(info.x)).translated_local(Vector3(info.y, -.8, 0.))
		mast.scale = Vector3.ONE * info.z
		mast.lod_bias = 4.


func step(dt: float) -> void:
	if not _active or not is_finite(dt) or dt < 0.:
		return
	elapsed = minf(duration, elapsed + dt)
	var t := elapsed
	_dolly.transform = lane.frame(lane.progress(t))
	var drive := smoothstep(.18, 4.87, t) * (1. - smoothstep(10.13, duration, t))
	car.rotation.z = -.048 + .091 * drive * sin(t * .846)
	car.position.y = .064 * sin(t * 1.37)
	car.pose(t, drive)
	_shot(t)
	if cabin:
		cabin.tick(dt)


func _shot(t: float) -> void:
	var eye: Vector3
	var focus := Vector3.ZERO
	if t < 4.15:
		# Begin looking back along the bow towards the departing landmark.
		var dolly := smoothstep(-1., 4.56, t)
		eye = Vector3(5.72, .842, -16.46).lerp(Vector3(15.25, 3.56, -11.28), dolly)
		lens.fov = lerpf(40.5, 37., dolly)
		focus = _dolly.transform.affine_inverse() * lane.source
		var origin := eye.direction_to(focus)
		focus = eye + eye.direction_to(Vector3(0, .881 + .39 * dolly, -.46)).slerp(origin, .271 - .215 * dolly)
	else:
		# Cut in to the window on the same side. Ease back far enough to
		# pick up the escort, then fall in behind for the actual arrival.
		var pull := smoothstep(5.81, 9.46, t)
		var follow := smoothstep(8.63, 14.86, t)
		var pan := smoothstep(3.36, 7.23, t)
		eye = Vector3(4.58, .478, -2.37 + 2.36 * pan)
		eye = eye.lerp(Vector3(16.18, 3.46, 9.78), pull)
		eye = eye.lerp(Vector3(7.12, 4.49, 21.46), follow)
		focus = Vector3(1.09, .317, -1.91 + .738 * pan).lerp(Vector3(0, 1.16, -.068), pull)
		# Leave headroom for the high port nacelle until the escort exits
		# left. Fade the extra angle before framing the actual destination.
		var convoy := smoothstep(7.18, 8.64, t) * (1. - smoothstep(10.16, 11.97, t))
		focus.y += .87 * convoy
		var arrival := _dolly.transform.affine_inverse() * lane.target
		var weight := .482 * smoothstep(9.58, 14.45, t)
		focus = eye + eye.direction_to(focus).slerp(eye.direction_to(arrival), weight)
		lens.fov = lerpf(33., 39.5, pull) + 1.78 * convoy + (8.9 if lane.station else 2.4) * follow
	lens.transform = Transform3D(Basis.looking_at(eye.direction_to(focus)), eye)


func end() -> void:
	_active = false
	if cabin:
		cabin.drop()
		cabin = null
	hide()
	if is_instance_valid(lens) and lens.is_current():
		lens.clear_current(false)
