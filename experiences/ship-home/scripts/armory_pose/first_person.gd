# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## PilotSight hides the entire presenter at the eye. Render its solved pose
## with the existing close-range gloves. Never feed this miniaturised model
## or its perspective correction into a trace, a peer packet or the SDK.
const Glove = preload("../tool_grip.gd")
const Gesture = preload("gesture.gd")
const Harness = preload("harness.gd")
var _models := {}
var _gloves: Array[MeshInstance3D] = []
var _layer := 0


func _ready() -> void:
	for i in 2:
		var hand := MeshInstance3D.new()
		hand.mesh = Glove.glove()
		hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hand)
		_gloves.append(hand)


func place(camera: Camera3D, item: Dictionary, beat: Dictionary, plan: Dictionary,
		view: Basis, head: String, away: bool) -> Vector3:
	var s := 1. if plan.side == "R" else -1.
	var previous: Node3D = _models.get("Primary")
	var main := Harness.ensure(self, _models, "Primary", item, "hand", plan.side, head)
	Gesture.motion(main, beat)
	main.visible = not away
	var paired: bool = item.sku in Gesture.Gear.PAIRS
	var second: Node3D
	if paired:
		second = Harness.ensure(self, _models, "Partner", item, "hand", "L" if s > 0. else "R")
		Gesture.motion(second, beat, true)
	else:
		Harness.discard(_models, "Partner")
	var zoom := clampf(tan(deg_to_rad(camera.fov * .5)) / tan(deg_to_rad(34.)), .35, 1.45)
	var depth := .69 if item.sku == "bow" else .55
	var lateral := lerpf(.239, .133, beat.aim)
	var drop := lerpf(.227, .166, beat.aim)
	var basis: Basis = view.transposed() * plan.grip.basis
	var at := Vector3(s * lateral * zoom, -drop * zoom, -depth)
	if item.sku in Gesture.READY:
		basis = Basis(Vector3.UP, s * .175 * zoom) * Basis(Vector3.RIGHT, .098 * zoom) * basis
		at.z += beat.kick * .046
		at.y += beat.kick * .021
	else:
		var arm: Vector3 = view.transposed() * (plan.grip.origin - plan.other.origin)
		at.x = clampf(arm.x * .72, -.34, .34) * zoom
		at.y += clampf(arm.y * .64, -.091, .159) * zoom
	at.y -= .27 * (1. - beat.raise_weight)
	var ratio := .31
	# The nock and a long buttstock must stay beyond the near plane.
	var offset: Vector3 = view.transposed() * (plan.other.origin - plan.grip.origin)
	if plan.linked:
		offset = basis * (plan.grip.basis.transposed() * (plan.other.origin - plan.grip.origin))
	at.z = minf(at.z, -camera.near / ratio - maxf(.299, offset.z) - .062)
	scale = Vector3.ONE * ratio
	main.transform = Transform3D(basis, at)
	if paired:
		second.transform = Transform3D(view.transposed() * plan.other.basis, at + offset)
	for i in 2:
		var hand := _gloves[i]
		var sign_side := s if i == 0 else -s
		var axes: Basis = basis if i == 0 else view.transposed() * plan.other.basis
		if i == 1 and plan.helper == "cradle":
			axes = basis * Basis(Vector3.BACK, -sign_side * 1.17)
		if item.sku not in Gesture.READY:
			axes = Basis.IDENTITY.slerp(axes, .34)
		hand.transform = Transform3D(axes * Basis.from_scale(Vector3(sign_side, 1., 1.)),
			at if i == 0 else at + offset)
	var layer := 1 << 17 if camera.get_cull_mask_value(18) else 1
	if layer != _layer or not is_instance_valid(previous) or previous != main:
		_layer = layer
		for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
			mesh.layers = layer
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	show()
	return (main.get_node("Tip") as Marker3D).global_position


func show_throw(world: Transform3D) -> void:
	# The pilot's full-size model is hidden inside the presenter in this view.
	# Put the same ring back into the world until it reaches the glove again.
	var ring: Node3D = _models.Primary
	ring.global_transform = world
	ring.show()
