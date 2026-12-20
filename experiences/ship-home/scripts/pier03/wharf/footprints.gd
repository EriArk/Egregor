# SPDX-License-Identifier: GPL-3.0-or-later
## Collision in Pier 03's authoring space. Up is Y, the plank tops are Y=0.
extends StaticBody3D

const STALL := Vector3(-8.85, 0, -14.55)
const STALL_YAW := 14.0 * PI / 180.0
const POST := Vector3(-1.36, 0.0, -18.95)
const APPROACH := [-13.7, -10.65, -9.28, -7.92, -6.55, -5.18, -3.82, -2.45, 4.0]

# Same landward splay as tools/pier03/wharf/forge.py.
static func _edge(x: float, z: float) -> float:
	return x + 0.481 * smoothstep(-10.65, -2.45, z) * smoothstep(-6.0, -2.7, x)

static func on_deck(p: Vector3) -> bool:
	if p.z >= -20.5 and p.z <= -13.7:
		return p.x >= -13.5 and p.x <= 0.82
	if p.z < -13.7 or p.z > 4.0:
		return false
	var left := -13.5 if p.z <= -9.83 else _edge(-5.6, p.z)
	return p.x >= left and p.x <= _edge(-2.0, p.z)

func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	_deck()
	_rails()
	_station()
	_nursery()

func _shape(label: String, solid: Shape3D, at: Vector3, yaw := 0.) -> void:
	var node := CollisionShape3D.new()
	node.name = label
	node.shape = solid
	node.position = at
	node.rotation.y = yaw
	add_child(node)

func _box(label: String, at: Vector3, size: Vector3, yaw := 0.) -> void:
	var solid := BoxShape3D.new()
	solid.size = size
	_shape(label, solid, at, yaw)

func _post(label: String, at: Vector3, radius: float, height: float) -> void:
	var solid := CylinderShape3D.new()
	solid.radius = radius
	solid.height = height
	_shape(label, solid, at + Vector3.UP * height * 0.5)

func _deck() -> void:
	# The transverse landing joins both sections without collision seams
	# at every plank. Leave the eastern rim free for the hinged gangway.
	_box("Landing", Vector3(-6.34, -0.1, -17.1), Vector3(14.32, 0.2, 6.8))
	_box("Market", Vector3(-9.55, -0.1, -11.765), Vector3(7.9, 0.2, 3.87))
	for i in range(1, APPROACH.size()):
		var points := PackedVector3Array()
		for z: float in [APPROACH[i - 1], APPROACH[i]]:
			for x: float in [-5.6, -2.0]:
				for y: float in [-0.2, 0.0]:
					points.append(Vector3(_edge(x, z), y, z))
		var hull := ConvexPolygonShape3D.new()
		hull.margin = 0.001
		hull.points = points
		_shape("Approach%d" % i, hull, Vector3.ZERO)

func _line(label: String, a: Vector3, b: Vector3, height: float) -> void:
	var axis := b - a
	_box(label, (a + b) * 0.5 + Vector3.UP * (0.11 + height * 0.5),
		Vector3(0.062, height, axis.length()), atan2(axis.x, axis.z))

func _rails() -> void:
	var front := Vector3(_edge(-5.34, -1.56), 0, -1.56)
	var bend := Vector3(_edge(-4.857, -6.32), 0, -6.32)
	var cart := Vector3(-5.35, 0, -10.97)
	var end := Vector3(-6.57, 0, -20.24)
	_post("ShoreLamp", front, 0.19, 1.26)
	_post("PathLamp", bend, 0.19, 1.335)
	_post("MarketLamp", cart, 0.19, 1.31)
	_post("FenderLamp", end, 0.18, 1.16)
	_line("ShoreHawser", front, bend, 0.71)
	_line("PathHawser", bend, cart, 0.68)
	_line("CartHawser", cart, Vector3(-7.333, 0, -10.935), 0.61)
	_line("FenderHawser", end, Vector3(-11.82, 0, -20.24), 0.48)
	for point: Vector2 in [Vector2(-5.26, -8.28), Vector2(-2.202, -8.35),
			Vector2(-7.95, -20.24), Vector2(-11.82, -20.24)]:
		_post("Bollard", Vector3(_edge(point.x, point.y), 0, point.y), 0.18, 0.69)
	_box("Luggage", Vector3(_edge(-2.791, -8.36), 0.236, -8.36), Vector3(0.71, 0.472, 0.42), -0.16)

