# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Compare the transforms that actually moved. Derivatives stay in machine
## space, so moving the whole island cannot spin up a drive. The listener
## receives only world positions, never retained pointers into Grounds.
const Lane = preload("../city_freight/lane.gd")
const COIL := Vector3(0, 1.793, 0)


class Drive:
	var key: String
	var radius: float
	var at := Vector3.INF
	var gain := 0.
	var pitch := 1.
	var previous := Vector3.INF
	var seen := -1
	var part := 0

	func _init(id: String, reach: float) -> void:
		key = id
		radius = reach

	func velocity(piece: Node3D, value: Vector3, reading: int, dt: float) -> Vector3:
		var id := piece.get_instance_id()
		var continuous := seen == reading - 1 and part == id and dt > 0. and previous.is_finite()
		var change := (value - previous) / dt if continuous else Vector3.ZERO
		previous = value
		part = id
		seen = reading
		return change if change.is_finite() else Vector3.ZERO

	func offer(point: Vector3, amount: float, rate: float) -> void:
		if point.is_finite() and is_finite(amount) and is_finite(rate):
			at = point
			gain = amount
			pitch = clampf(rate, .72, 1.28)


var tugs := [Drive.new("tug0", 58.), Drive.new("tug1", 58.)]
var rollers := [Drive.new("rollers0", 23.), Drive.new("rollers1", 23.)]
var bridge := Drive.new("crossbeam", 43.)
var turbines := [Drive.new("aero0", 74.), Drive.new("aero1", 74.)]
var pump := Drive.new("race", 31.)
var drives: Array[Drive] = []
var seat := Vector3.INF
var incoming := Vector3.INF
var _reading := 0
var _order := -1
var _batch := -1


func _init() -> void:
	drives.assign(tugs + rollers + [bridge, pump] + turbines)


func reset() -> void:
	for drive in drives:
		drive.gain = 0.
		drive.seen = -1
	seat = Vector3.INF
	incoming = Vector3.INF
	_order = -1
	_batch = -1


static func _shown(piece: Node3D) -> bool:
	return is_instance_valid(piece) and not piece.is_queued_for_deletion() and piece.is_visible_in_tree()


func _freight(freight, dt: float) -> void:
	if not freight._live() or not freight._bill.active:
		return
	if _order != freight._bill.start:
		_order = freight._bill.start
		dt = 0.
	for i in mini(2, freight._rows.size()):
		var row = freight._rows[i]
		var carrier: Node3D = row.carrier
		var sling: Node3D = row.sling
		if not _shown(carrier):
			continue
		var motor: Drive = tugs[i]
		var dock := Lane.receive(i)
		var p := carrier.position
		var landed := p.is_equal_approx(dock)
		var arrived := landed and motor.previous.is_finite() and not motor.previous.is_equal_approx(dock)
		var v := motor.velocity(carrier, p, _reading, dt)
		var speed := v.length()
		var pallet := _shown(sling)
		var coupled := pallet and sling.position.is_equal_approx(p)
		# The carrier starts its empty climb while the row still says
		# UNLOAD. Only a seated, visible sling weighs down the field.
		if coupled and v.y < 0. and speed < 46.:
			incoming = sling.global_position
			if arrived and speed < 2.8:
				seat = incoming
		# Idle drift peaks below .09 m/s. Let the motor die away in the
		# last centimetres of braking, before the single shoe contact.
		var parked := absf(p.distance_to(Lane.pad(i)) - 1.31) < .043 and not coupled
		if speed > .14 and speed < 46. and not landed and not parked:
			var effort := minf(1., speed / 29.)
			var lift := clampf(v.y / 16., -.55, 1.)
			var load := 1. if coupled else 0.
			var brake := smoothstep(1.83, 5., speed) if coupled and v.y < 0. else smoothstep(.14, 1.5, speed)
			var gain := .038 + .032 * effort + .027 * load + .016 * lift
			motor.offer(carrier.to_global(COIL), gain * brake, .82 + .24 * effort + .081 * load + .11 * lift)
		if not pallet:
			continue
		var rail: Drive = rollers[i]
		var slide := rail.velocity(sling, sling.position, _reading, dt)
		if coupled or absf(slide.y) > .01 or absf(slide.x) > .01:
			continue
		# The same pallet rides the truck at dispatch and the short
		# roller bed at reception. Neither has a free-running audio clock.
		var travel := absf(slide.z)
		if travel > .013 and travel < 8.:
			var intake := slide.z > 0.
			var drive := minf(1., travel / (1.64 if intake else 6.9))
			rail.offer(sling.global_position, (.094 if intake else .074) * sqrt(drive),
					(.78 if intake else .91) + drive * .31)


func _yard(line, dt: float) -> void:
	if not line.active or not line._shown or not _shown(line.shaft):
		return
	if _batch != line._start:
		_batch = line._start
		dt = 0.
	# The western bridge carries a crab and a telescoping vertical tool.
	# The loft's sling, capstan and press already belong to Harbour.
	var axes := Vector3(line.head.position.x, line.spindle.position.y, line.travelling.position.z)
	var v := bridge.velocity(line.shaft, axes, _reading, dt)
	var speed := v.length()
	if speed < .028 or speed > 14.:
		return
	var stroke := minf(1., absf(v.y) / 2.4)
	var traverse := minf(1., Vector2(v.x, v.z).length() / 3.3)
	var strain := stroke * (1. if v.y > 0. else .63)
	var press := .012 if line.casting and line.arc.visible else 0.
	var gain := .037 + .033 * traverse + .034 * strain + press
	bridge.offer(line.shaft.global_position, gain * smoothstep(.028, .48, speed),
			.8 + .19 * traverse + .21 * strain)


static func _load(state: Dictionary, key: String, full: float) -> float:
	var n: Variant = state.get(key)
	if n is float or n is int:
		return clampf(float(n) / full, 0., 1.) if is_finite(float(n)) else 0.
	return 0.


func _park(park, state: Dictionary, dt: float) -> void:
	if not park._generation or not park._water:
		return
	var water := _load(state, "water_kw", 117.)
	var wheel: Node3D = park._water.wheel
	if water > 0. and _shown(wheel):
		var v := pump.velocity(wheel, wheel.basis.x.normalized(), _reading, dt)
		var rate := v.length()
		if rate > .01 and rate < 1.94:
			var wash := .94 + .06 * sin(9. * park._water.phase)
			pump.offer(wheel.global_position, (.035 + .055 * water) * wash, .74 + rate * .36)
	var wind := _load(state, "wind", 1.)
	if wind <= 0.:
		return
	var gen = park._generation
	for i in mini(2, gen.rotors.size()):
		var rotor: Node3D = gen.rotors[i]
		if not _shown(rotor):
			continue
		var runner: Drive = turbines[i]
		# A unit vector remains continuous at 2π and removes the scale
		# difference between the two castings. Three foils pass the mast.
		var edge := runner.velocity(rotor, rotor.basis.x.normalized(), _reading, dt)
		var angular := edge.length()
		if angular > .01 and angular < 2.1:
			var pass_by := .87 + .13 * cos(3. * gen.angles[i])
			runner.offer(rotor.global_position, .098 * wind * pass_by, .75 + angular * .232)


func read(isle, dt: float) -> void:
	_reading += 1
	seat = Vector3.INF
	incoming = Vector3.INF
	for drive in drives:
		drive.gain = 0.
	_freight(isle.freight, dt)
	_yard(isle.foundry.line, dt)
	_park(isle.park, isle.grid.state, dt)
