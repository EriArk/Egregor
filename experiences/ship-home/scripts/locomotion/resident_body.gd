# SPDX-License-Identifier: GPL-3.0-or-later
extends StaticBody3D
## A resident follows the pose without imparting platform velocity.
## Start hidden so the first contact is always at the staged position.
const PERSON_LAYER := 1 << 20
const RADIUS := .24
const HEIGHT := 1.30
var _shape := CapsuleShape3D.new()
var _contact := CollisionShape3D.new()

var _layer: int

func _init(layer := PERSON_LAYER) -> void:
	_layer = layer
	hide()
	collision_layer = 0
	collision_mask = 0
	input_ray_pickable = false
	add_to_group(&"egregore_person")
	_shape.radius = RADIUS
	_contact.name = "Torso"
	_contact.shape = _shape
	add_child(_contact)
	_fit_torso(0.,HEIGHT)
	visibility_changed.connect(_visibility)

func _visibility() -> void:
	collision_layer = _layer if is_visible_in_tree() else 0

func _fit_torso(low: float, high: float) -> void:
	if not is_equal_approx(_shape.height, high - low):
		_shape.height = high - low
		_contact.position.y = (high + low) * .5
