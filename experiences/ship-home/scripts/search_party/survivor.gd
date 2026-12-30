# SPDX-License-Identifier: GPL-3.0-or-later
extends "../quay_crew/gesture.gd"
## Keep the port resident, its portrait (including pinnae) and the quay
## palm solve. Only this instance poses the rig. No passenger or roster entry.
const Case = preload("case.gd")
const FieldKit = preload("kit.gd")
const Body = preload("../locomotion/resident_body.gd")
const STREET := 8 # EgregoreFlight.WALK_LAYER
const CLEAR := Body.RADIUS + .25 + .02
const STEP := .21
const SOLE := Vector3(0., -.06785, .032)
var instrument: MeshInstance3D
var _body: Body
var _walker: CharacterBody3D
var _waiting := false
var _plan
var _water := .0
var _heading := .0
var _engaged := false
var _reading := false
var _attention := .0
var _elapsed := .0
var _interval := .0
var _feet: Array[Transform3D] = []
var _step_from: Transform3D
var _step_to: Transform3D
var _turn_from := .0
var _turn_to := .0
var _step_age := STEP
var _swing := 1

func install(kit: FieldKit, plan, spring: Vector3, visitor: Vector3, stage: String) -> void:
	name = "FieldNaturalist"
	dress(Case.PERSON, "Casual_Male", "botany", Color("28756f"))
	_to_rig = (citizen.transform * rig.transform).affine_inverse()
	prepare()
	instrument = kit.probe(self)
	_plan = plan
	_waiting = not _find_stance(visitor, spring)
	if _waiting:
		hide()
		set_process(false)
	var water := spring - position
	_water = atan2(water.x, water.z)
	attend(visitor, stage)
	rotation.y = _heading
	_feet = [_contact(0, _heading), _contact(1, _heading)]
	animate(.0)
	_body = Body.new()
	# FieldKit continues the scanner ray beyond this RID, including the
	# last few centimetres to the speaker. Walls still stop the reading.
	_body.add_to_group(&"scanner_glass")
	add_child(_body)
	_body.show()

# The field renderer supplies the actual walker after sync. Own only the
# bit we added, even if a transfer replaces the entire mask before unload.
func bind_walker(walker: CharacterBody3D) -> void:
	if _walker != walker: _release_walker()
	if not is_instance_valid(walker) or not (walker.collision_mask & STREET) \
			or (walker.collision_mask & Body.PERSON_LAYER) or not is_visible_in_tree() \
			or not walker.is_inside_tree() or walker.get_world_3d() != get_world_3d(): return
	_walker = walker
	walker.collision_mask |= Body.PERSON_LAYER

func _release_walker() -> void:
	if is_instance_valid(_walker):
		_walker.collision_mask &= ~Body.PERSON_LAYER
	_walker = null

func _exit_tree() -> void:
	_release_walker()

# Talk parks the pilot before framing the portrait. Its camera excludes
# the speaker RID, but this performer's torso is a separate child.
func holding_chat(active: bool) -> void:
	_body.visible = not active

func _occupied(visitor: Vector3) -> bool:
	var delta := position - visitor
	return absf(delta.y) < Body.HEIGHT and delta.slide(U).length_squared() < CLEAR * CLEAR

# A resumed visit can put the pilot right on the last trail sample.
# Choose once, before planting either boot. Stay within the .85 m mark.
func _find_stance(visitor: Vector3, spring: Vector3) -> bool:
	if not _occupied(visitor): return true
	var away := (position - visitor).slide(U).normalized()
	if away.is_zero_approx(): away = (spring - position).cross(U).normalized()
	if away.is_zero_approx(): away = Vector3.RIGHT
	for turn: int in [0, 1, -1, 2, -2, 3, -3, 4]:
		var at := position + away.rotated(U, turn * PI * .25) * (CLEAR + .10)
		if (at - visitor).slide(U).length_squared() < CLEAR * CLEAR: continue
		var flat := Vector2(at.x, at.z)
		if not _plan.safe(flat, Body.RADIUS): continue
		at.y = _plan.floor_height(flat)
		if not at.is_finite() or absf(at.y - position.y) > .15: continue
		position = at
		return true
	return false

func attend(visitor: Vector3, stage: String) -> void:
	if _waiting and not _occupied(visitor):
		_waiting = false
		show()
		set_process(true)
		reset_physics_interpolation()
	var to_pilot := visitor - position
	_engaged = to_pilot.length() < (3.6 if _engaged else 2.75)
	_reading = stage == "decide"
	_heading = _water
	if _engaged and to_pilot.slide(U).length_squared() > .04:
		_heading = atan2(to_pilot.x, to_pilot.z)

# Points in island axes, relative to the actor origin. The two sole samples
# use the heel and toe of hands_free residents in the shared SDK bind pose.
func _ground(p: Vector3) -> float:
	var y: float = _plan.floor_height(Vector2(position.x + p.x, position.z + p.z))
	return y - position.y if is_finite(y) else .0

