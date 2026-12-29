# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## +Z is the exit. All positions use the existing FieldLanding frame.
## No tweens or process callbacks. One host clock solves every mechanism.
const Kit := preload("res://scripts/frontier_art/kit.gd")
const Coast := preload("res://scripts/atlas_coast.gd")
const BERTH := Vector3(-9.18, 0., -.32)
const PIVOT := Vector3(0., 1.45, -1.94)
const HINGE := Vector3(0., .456, .189)
const BOARD := 1.94
# Fairlead position on the tapered outer rail in tools/settlers/launch.py.
const LATCH := Vector3(.613 * (1. - .091*.792), .019, .792)
const DROP := HINGE.y + .011
const RUN := sqrt(BOARD * BOARD - DROP * DROP)
const SLOPE := asin(DROP / BOARD)
const END := HINGE.z + RUN
const TOUCH := 2.48
const OPEN := 4.04
const SIDES := [-1., 1.]
const ASSETS := "res://assets/settlers/settlers_"
const MASK := 1 << 15
var hull: MeshInstance3D
var rotor: MeshInstance3D
var ramp: MeshInstance3D
var doors: Array[MeshInstance3D] = []
var legs: Array[MeshInstance3D] = []
var lines: Array[MeshInstance3D] = []
var grit: MultiMeshInstance3D
var gust_material := ShaderMaterial.new()
var jets: Array[MeshInstance3D] = []
var paint := ShaderMaterial.new()
var plume := ShaderMaterial.new()
var projection := ShaderMaterial.new()
var wash: OmniLight3D
var porch: OmniLight3D
var key: OmniLight3D
var charter: bool
var open := false
var ground := Coast.new(true)
var land: Dictionary
var sockets := PackedFloat32Array()

