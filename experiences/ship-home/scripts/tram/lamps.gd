# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One draw for the twin wakes and one for all optical glints and motes.
const CORNERS := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
const MINT := Color(.16, .91, 1., .37)
const GOLD := Color(1., .54, .13, .58)
const STEPS := 36
var light := ShaderMaterial.new()
var wake := ShaderMaterial.new()


func _quad(st: SurfaceTool, at: Vector3, size: float, dye: Color, moving := false) -> void:
	st.set_color(dye)
	st.set_uv2(Vector2(size, float(moving)))
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(CORNERS[i])
		st.add_vertex(at)


func _attach(parent: Node3D, st: SurfaceTool, label: String, ink: ShaderMaterial, reach: float) -> void:
	var g := MeshInstance3D.new()
	g.name = label
	g.mesh = st.commit()
	g.material_override = ink
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(-Vector3.ONE * reach, Vector3.ONE * (2. * reach))
	parent.add_child(g)


func mount(parent: Node3D) -> void:
	light.shader = preload("res://shaders/tram_light.gdshader")
	light.render_priority = 4
	wake.shader = preload("res://shaders/tram_wake.gdshader")
	wake.render_priority = 3
	var lamps := SurfaceTool.new()
	lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(lamps, Vector3(0, -.516, -6.84), .984, GOLD)
	_quad(lamps, Vector3(0, 1.75, -4.946), .636, MINT)
	for side: float in [-1., 1.]:
		_quad(lamps, Vector3(1.11 * side, -.774, -6.38), .614, GOLD)
		_quad(lamps, Vector3(2.565 * side, -.191, 6.266), 1.17, MINT)
		_quad(lamps, Vector3(.719 * side, -.622, 5.81), .42, Color(1., .18, .09, .52))
		for z in [-2.4, -.8, .8]:
			_quad(lamps, Vector3(.11 * side, .771, z), .445, GOLD)
	# Private, fixed seed. Sampling a ride never advances the world RNG.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8937
	for i in 136:
		var angle := rng.randf_range(-PI, PI)
		var p := Vector3(cos(angle), sin(angle), 0.) * rng.randf_range(6., 35.)
		p.z = rng.randf()
		var c := MINT if i % 4 else GOLD
		c.a = rng.randf_range(.23, .88)
		_quad(lamps, p, rng.randf_range(.018, .065), c, true)
	_attach(parent, lamps, "TrackLights", light, 69.)

	var streams := SurfaceTool.new()
	streams.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1., 1.]:
		for strand in 3:
			for i in STEPS:
				for j in [0, 1, 3, 0, 3, 2]:
					streams.set_uv(Vector2(float(i + (j >> 1)) / STEPS, (j % 2) * 2. - 1.))
					streams.add_vertex(Vector3(side, strand, 0.))
	_attach(parent, streams, "TwinWake", wake, 23.)


func pose(t: float, power: float) -> void:
	for ink in [light, wake]:
		ink.set_shader_parameter(&"clock", t)
		ink.set_shader_parameter(&"drive", power)