func _contact(i: int, yaw: float) -> Transform3D:
	var turn := Basis(U, yaw)
	var size := _to_rig.basis.inverse()
	var rest := Anatomy.rest(6 + 3 * i)
	var mid := turn * (size * (rest + SOLE))
	var dz := turn.z * size.z.z * .082
	var dx := turn.x * size.x.x * .044
	var rise := _ground(mid + dz)
	var fall := _ground(mid - dz)
	var pitch := -atan2(rise - fall, dz.length() * 2.)
	var roll := atan2(_ground(mid + dx) - _ground(mid - dx), dx.length() * 2.)
	var axes := turn * Basis(Vector3.RIGHT, pitch) * Basis(FORWARD, roll)
	mid.y = (rise + fall) * .5
	return Transform3D(axes, mid - axes * (size * SOLE))

func _pivot(dt: float) -> void:
	# Turn in short alternating steps. A planted boot stays in island space
	# until its own heel lifts, including the final half step to catch up.
	if _step_age >= STEP:
		var angle := angle_difference(rotation.y, _heading)
		var next := 1 - _swing
		var error := angle_difference(_feet[next].basis.get_euler().y, rotation.y)
		if absf(angle) < .09 and absf(error) < .09: return
		_swing = next
		_turn_from = rotation.y
		_turn_to = _turn_from + clampf(angle, -.32, .32)
		_step_from = _feet[_swing]
		_step_to = _contact(_swing, _turn_to)
		_step_age = .0
	_step_age = minf(STEP, _step_age + dt)
	var u := smoothstep(.0, STEP, _step_age)
	rotation.y = lerp_angle(_turn_from, _turn_to, u)
	var foot := _step_from.interpolate_with(_step_to, u)
	foot.origin.y += .027 * sin(PI * u)
	_feet[_swing] = foot

# Quay balance calls this for each leg. Replace the flat-deck endpoint,
# preserving both segment lengths and the planted ankle orientation.
func _ankle(leg: int, side: float) -> void:
	var boot := _feet[0 if leg == 4 else 1]
	var start := rig.get_bone_global_pose(0) * rig.get_bone_rest(leg).origin
	var target := _to_rig * (basis.inverse() * boot.origin)
	var thigh := rig.get_bone_rest(leg + 1).origin
	var shin := rig.get_bone_rest(leg + 2).origin
	var reach := target - start
	var length := clampf(reach.length(), .001, thigh.length() + shin.length() - .0001)
	var axis := reach.normalized()
	var along := (thigh.length_squared() - shin.length_squared() + length * length) / (2. * length)
	var bend := Vector3(side * .115, .0, 1.).slide(axis).normalized()
	var knee := axis * along + bend * sqrt(maxf(.0, thigh.length_squared() - along * along))
	var upper := Quaternion(thigh.normalized(), knee.normalized())
	var lower := Quaternion(shin.normalized(), (axis * length - knee).normalized())
	rig.set_bone_pose_rotation(leg, upper)
	rig.set_bone_pose_rotation(leg + 1, upper.inverse() * lower)
	rig.set_bone_pose_rotation(leg + 2, lower.inverse() * (basis.inverse() * boot.basis).get_rotation_quaternion())

# The shared page drives the existing face, including silence on reveal.
func syllable(_strength: float, seconds: float) -> void:
	citizen.talking = seconds + .13

func rest(_seconds := .0) -> void:
	citizen.talking = .0

func animate(dt: float) -> void:
	_elapsed += dt
	_pivot(dt)
	_attention = move_toward(_attention, 1. if _engaged else .0, dt * 2.4)
	var t := phase + _elapsed
	var face := smoothstep(.0, 1., _attention)
	var inspect := smoothstep(-.12, .82, sin(t * .94)) * (1. - face)
	var explain := face * smoothstep(.11, .94, sin(t * 1.57)) if _reading else .0
	var lower := minf(_feet[0].origin.y, _feet[1].origin.y) * _to_rig.basis.y.y
	var weight := .005 * sin(t * 1.32)
	balance(weight, .011 + maxf(.0, .068 - lower), .055 + .095 * inspect, -.086 * inspect)
	var glance_y := clampf(angle_difference(rotation.y, _heading), -.55, .55)
	var tilt := .21 + .16 * inspect - .29 * face + .023 * sin(t * 2.1)
	citizen.talking = maxf(.0, citizen.talking - dt)
	watch(_elapsed, Vector3(tilt, glance_y - .28 * inspect, .039 * cos(t * 1.6)),
			smoothstep(.0, .2, citizen.talking), .39 + .26 * face)
	var grip := Vector3(-.195 + .066 * inspect, .53 + .109 * inspect + .007 * sin(t * 2.26), .219)
	hold_staff(instrument, grip, .21 - .25 * inspect, -.18 + .21 * inspect)
	guide(Vector3(.187 + .042 * explain, .488 + .16 * explain, .136 + .093 * explain),
			.08 + .89 * explain, .12 * sin(t * 2.))

func _process(delta: float) -> void:
	cadence += delta
	if cadence < _interval: return
	var lens := get_viewport().get_camera_3d()
	if not lens or not lens.get_cull_mask_value(1) or not lens.is_position_in_frustum(global_position + U * .65):
		_interval = .14
		cadence = .0
		return
	var d := global_position.distance_squared_to(lens.global_position)
	_interval = .0 if d < 64. else (.05 if d < 256. else .1)
	animate(minf(cadence, .12))
	cadence = .0