static func part(parent: Node3D, label: String, mesh: Mesh, finish: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.material_override = finish
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.lod_bias = .84
	piece.layers = MASK
	piece.position = at
	parent.add_child(piece)
	return piece

func mount(parent: Node3D, id: String, at := Vector3.ZERO) -> MeshInstance3D:
	return part(parent, id.to_pascal_case(), load(ASSETS + id + ".res") as Mesh, paint, at)

func _lamp(parent: Node3D, at: Vector3, tint: Color, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.omni_range = reach
	lamp.light_specular = .28
	lamp.shadow_enabled = false
	lamp.position = at
	lamp.layers = MASK
	lamp.light_cull_mask = MASK
	parent.add_child(lamp)
	return lamp

# The apron is level at the sill. A few large western triangles reach
# several millimetres up into the far shoe and the second passenger's lane.
func soil_y(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if p.length_squared() < 8.74 * 8.74:
		return 0.
	return ground.shore_height(Coast.PAD_FROM_CENTER+p, land.radius, land.angle, land.form) - Coast.GAP

func build(paid: bool, soil: Color, island: Dictionary) -> void:
	charter = paid
	land = island
	paint.shader = preload("res://shaders/settlers_finish.gdshader")
	paint.set_shader_parameter("grain", Kit.Wharf._map("grain"))
	paint.set_shader_parameter("lacquer", Color("ef593b" if paid else "ce3542"))
	hull = mount(self, "body", BERTH)
	rotor = mount(hull, "rotor", Vector3(0, 2.391, -1.945))
	ramp = mount(hull, "ramp", HINGE)
	plume.shader = preload("res://shaders/settlers_lift.gdshader")
	var cone := CylinderMesh.new()
	cone.top_radius = .225
	cone.bottom_radius = .42
	cone.height = 1.
	cone.radial_segments = 16
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var wire := CylinderMesh.new()
	wire.height = 1.
	wire.top_radius = .009
	wire.bottom_radius = .009
	wire.radial_segments = 6
	wire.rings = 1
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("d69654")
	bronze.metallic = .42
	bronze.roughness = .44
	for side: float in SIDES:
		lines.append(part(hull, "Winch", wire, bronze))
		var door := mount(hull, "leaf")
		door.scale.x = side
		doors.append(door)
		for z: float in [-.878, -2.16]:
			legs.append(mount(hull, "foot", Vector3(side * 1.31, 0, z)))
			sockets.append(soil_y(BERTH.x + side * 1.31, BERTH.z + z))
		for z: float in [-.636, -3.141]:
			jets.append(part(hull, "Lift", cone, plume, Vector3(side * 1.39, 0, z)))
	projection.shader = preload("res://shaders/settlers_shade.gdshader")
	projection.set_shader_parameter("dust", soil.lerp(Color("f2d6ae"), .61))
	projection.render_priority = -3
	part(self, "Ground", _apron(), projection)
	_debris(soil)
	wash = _lamp(hull, Vector3(0, .24, -.81), Color("59ddff"), 3.67)
	porch = _lamp(hull, Vector3(0, 1.94, -.09), Color("ffcb88"), 2.84)
	key = _lamp(self, BERTH + Vector3(1.12, 2.58, 4.62), Color("ffdeb4"), 4.82)
	pose(0.)

func _debris(soil: Color) -> void:
	grit = MultiMeshInstance3D.new()
	grit.name = "Downwash"
	grit.layers = MASK
	grit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = 64
	var rng := RandomNumberGenerator.new()
	rng.seed = 71639
	for i in batch.instance_count:
		var s := -1. if i % 2 == 0 else 1.
		var start := BERTH + Vector3(s * rng.randf_range(1.05, 1.42), .011, rng.randf_range(-.9, -.42))
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, start))
		batch.set_instance_custom_data(i, Color(rng.randf_range(1.74, 2.5), rng.randf_range(.43, .89),
				s * rng.randf_range(-.87, .256), rng.randf()))
	batch.custom_aabb = AABB(Vector3(-11., -.29, -1.95), Vector3(4., 1.13, 3.41))
	grit.multimesh = batch
	gust_material.shader = preload("res://shaders/settlers_wake.gdshader")
	gust_material.set_shader_parameter("soil", soil.lerp(Color("ffda93"), .54))
	grit.material_override = gust_material
	add_child(grit)

# An invisible sheet receives the moving penumbra. The seam follows the
# actual 64-segment mat, 28 mm above AtlasCoast's recessed terrain.
static func _apron() -> ArrayMesh:
	var pts := PackedVector3Array()
	var faces := PackedInt32Array()
	for j in range(-10, 10):
		var a := TAU * j / 64.
		var x := -8.74 * cos(a)
		var z := 8.74 * sin(a)
		var i := pts.size()
		for point: Vector2 in [Vector2(-13.3, .006 - Coast.GAP), Vector2(x, .006 - Coast.GAP),
				Vector2(x, .006), Vector2(-4.67, .006)]:
			pts.append(Vector3(point.x, point.y, z))
		if j > -10:
			for k in [i, i+2]:
				faces.append_array(PackedInt32Array([k-4,k-3,k,k,k-3,k+1]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = pts
	data[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh

func pose(t: float, dusk := .0) -> void:
	key.visible = t >= 3.
	key.position = BERTH + Vector3(.64, 1.675, lerpf(2.246, 5.962, smoothstep(4.08, 9.48, t)))
	key.light_energy = (1.36 + 2.28 * dusk) * smoothstep(3., 4.12, t)
	# Once the latches stop, only the actors and their soft key move.
	if open and t >= 4.15:
		return
	open = t >= 4.15
	# The escort brakes over the apron. A charter descends from above the
	# ridge. Both flare to the same surveyed cradle before contact.
	var flight := 1. - smoothstep(-.54, TOUCH, t)
	var high := 1. - smoothstep(-.23, TOUCH, t)
	var level := 1. - smoothstep(.07, 2.19, t)
	var sink := smoothstep(TOUCH, 2.61, t)
	var rebound := smoothstep(2.61, 2.84, t)
	var spring := .086 - .116 * sink + .03 * rebound
	var height := spring + high * (3.93 if charter else 1.34)
	var yaw := level * (-.16 if charter else -.146)
	var bank := level * (.068 if charter else -.069) * cos(1.66 * t)
	var pitch := -.098 * level + .11 * sin(PI * level) + .017 * (sink - rebound)
	hull.basis = Basis.from_euler(Vector3(pitch, yaw, bank))
	var slide := Vector3((.164 if charter else .208) * level, height, flight * (2.31 if charter else 3.07))
	hull.position = BERTH + PIVOT + slide - hull.basis * PIVOT
	var lower := smoothstep(.8, 2.05, t)
	for i in legs.size():
		var leg := legs[i]
		var floor_y := sockets[i]
		var y := lerpf(.161, floor_y - .086, lower)
		if t >= TOUCH:
			# Counterstroke keeps all four shoes planted during compression.
			y = (floor_y - (hull.transform * Vector3(leg.position.x, 0., leg.position.z)).y) / hull.basis.y.y
		leg.position.y = y
	var brace := smoothstep(2.92, OPEN, t)
	ramp.rotation.x = lerpf(-PI*.5, SLOPE, brace)
	for i in lines.size():
		var s: float = SIDES[i]
		var anchor := Vector3(s*.704, 1.568, .144)
		var latch := ramp.transform * Vector3(s*LATCH.x, LATCH.y, LATCH.z)
		var cable := latch - anchor
		var axes := Basis(Quaternion(Vector3.UP, cable.normalized()))
		axes.y *= cable.length()
		lines[i].transform = Transform3D(axes, (latch + anchor)*.5)
	var split := .647 * smoothstep(3.28, 4.15, t)
	doors[0].position.x = -split
	doors[1].position.x = split
	var power := 1. - smoothstep(2.19, 2.93, t)
	var speed := minf(t, 2.18)
	var brake := clampf((t - 2.18) / 1.35, 0., 1.)
	rotor.rotation.y = 2.64 * (speed + 1.35 * (brake - .5 * brake * brake))
	paint.set_shader_parameter("thrust", power * (.93 + .07 * sin(19.1 * t)))
	paint.set_shader_parameter("green", smoothstep(3.92, 4.12, t))
	var gust := smoothstep(.25, 1.86, t) * (1. - smoothstep(2.51, 3.22, t))
	grit.visible = t > 1.74 and t < 3.4
	if grit.visible:
		gust_material.set_shader_parameter("clock", t)
	projection.set_shader_parameter("origin", hull.position)
	projection.set_shader_parameter("facing", Vector2(sin(yaw), cos(yaw)))
	projection.set_shader_parameter("wash", gust)
	projection.set_shader_parameter("clock", t)
	projection.set_shader_parameter("contact", smoothstep(1.85, TOUCH, t))
	projection.set_shader_parameter("opening", smoothstep(.78, 1., brace))
	plume.set_shader_parameter("power", power)
	plume.set_shader_parameter("clock", t)
	for jet in jets:
		jet.visible = power > .001
		var bell := hull.transform * Vector3(jet.position.x, .297, jet.position.z)
		var travel := clampf(bell.y / hull.basis.y.y, .16, 1.42)
		jet.scale.y = travel
		jet.position.y = .297 - .5 * travel
	wash.visible = power > .001
	wash.light_energy = 1.63 * power
	porch.visible = split > 0.
	porch.light_energy = 1.22 * (split / .647)
