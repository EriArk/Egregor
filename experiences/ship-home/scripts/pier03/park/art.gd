# SPDX-License-Identifier: GPL-3.0-or-later
## Echo Orchard gardens. All transforms are at the finished grade.
## Seats and the opening of the pavilion face local +Z.
extends RefCounted

const Wharf := preload("res://scripts/pier03/wharf/wharf.gd")
const Finish := preload("park.gdshader")
const ASSETS := "res://assets/pier03/park/"
const EDGE := 2.05
const POSTS := 1.945
const SEAT := Vector3(0, .43, .02)
const APPROACH := Vector3(0, -.43, .82)
const LAYER := 8

static var palette: WeakRef
static var matte: WeakRef

static func _material() -> ShaderMaterial:
	if palette and palette.get_ref():
		return palette.get_ref() as ShaderMaterial
	var mat := ShaderMaterial.new()
	mat.shader = Finish
	mat.resource_name = "Orchard garden"
	mat.set_shader_parameter("grain", Wharf._map("grain"))
	palette = weakref(mat)
	return mat

static func _prop(parent: Node3D, frame: Transform3D, label: String, reach: float) -> StaticBody3D:
	var prop := StaticBody3D.new()
	prop.name = label.capitalize()
	prop.transform = frame
	prop.collision_layer = LAYER
	prop.collision_mask = 0
	parent.add_child(prop)
	var art := MeshInstance3D.new()
	art.name = "Carpentry"
	art.mesh = load(ASSETS + label + ".res") as ArrayMesh
	art.material_override = _material()
	art.visibility_range_end = reach
	art.visibility_range_end_margin = 3.0
	art.extra_cull_margin = .05
	prop.add_child(art)
	# Visible foliage bends in the wind. A separate opaque caster avoids
	# submitting the fine petals, grain and iron scrollwork to every cascade.
	var mesh := art.mesh as ArrayMesh
	if mesh.shadow_mesh:
		art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var silhouette := MeshInstance3D.new()
		silhouette.name = "Shade"
		silhouette.set_meta("collision_only", true)
		silhouette.mesh = mesh.shadow_mesh
		silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		silhouette.visibility_range_end = minf(72., reach)
		var opaque := matte.get_ref() as StandardMaterial3D if matte else null
		if not opaque:
			opaque = StandardMaterial3D.new()
			opaque.cull_mode = BaseMaterial3D.CULL_DISABLED
			matte = weakref(opaque)
		silhouette.material_override = opaque
		prop.add_child(silhouette)
	return prop

static func _solid(site: StaticBody3D, title: String, shape: Shape3D, at: Vector3, yaw := 0.) -> void:
	var node := CollisionShape3D.new()
	node.name = title
	node.shape = shape
	node.position = at
	node.rotation.y = yaw
	site.add_child(node)

static func _box(site: StaticBody3D, title: String, at: Vector3, size: Vector3, yaw := 0.) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solid(site, title, shape, at, yaw)

static func _pole(site: StaticBody3D, title: String, at: Vector3, height: float, radius: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_solid(site, title, shape, at + Vector3.UP * height * .5)

static func lantern(site: Node3D, at: Vector3, reach: float, brightness: float) -> void:
	var light := OmniLight3D.new()
	light.name = "Lamp"
	light.add_to_group("street_lamp")
	light.light_color = Color("ffb969")
	light.light_energy = brightness
	light.omni_range = reach
	light.omni_attenuation = 1.37
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26.
	light.distance_fade_length = 12.
	light.position = at
	site.add_child(light)

static func seats(site: Node3D) -> Array[Marker3D]:
	var list: Array[Marker3D] = []
	for marker: Marker3D in site.find_children("OrchardSeat", "Marker3D", true, false):
		list.append(marker)
	return list

static func bench(parent: Node3D, frame: Transform3D) -> Node3D:
	var site := _prop(parent, frame, "bench", 88.)
	_box(site, "Seat", Vector3(0, .18, 0), Vector3(1.66, .5, .56))
	_box(site, "Back", Vector3(0, .681, -.253), Vector3(1.66, .502, .094))
	for side: int in [-1, 1]:
		_box(site, "Arm", Vector3(.728 * side, .52, 0), Vector3(.075, .18, .43))
	var anchor := Marker3D.new()
	anchor.name = "OrchardSeat"
	anchor.position = SEAT
	anchor.set_meta("rest", "bench")
	anchor.set_meta("seat_edge", .26)
	anchor.set_meta("approach", APPROACH)
	site.add_child(anchor)
	return site

static func lamp(parent: Node3D, frame: Transform3D) -> Node3D:
	var site := _prop(parent, frame, "lamp", 134.)
	_pole(site, "Stanchion", Vector3(0, -.27, 0), 2.76, .116)
	lantern(site, Vector3(0, 2.254, .53), 5.35, 1.06)
	return site

static func bed(parent: Node3D, frame: Transform3D, variant := 0) -> Node3D:
	var brick := variant % 2 != 0
	var site := _prop(parent, frame, "brick" if brick else "cedar", 79.)
	if brick:
		_box(site, "Soil", Vector3(0, .061, 0), Vector3(1.18, .538, 1.04))
		for side: int in [-1, 1]:
			_pole(site, "Curve", Vector3(side * .59, -.208, 0), .538, .52)
	else:
		_box(site, "Planter", Vector3(0, .075, 0), Vector3(2.22, .57, 1.04))
	return site

static func _ring(points: PackedVector3Array, apothem: float, level: float) -> void:
	for i in 8:
		var v := Vector3(0, level, apothem / cos(PI / 8.))
		points.append(v.rotated(Vector3.UP, (i + .5) * PI / 4.))

static func _hull(site: StaticBody3D, label: String, points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.margin = .001
	shape.points = points
	_solid(site, label, shape, Vector3.ZERO)

static func gazebo(parent: Node3D, frame: Transform3D, variant := 0) -> Node3D:
	var linen := variant % 2 != 0
	var site := _prop(parent, frame, "linen" if linen else "cupola", 246.)
	# One continuous collision hull under the radial floorboards. The first
	# rail is omitted so the approach to the deck stays exactly at grade.
	var points := PackedVector3Array()
	_ring(points, EDGE, -.21)
	_ring(points, EDGE, 0.)
	_hull(site, "Deck", points)
	points = PackedVector3Array()
	_ring(points, 2.204, 2.392)
	_ring(points, 2.204, 2.57)
	_ring(points, 1.06, 3.17 if linen else 3.05)
	_ring(points, .216, 3.51)
	_hull(site, "Cupola", points)
	for i in 8:
		var yaw := i * PI / 4.
		var corner := Vector3(0, -1.51, POSTS / cos(PI / 8.)).rotated(Vector3.UP, yaw + PI / 8.)
		_pole(site, "Pillar%d" % i, corner, 3.94, .113)
		if i == 0:
			continue
		var rail := Vector3(0, .46, POSTS).rotated(Vector3.UP, yaw)
		_box(site, "Balustrade%d" % i, rail, Vector3(1.52, .918, .118), yaw)
		if i in [1, 7]:
			var planter := Vector3(0, .694, 2.114).rotated(Vector3.UP, yaw)
			_box(site, "WindowBox%d" % i, planter, Vector3(1.23, .247, .294), yaw)
	for side: int in [-1, 1]:
		bench(site, Transform3D(Basis(Vector3.UP, -side * PI / 2.), Vector3(side * 1.28, 0, -.15)))
	lantern(site, Vector3(0, 2.32, 0), 4.34, .83)
	return site
