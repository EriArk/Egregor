# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Tide wand. Local origin sits inside the palm. +Y leads to the floating stone.
## Build once, including the fine metalwork. Two surfaces, no lights or per-frame script.
const GOLD := Color("efb960")
const PALE := Color("fff2b4")
const BRONZE := Color("9c522c")
const INK := Color("162037")
const BLUE := Color("15606c")
const INLAY := Color("36b7ad")
const CORE := Vector3(0, .301, 0)
static var frame: ArrayMesh
static var stone: ArrayMesh
var crystal: MeshInstance3D
var pulse: Tween

func _ready() -> void:
	if not frame:
		frame = _metalwork()
		stone = _gem()
	_mount("Meridian", frame, Vector3.ZERO)
	crystal = _mount("Tide", stone, CORE)
	# The two meshes stay shared, but each caster owns the colour of their jewel.
	crystal.material_override = stone.surface_get_material(0).duplicate()

func tint(color: Color) -> void:
	if not crystal: return
	var mat := crystal.material_override as StandardMaterial3D
	mat.emission = color * .58
	mat.albedo_color = color.lightened(.25)

func _mount(label: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func focus(fraction: float) -> void:
	crystal.rotation.y = fraction*TAU
	crystal.scale = Vector3.ONE*(1. + fraction*.12)

func resonate() -> void:
	if pulse: pulse.kill()
	crystal.scale = Vector3.ONE * 1.23
	pulse = create_tween()
	pulse.tween_property(crystal, "scale", Vector3.ONE, .32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func _surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _finish(st: SurfaceTool, glow := false) -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.metallic = .0 if glow else .32
	mat.roughness = .27 if glow else .39
	if glow:
		mat.emission_enabled = true
		mat.emission = Color("124964")
	st.set_material(mat)
	st.index()
	return st.commit()

static func _vertex(st: SurfaceTool, at: Vector3, normal: Vector3, tone: Color) -> void:
	st.set_normal(normal)
	st.set_color(tone)
	st.add_vertex(at)

## Sweep parallel sections. Each row contains centre, radial vector and finish.
static func _tube(st: SurfaceTool, rows: Array, sides: int, depth := 1.) -> void:
	var ring: Array = []
	for row in rows:
		var next: Array = []
		var across: Vector3 = row[1]
		var back := Vector3.BACK * across.length() * depth
		for j in sides:
			var a := TAU * j / sides
			var p: Vector3 = row[0] + across * cos(a) + back * sin(a)
			var n := (across * cos(a) + back * sin(a) / (depth * depth)).normalized()
			next.append([p, n, row[2]])
		if not ring.is_empty():
			for j in sides:
				var k := (j + 1) % sides
				for v in [ring[j], ring[k], next[j], next[j], ring[k], next[k]]:
					_vertex(st, v[0], v[1], v[2])
		ring = next

static func _lathe(st: SurfaceTool, profile: Array) -> void:
	var rows: Array = []
	for pair in profile:
		rows.append([Vector3.UP * pair[0], Vector3.RIGHT * pair[1], pair[2]])
	_tube(st, rows, 16)

static func _metalwork() -> ArrayMesh:
	var st := _surface()
	_lathe(st, [
		[-.101,.0001,BRONZE],[-.092,.012,GOLD],[-.083,.019,BLUE],[-.076,.019,INK],
		[-.073,.021,PALE],[-.068,.021,GOLD],[-.064,.015,BRONZE],[-.058,.013,INK],
		[.05,.014,INK],[.054,.019,BRONZE],[.058,.021,GOLD],[.063,.021,PALE],
		[.066,.017,BLUE],[.073,.017,INLAY],[.076,.018,PALE],[.082,.018,BRONZE],
		[.093,.013,INK],[.17,.009,BLUE],[.192,.011,INK],[.197,.014,BRONZE],
		[.201,.015,PALE],[.214,.018,BLUE],[.22,.021,INK],[.223,.023,GOLD],
		[.229,.023,PALE],[.234,.016,BRONZE],[.244,.0001,GOLD]])
	for i in 7:
		var y := -.056 + i * .015
		_lathe(st, [[y,.0136,INK],[y+.003,.015,BLUE],[y+.012,.0145,INK],[y+.014,.0138,INK]])
	# Two tapered moon horns, with a narrow gold rim along the outside.
	for side in [-1., 1.]:
		var horn: Array = []
		var rim: Array = []
		for i in 25:
			var t := i / 24.
			var a := lerpf(-PI*.49, PI*(.41 if side < 0 else .29), t)
			var radial := Vector3(cos(a)*side, sin(a), 0)
			var width := .0004 + .013 * pow(1.-t, .66)
			var centre := CORE + radial * (.065 + t*.008)
			var outside := centre + radial * (width-.001)
			horn.append([centre, radial*width*side, BLUE.lerp(INLAY, t*t)])
			rim.append([outside, radial * side * (.0003+.003*(1.-t)), GOLD.lerp(PALE,t)])
		_tube(st, horn, 8, .76)
		_tube(st, rim, 6)
	# Tilted brass orbit passes in front of and behind the stone.
	var orbit: Array = []
	for i in 41:
		var a := TAU*i/40.
		var n := Vector3(cos(a),sin(a),0).rotated(Vector3.FORWARD,.4)
		var centre := (Vector3(.086*cos(a),.039*sin(a),.032*sin(a))).rotated(Vector3.FORWARD,.4)
		orbit.append([CORE + centre, n*.0027, GOLD.lerp(PALE,absf(sin(a)))])
	_tube(st, orbit, 6)
	return _finish(st)

static func _gem() -> ArrayMesh:
	var st := _surface()
	var colors := [Color("fffdd1"),Color("7dfffa"),Color("39cfea"),Color("4264d2")]
	for i in 7:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU*i/7.)*.026
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU*(i+1)/7.)*.026
		for side in [1.,-1.]:
			var tip: Vector3 = Vector3.UP*side*.048
			var p := b if side>0 else a
			var q := a if side>0 else b
			var n := (tip-p).cross(q-p).normalized()
			var color: Color = colors[(i*3 + int(side<0)) % 4]
			_vertex(st, p, n, color)
			_vertex(st, q, n, color)
			_vertex(st, tip, n, PALE if side>0 else Color("2d4ec6"))
	return _finish(st,true)
