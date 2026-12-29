# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One disposable set of field gear for a confirmed off-apron landing.
## Add beside the field hull, build once, then tick after each vertical pose.
## The prepared pad uses the ship's existing gravity rings alone.
const Leg := preload("skids/leg.gd")
const Kit := preload("skids/hardware.gd")
const Lift := preload("skids/lift.gd")
const Pad := preload("frontier_pad.gd")
const TRAVEL := 1.35
const TILT := 22.
var legs: Array[Leg] = []
var lift: Lift
var locked := false
var _kit: Kit
var _hull: Node3D
var _gravity: MultiMeshInstance3D
var _marks: MultiMeshInstance3D
var _original: Transform3D
var _lit: bool
var _target: Vector3
var _last := Vector2.INF


func _contact(point: Vector3, up: Vector3, x: float, z: float) -> bool:
	return point.is_finite() and absf(point.y) <= TRAVEL + .001 and \
			absf(point.x - x) < .002 and absf(point.z - z) < .002 and \
			up.is_normalized() and up.y >= cos(deg_to_rad(TILT)) - .0001


func build(ship, site: Dictionary) -> bool:
	if _kit or not site.get("ok", false) or not is_instance_valid(ship):
		return false
	if not (site.get("feet") is PackedVector3Array and site.feet.size() == 4 and
			site.get("normals") is PackedVector3Array and site.normals.size() == 4):
		return false
	for key in ["center", "hull", "gate", "gate_normal", "toe"]:
		if not site.get(key) is Vector3 or not site[key].is_finite():
			return false
	if not (site.get("yaw") is float or site.get("yaw") is int) or not is_finite(site.yaw):
		return false
	var frame := Transform3D(Basis(Vector3.UP, site.yaw), site.center)
	var local := frame.inverse()
	var footprint := Pad.BISON if ship.industrial else Pad.SAUCER
	var supports: Array[Leg] = []
	for i in 4:
		var point: Vector3 = local * site.feet[i]
		var normal: Vector3 = local.basis * site.normals[i]
		var x := -footprint.x if i % 2 == 0 else footprint.x
		var z := footprint.z + (-footprint.y if i < 2 else footprint.y)
		if not _contact(point, normal, x, z):
			return false
		supports.append(Leg.new(point, normal.normalized()))
	var gate: Vector3 = local * site.gate
	var up: Vector3 = local.basis * site.gate_normal
	var toe: Vector3 = local * site.toe
	if not _contact(gate, up, 5.85, 3.85) or not _contact(toe, Vector3.UP, 6.95, 2.60):
		return false
	if (local * Vector3(site.hull)).distance_to(Vector3.UP * 5.35) > .002:
		return false

	name = "FieldSkids"
	transform = frame
	legs = supports
	_hull = ship
	_gravity = ship.gravity
	_original = _gravity.transform
	_lit = _gravity.visible
	_target = site.hull
	_kit = Kit.new(self, ship.industrial)
	for i in 4:
		legs[i].collision(_kit, i)
	lift = Lift.new(_kit, legs[3], gate, up.normalized(), toe, ship.industrial)
	var gap := Vector3.UP * Leg.Coast.GAP
	_marks = _kit.imprint(legs, gate - gap, up.normalized(), toe - gap)
	tick(0.)
	return true


func tick(blend: float) -> void:
	if not _kit or not is_instance_valid(_hull):
		return
	var offset := _hull.position - _target
	var rise := maxf(0., offset.y)
	var deploy := clampf(blend, 0., 1.)
	# A skipped approach, cancelled turn or new target can change the
	# hull pose in one step. Never leave a walkable platform at a stale site.
	if absf(offset.x) > .002 or absf(offset.z) > .002 or offset.y < -.001 \
			or not _hull.basis.is_equal_approx(basis):
		deploy = 0.
	var pose := Vector2(rise, deploy)
	if pose == _last:
		return
	_last = pose
	# Neither the airborne car nor a half-extended leg is a walking surface.
	var landed := deploy >= .999 and rise <= .001
	if landed != locked:
		locked = landed
		_kit.body.collision_layer = Kit.WALK if locked else 0
	visible = deploy > .14
	var pressure := 0.
	if visible:
		# During extraction keep the folded kit between the outer skin
		# and the cabin roof, above both lift openings.
		_kit.paint.set_shader_parameter(&"ceiling", (global_position.y + 4.72 + rise
				if deploy < .46 else 1.e8))
		for i in 4:
			legs[i].solve(rise, deploy)
			legs[i].draw(_kit, i)
			pressure += .25 * legs[i].pressure
		_kit.paint.set_shader_parameter(&"ready", smoothstep(.94, 1., deploy) * pressure)
		lift.draw(_kit, rise, deploy)
		_marks.visible = pressure > .04
		# The pressure plates seat before the lift and its hinged toe.
		_marks.multimesh.visible_instance_count = 4 + int(deploy > .96) + int(locked)
	# Collapse the stock pulses back into their own ports under load.
	# Keep the existing shader, cycle, material and emitter positions intact.
	_gravity.visible = _lit and pressure < .999
	var thrust := Vector3(1., maxf(.001, 1. - pressure), 1.)
	_gravity.transform = Transform3D(Basis.from_scale(thrust),
			Vector3.DOWN * 1.49 * (1. - thrust.y)) * _original


func _exit_tree() -> void:
	if is_instance_valid(_gravity):
		_gravity.transform = _original
		_gravity.visible = _lit
