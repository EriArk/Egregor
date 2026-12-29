# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Opaque cut blades, no alpha cards. Every tuft shares one indexed mesh.
## The climate owns a material per visit. Small planters share a neutral one.
const CELL := 18.
const END := 44.
const BLADES := 15
const TRIANGLES := BLADES + 2 * 4
const MAX_LAWN := 1200
# The six roof gardens share the lecture halls' near triangle budget.
const COURT_PITCH := 1.04
const WIND = preload("res://shaders/city_sward.gdshader")
static var _blade_mesh: WeakRef
static var _window_box: WeakRef

static func material(ground: ShaderMaterial = null) -> ShaderMaterial:
	if not ground and _window_box:
		var shared := _window_box.get_ref() as ShaderMaterial
		if shared:
			return shared
	var ink := ShaderMaterial.new()
	ink.shader = WIND
	ink.resource_name = "Threshold • bent grass"
	if not ground:
		_window_box = weakref(ink)
	elif ground.get_shader_parameter("occlusion"):
		ink.set_shader_parameter("shade_map", ground.get_shader_parameter("occlusion"))
	return ink

static func prototype() -> ArrayMesh:
	if _blade_mesh:
		var live := _blade_mesh.get_ref() as ArrayMesh
		if live:
			return live
	var pen := SurfaceTool.new()
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for j in BLADES:
		var ray := Vector3.BACK.rotated(Vector3.UP, 2.39996 * j)
		var root := ray * (.032 + .155 * sqrt(float(j) / BLADES)) - Vector3.UP * .13
		var edge := ray.cross(Vector3.UP).rotated(Vector3.UP, .74 * sin(2.71 * j))
		var half := edge * (.018 + .008 * cos(1.25 * j))
		var high := .94 + .29 * sin(1.72 * j)
		var tip := root + Vector3.UP * high + ray * (.094 + .054 * cos(j * 4.61))
		var normal := (Vector3.UP * .65 + ray * .71).normalized()
		var tint := Color("d8f4c6").lerp(Color.WHITE, .25 * (j % 5))
		pen.set_normal(normal)
		pen.set_color(tint)
		pen.set_uv(Vector2.ZERO)
		pen.add_vertex(root - half)
		pen.add_vertex(root + half)
		pen.set_uv(Vector2.ONE)
		pen.add_vertex(tip)
		if j % 4 == 0:
			var knee := root.lerp(tip, .57) - ray * .035 + Vector3.UP * .091
			pen.set_uv(Vector2(.5, .58))
			pen.add_vertex(knee - half * .64)
			pen.add_vertex(knee + half * .64)
			for i: int in [0, 1, 3, 3, 1, 4, 3, 4, 2]:
				pen.add_index(base + i)
			base += 5
		else:
			for i in 3:
				pen.add_index(base + i)
			base += 3
	var mesh := pen.commit()
	mesh.resource_name = "Threshold • bent blades"
	_blade_mesh = weakref(mesh)
	return mesh

# All seed functions run without renderer access. Use an island-local breeze
# phase and colour swath so adjacent cells never show a reset at their seam.
static func tint(p: Vector2, wild := false) -> Color:
	var sweep := .50 + .24 * sin(.34 * p.x + .19 * p.y) + .20 * cos(.51 * p.y - .15 * p.x)
	if wild:
		return Color("4a9062").lerp(Color("d4cb61"), sweep)
	var stripes := cos(p.x * 1.08 + p.y * .68 + .26 * sin(p.y * .32))
	return Color("369362").lerp(Color("a9d862"), sweep * .85 + .10 * stripes)

static func sow(cells: Dictionary, at: Vector3, normal: Vector3, width: float,
		height: float, turn: float, dye: Color, cell_size := CELL) -> void:
	var p := Vector2(at.x, at.z)
	var key := Vector2i((p / cell_size).floor())
	if not cells.has(key):
		cells[key] = []
	var axes := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, turn)
	var shape := axes.scaled_local(Vector3(width, height, width))
	cells[key].append([Transform3D(shape, at), dye])

# Sparse and Normal display a prefix of each cell. Shuffle once at sowing,
# not every time a player changes density or returns to shore.
static func mix_rows(cells: Dictionary, rng: RandomNumberGenerator) -> void:
	for rows: Array in cells.values():
		for i in range(rows.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var last: Array = rows[i]
			rows[i] = rows[j]
			rows[j] = last

static func draw(parent: Node3D, rows: Array, ink: ShaderMaterial, uv_scale: float,
		bank_mesh: ArrayMesh = null) -> void:
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = bank_mesh if bank_mesh else prototype()
	data.use_colors = true
	data.use_custom_data = true
	data.instance_count = rows.size()
	for i in rows.size():
		var row: Array = rows[i]
		var at: Vector3 = row[0].origin
		data.set_instance_transform(i, row[0])
		data.set_instance_color(i, row[1])
		data.set_instance_custom_data(i, Color(.5 + at.x * uv_scale, .5 + at.z * uv_scale,
			fposmod(at.x * .103 + at.z * .071, 1.), fposmod(i * .618034, 1.)))
	var node := MultiMeshInstance3D.new()
	node.name = "BentGrass"
	node.multimesh = data
	node.material_override = ink
	node.extra_cull_margin = .21
	node.visibility_range_end = 77. if bank_mesh else END
	node.visibility_range_end_margin = 2.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_to_group(&"ground_cover")
	parent.add_child(node)

# Rectangles from authored planters already have a finished top. Do not
# query the shore beneath the building, even at its outermost row.
static func rectangle(cells: Dictionary, area: Rect2, y: float, campus := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8113 + roundi(area.position.x * 1181. + area.position.y * 241. + y * 79.)
	var inside := area.grow(-.40 if campus else -.33)
	if not inside.has_area():
		return
	var pitch := maxf(COURT_PITCH if campus else .37, sqrt(inside.get_area() / MAX_LAWN))
	var width := 1.29 if campus else .84
	var nx := maxi(1, ceili(inside.size.x / pitch))
	var nz := maxi(1, ceili(inside.size.y / pitch))
	if nx * nz > MAX_LAWN:
		if nx > nz:
			nx = maxi(1, floori(float(MAX_LAWN) / nz))
		else:
			nz = maxi(1, floori(float(MAX_LAWN) / nx))
	for z in nz:
		for x in nx:
			var t := Vector2((x + rng.randf_range(.13, .87)) / nx, (z + rng.randf_range(.13, .87)) / nz)
			var p := inside.position + t * inside.size
			var edge := minf(minf(t.x, t.y), minf(1. - t.x, 1. - t.y))
			var size := rng.randf_range(.13, .21) + .085 * (1. - smoothstep(.0, .18, edge))
			sow(cells, Vector3(p.x, y, p.y), Vector3.UP, width, size, rng.randf() * TAU, tint(p))

static func planters(parent: Node3D, areas: Array, level: float, campus := false) -> Node3D:
	var root := Node3D.new()
	root.name = "GardenLawns"
	var cells := {}
	for rect: Rect2 in areas:
		rectangle(cells, rect, level, campus)
	var rng := RandomNumberGenerator.new()
	rng.seed = 66249
	mix_rows(cells, rng)
	var ink := material()
	for rows: Array in cells.values():
		draw(root, rows, ink, 0.)
	parent.add_child(root)
	return root