func _station() -> void:
	const ARCH := Vector3(-0.81, 0, -18.95)
	for side: float in [-1., 1.]:
		var offset := Vector3(1.48 * side, 0, 0).rotated(Vector3.UP, -0.032)
		_post("Mast", ARCH + offset, 0.115, 2.51)
	_box("DepartureArch", ARCH + Vector3(0, 2.179, 0.012), Vector3(3.31, 0.42, 0.16), -0.032)
	_box("TicketBase", POST + Vector3.UP * 0.35, Vector3(0.56, 0.7, 0.39), -0.032)
	_box("TicketPunch", POST + Vector3(0, 0.986, 0.032), Vector3(0.77, 0.588, 0.56), -0.032)
	_box("Crates", Vector3(0.19, 0.68, -18.286), Vector3(0.72, 1.36, 0.65), -0.04)
	_post("RopeCoil", Vector3(-0.858, 0, -17.723), 0.47, 0.224)

func _stall_point(x: float, y: float, z: float) -> Vector3:
	return STALL + Vector3(x, y, z).rotated(Vector3.UP, STALL_YAW)

func _riser() -> void:
	_box("Dais", _stall_point(.95, .145, -1.249), Vector3(1.46, .29, 1.072), STALL_YAW)
	for side: int in [-1, 1]:
		# A continuous slope over three treads prevents a capsule catching
		# on the stair noses on the way back to the promenade.
		var slope := ConvexPolygonShape3D.new()
		var corners := PackedVector3Array()
		for z: float in [-1.785, -.713]:
			for end: int in 2:
				var x := .95 + side * (.73 + end * .636)
				corners.append(Vector3(x, -.024, z))
				corners.append(Vector3(x, .29 * (1 - end), z))
		slope.margin = .001
		slope.points = corners
		_shape("Treads", slope, STALL, STALL_YAW)

func _nursery() -> void:
	_riser()
	_box("Display", Vector3(-8.553, 0.485, -10.956), Vector3(2.425, 0.97, 1.294), 0.071)
	_box("Seedlings", Vector3(-8.574, 1.172, -11.249), Vector3(2.25, 0.41, 0.51), 0.071)
	_box("SpareCrate", Vector3(-7.392, 0.248, -10.236), Vector3(0.522, 0.496, 0.41), 0.184)
	_box("Planter", Vector3(-9.966, 0.55, -11.063), Vector3(0.51, 1.1, 0.54), -0.076)
	# The open working aisle behind the counter has a real exit at the till.
	_box("Counter", _stall_point(0, 0.43, -0.261), Vector3(5.36, 0.86, 0.84), STALL_YAW)
	_box("Stock", _stall_point(-0.95, 0.99, -0.32), Vector3(3.05, 0.26, 0.61), STALL_YAW)
	_box("Till", _stall_point(2.223, 1.047, -0.258), Vector3(0.47, 0.39, 0.36), STALL_YAW + 0.26)
	_box("Shelf", _stall_point(0, 0.437, -2.071), Vector3(5.35, 0.874, 0.482), STALL_YAW)
	_box("SideShelf", _stall_point(-2.517, 0.427, -1.255), Vector3(0.558, 0.854, 1.821), STALL_YAW)
	_box("SeedBins", _stall_point(-3.171, 0.52, -0.495), Vector3(0.768, 1.04, 0.628), STALL_YAW)
	for x: float in [-3.02, -3.399]:
		_post("Pot", _stall_point(x, 0, 0.18), 0.196, 0.35)
	for z: float in [-0.079, -2.071]:
		for x: float in [-2.65, 2.65]:
			_post("CanopyPost", _stall_point(x, 0, z), 0.126, 2.72)
		_box("Lintel", _stall_point(0, 2.633, z), Vector3(5.46, 0.223, 0.16), STALL_YAW)
	# Arch over the service aisle. A flat bounding box would block a jump
	# before the player reaches the cloth, especially near the centre.
	var canopy := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for i in 9:
		var t := i * 0.25 - 1.
		var h := 2.917 + 0.612 * (1. - t * t)
		for x: float in [-2.969, 2.969]:
			points.append(Vector3(x, h, -0.977 + 1.737 * t))
	canopy.points = points
	_shape("Canvas", canopy, STALL, STALL_YAW)
