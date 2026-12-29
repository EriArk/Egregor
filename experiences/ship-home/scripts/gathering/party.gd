# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One visit to the common kitchen. The host owns invitations, state and cuts.
const Diner := preload("diner.gd")
const MARKS := [Vector3(.48, 0., -2.78), Vector3(-1.9, .45, -1.38), Vector3(1.9, .45, -1.38)]
const FACING := [-.17, PI * .5, -PI * .5]
const PORTRAIT_FOV := 42.
var diners: Array[Diner] = []
var _clock := .0
var _present := 0


func build(spec: Dictionary) -> void:
	drop()
	var people: Array = spec.get("people", [])
	for i in mini(people.size(), 3):
		var diner := Diner.new()
		diner.name = ["Cook", "LeftGuest", "RightGuest"][i]
		diner.transform = Transform3D(Basis(Vector3.UP, FACING[i]), MARKS[i])
		diner.visible = i == 0
		add_child(diner)
		diner.prepare(i, people[i], spec.get("biome", "orchard"), spec.get("light", 1))
		diners.append(diner)
		if i == 0:
			_blocker(diner, spec.get("layer", 0))
	if not diners.is_empty():
		_present = 1
		diners[0].pose(.0, .0, Vector3(.0, 1.15, 2.9), -1, .0, false)


func _blocker(host: Node3D, layer: int) -> void:
	if not layer:
		return
	var body := StaticBody3D.new()
	body.name = "Apron"
	body.collision_layer = layer
	body.collision_mask = 0
	host.add_child(body)
	var node := CollisionShape3D.new()
	var volume := CylinderShape3D.new()
	volume.height = 1.13
	volume.radius = .297
	node.shape = volume
	node.position.y = volume.height * .5
	body.add_child(node)


func tick(dt: float, eye_global: Vector3, state: Dictionary) -> void:
	if diners.is_empty() or not is_finite(dt) or dt < .0:
		return
	_clock += dt
	var count := clampi(1 + int(state.get("guests", 0)), 1, diners.size())
	var speaker := int(state.get("talking", -1))
	if speaker < 0 or speaker >= count:
		speaker = -1
	var toast := clampf(state.get("toast", .0), .0, 1.)
	var eye := to_local(eye_global) if is_inside_tree() else eye_global
	var previous := _present
	if count != previous:
		for i in range(1, diners.size()):
			diners[i].visible = i < count
		_present = count
	for i in count:
		var diner := diners[i]
		var focus := _attention(diner, speaker, eye, toast, state)
		diner.pose(.0 if i >= previous else dt, _clock, diner.transform.affine_inverse() * focus,
				speaker, toast, state.get("voiced", true))


func _attention(diner: Diner, speaker: int, eye: Vector3, toast: float, state: Dictionary) -> Vector3:
	if speaker >= 0:
		return diners[speaker].transform * diners[speaker].portrait_eye
	var t := _clock + diner.phase
	if toast > .04:
		# Include the pilot in the toast. Until the cups rise the diners
		# look to the cook, then follow the invitation round to the near seat.
		var pilot := Vector3(.0, 1.14, .09)
		if not diner.seated:
			return pilot
		var host := diners[0].transform * diners[0].portrait_eye
		return host.lerp(pilot, smoothstep(.09, .7, toast))
	if state.get("tending", false) and diner.slot != 1:
		return Vector3(-3.52, 1.04, .8)
	var near := eye.distance_squared_to(diner.position) < 5.4
	if not near and _present > 1 and sin(t * .83) > -.46:
		var peer := 1 if diner.slot == 0 else 0
		if _present == 3 and sin(.59 * t) < -.23:
			peer = 1 if diner.slot == 2 else 2
		return diners[peer].transform * diners[peer].portrait_eye
	if not near and sin(t * .74) < -.57:
		return Vector3(0., .78 if state.get("ready", false) else .71, -1.38)
	return eye


## The camera remains steady while the guest nods. Position the reference
## eyeline on an off-axis ray; no camera offsets or UI changes are required.
func lens(seat: int) -> Transform3D:
	if diners.is_empty():
		return Transform3D.IDENTITY
	var diner := diners[clampi(seat, 0, diners.size() - 1)]
	var aspect := 16. / 9.
	if is_inside_tree():
		var size := get_viewport().get_visible_rect().size
		if size.y > .0:
			aspect = size.x / size.y
	var half := tan(deg_to_rad(PORTRAIT_FOV * .5))
	var dx := .39 * aspect * half
	var dy := .23 * half
	var dist := maxf(1.19, 1.89 / maxf(1., aspect))
	var yaw := diner.portrait_yaw - atan(dx)
	var pitch := -diner.portrait_pitch - atan(dy)
	var basis_local := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var origin := diner.portrait_eye + basis_local * Vector3(dx, -dy, 1.) * dist
	return diner.transform * Transform3D(basis_local, origin)


func drop() -> void:
	for diner in diners:
		if is_instance_valid(diner):
			diner.free()
	diners.clear()
	_present = 0
	_clock = .0
