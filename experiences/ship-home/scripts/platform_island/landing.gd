# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Coordinates in Field metres. Reuse the real depot frontage and deck.
## In frontage space +Z faces out of the shop and +X is the counter end.
const Survey := preload("../districts/survey.gd")
const Y := Vector3.UP
const EYE := .933
const EDGE := .65
const CORNER := Vector3(-.077, .0, .251)

var front: Transform3D
var socket: Transform3D
var guest: Transform3D
var portrait: Transform3D
var resident: Transform3D
var resident_portrait: Transform3D
var setback: float
var lot: Dictionary

func _init(plan: Survey) -> void:
	var index := plan.plots.find_custom(func(item: Dictionary): return item.kind == "depot")
	if index < 0:
		return
	lot = plan.plots[index]
	var origin := Vector3(lot.center[0], lot.center[1], lot.center[2])
	front = Transform3D(Basis(Y, lot.yaw), origin).translated_local(Vector3(.0, .20, lot.depth * .5))
	var node: Array = plan.road[lot.road_node]
	setback = (Vector3(node[0], node[1], node[2]) - front.origin).dot(front.basis.z)
	socket = front.translated_local(Vector3.RIGHT * lot.width * .5 + CORNER)
	match plan.layout:
		"mews":
			# The reader's bay opens into this side of the landing. Keep
			# its central aisle, bench ends and the trip to the door clear.
			guest = _person(-1.12, -.38, 1.02, .72)
			resident = _person(-1.12, .98, 1.02, -.86)
		"elbow":
			# The walker cuts in from the depot door on this bend.
			# Move both people 15 mm further towards the side rail.
			# The narrower deck still leaves .443 m to that rail.
			guest = _person(-.665, .236, .612, 1.04)
			resident = _person(-.665, 1.225, .612, -1.04)
		"gallery":
			if lot.road_node == 0:
				# Stagger this pair in the free end so the nearer face
				# never masks the other one from the service window.
				guest = _person(-1.42, -.64, 1.1, .49)
				resident = _person(-2.12, .58, 1.1, -.41)
			else:
				# Through street. Face arrivals across the rail-side strip,
				# on either side of the optional greenhouse threshold.
				var right := _rail_slot(plan, 1.63)
				var left := _rail_slot(plan, -.91)
				guest = _person(right.x, right.y, -1.076, -.414)
				resident = _person(left.x, left.y, 1.076, -.414)
	var distance := 1.04 if plan.layout == "elbow" else 1.17
	portrait = _view(guest, distance)
	resident_portrait = _view(resident, distance)

# The only moving neighbours beside the narrow lanes use the opposite
# side. Avoid the brass rail caps as well as the uprights themselves.
func _rail_slot(plan: Survey, x: float) -> Vector2:
	var inverse := front.affine_inverse()
	var along := Vector2(x, EDGE + setback)
	var shift := 0.
	for fence in plan.fences:
		var a: Vector3 = inverse * fence[0]
		var b: Vector3 = inverse * fence[1]
		var count := ceili(a.distance_to(b) / 2.32)
		for i in count + 1:
			if i % 3 != 1 and not (count == 1 and i == 0):
				continue
			var p := a.lerp(b, float(i) / count)
			var delta := along - Vector2(p.x, p.z)
			if delta.length_squared() >= .568 * .568:
				continue
			var offset := delta.x
			var push := .272 - absf(offset)
			if push > .0:
				shift = push if offset > .0 else -push
	return Vector2(x + shift, EDGE)

func _person(x: float, z: float, dx: float, dz: float) -> Transform3D:
	var stance := Basis.looking_at(Vector3(dx, .0, dz), Y, true)
	return front * Transform3D(stance, Vector3(x, .004, setback + z))

static func _view(person: Transform3D, distance: float) -> Transform3D:
	var eye := person * Vector3(.0, EYE + .072, distance)
	var target := person * Vector3(.0, EYE - .062, .0)
	return Transform3D(Basis.looking_at(target - eye), eye)
