# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Crown silkmoth. +Z faces the pilot. The encounter owns the origin and clock.
## Four shared surfaces per variant. 1178 triangles, or 1210 with the elder's plumes.
const HOT := Color("ff486e")
const GOLD := Color("ffdb79")
const INK := Color("292042")
const PEARL := Color("fff2be")
const SILK := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;

float stroke(float d, float width) {
	float aa = max(.001, .65 * fwidth(d));
	return (1. - smoothstep(width-aa, width+aa, abs(d))) * min(1., width/aa);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	float glow = UV.x;
	if (UV.y >= 0.) {
		// UV follows the fan from shoulder to hem. UV2 follows the eyespot
		// in the wing plane, even where the scallops pull the rays apart.
		float r = UV.x;
		float rib = UV.y * 8. + .19*r*(1.-r);
		float cell = abs(fract(rib + .5) - .5);
		float detail = 1. - smoothstep(.22, .65, fwidth(rib));
		float vein = stroke(cell, .035) * detail * smoothstep(.13, .49, r);
		float band = r + .095*cell;
		float hem = stroke(band - .908, .026);
		float fleck = stroke(band - .813, .027) * smoothstep(.29,.47,cell) * detail;
		vec3 velvet = mix(vec3(.23,.15,.36), tint, .48*smoothstep(.22,.84,r));
		velvet = mix(velvet, vec3(.25,.14,.32), smoothstep(.84,.98,r));
		float seam = max(hem, max(.65*vein, .74*stroke(UV.y, .024)));
		vec3 silk = mix(velvet, tint, seam);
		silk = mix(silk, vec3(1.,.87,.58), fleck);

		float d = length(UV2);
		float rim = stroke(d - 1., .137);
		float crescent = stroke(length(UV2 + vec2(.13,-.12)) - .54, .125);
		crescent *= smoothstep(-.41,.36, UV2.y - UV2.x);
		float well = 1. - smoothstep(.81,1.32,d);
		silk = mix(silk, vec3(.17,.11,.29), well);
		silk = mix(silk, tint, rim);
		tint = mix(silk, vec3(1.,.92,.64), crescent);
		glow = max(max(seam,fleck)*(1.-well), max(rim,crescent));
	}
	vec3 dye = OUTPUT_IS_SRGB ? tint : tint*tint;
	ALBEDO = dye * (.68 - .52*glow);
	EMISSION = dye * (.46 + .72*glow);
	ROUGHNESS = .88;
}
"""

static var _models := {}
static var _silk: ShaderMaterial
var _body: MeshInstance3D
var _left: MeshInstance3D
var _right: MeshInstance3D
var _feelers: MeshInstance3D
var _elder: bool


func _init(elder: bool) -> void:
	_elder = elder
	var size := 1.45 if elder else 1.
	if not _models.has(elder):
		if not _silk:
			var shader := Shader.new()
			shader.code = SILK
			_silk = ShaderMaterial.new()
			_silk.shader = shader
		var tone := GOLD if elder else HOT
		_models[elder] = [_thorax(size, tone), _wing(-1., tone), _wing(1., tone), _antennae(size, tone)]
	var parts: Array = _models[elder]
	_body = _mount(self, parts[0], Vector3.ZERO)
	_left = _mount(_body, parts[1], Vector3(-.062,.014,-.024)*size)
	_right = _mount(_body, parts[2], Vector3(.062,.014,-.024)*size)
	_feelers = _mount(_body, parts[3], Vector3(0,.18,.066)*size)


func _mount(parent: Node3D, part: Mesh, socket: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = part
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position = socket
	parent.add_child(piece)
	return piece


func flutter(time: float, activity: float) -> void:
	if activity <= 0.: return # Frost holds the last stroke, including the antennae.
	var beat := time * (12.8 if _elder else 16.7) + .23*sin(time*3.1)
	var stroke := sin(beat) + .11*sin(2.*beat-.4)
	var fold := .21 + .72*stroke*activity
	var lift := .085*cos(beat-.3)*activity
	var pitch := .12*cos(beat+.4)*activity
	_right.rotation = Vector3(pitch, fold, lift)
	_left.rotation = Vector3(pitch, -fold, -lift)
	_body.position.y = .008*sin(beat-.85)*activity
	_body.rotation = Vector3(.055*cos(beat-.5), 0., .035*sin(time*3.7))*activity
	_feelers.rotation = Vector3(.16*sin(beat-.96), .11*sin(time*4.1), .08*sin(time*5.3))*activity


# One indexed surface per moving part. Non-wing vertices carry their glow in UV.x.
class MeshBuilder:
	var pen := SurfaceTool.new()
	var count := 0

	func _init(finish: Material) -> void:
		pen.begin(Mesh.PRIMITIVE_TRIANGLES)
		pen.set_material(finish)

	func point(p: Vector3, tint: Color, glow: float, ray := -1., spot := Vector2.ZERO) -> int:
		pen.set_color(tint)
		pen.set_uv(Vector2(glow, ray))
		pen.set_uv2(spot)
		pen.add_vertex(p)
		count += 1
		return count-1

	func tri(a: int, b: int, c: int) -> void:
		pen.add_index(a)
		pen.add_index(b)
		pen.add_index(c)

	func quad(a: int, b: int, c: int, d: int) -> void:
		tri(a,b,c)
		tri(a,c,d)

	func join(a: int, b: int, sides: int) -> void:
		for i in sides:
			var j := (i+1)%sides
			quad(a+i, a+j, b+j, b+i)

	func cap(ring: int, tip: int, sides: int) -> void:
		for i in sides:
			tri(ring+i, ring+(i+1)%sides, tip)

	func mesh() -> ArrayMesh:
		pen.generate_normals()
		return pen.commit()


# Clockwise outlines on the +X side. Both lobes spring from one shoulder.
const FORE := [
	Vector2(.022,.061), Vector2(.089,.141), Vector2(.156,.214),
	Vector2(.240,.302), Vector2(.355,.346), Vector2(.444,.354),
	Vector2(.506,.339), Vector2(.539,.303), Vector2(.535,.253),
	Vector2(.501,.210), Vector2(.510,.173), Vector2(.493,.130),
	Vector2(.451,.098), Vector2(.449,.065), Vector2(.420,.026),
	Vector2(.370,.002), Vector2(.271,-.026), Vector2(.179,-.025), Vector2(.086,-.019)
]
const HIND := [
	Vector2(.090,.024), Vector2(.224,.032), Vector2(.317,.020),
	Vector2(.380,-.012), Vector2(.410,-.060), Vector2(.405,-.111),
	Vector2(.370,-.148), Vector2(.365,-.190), Vector2(.335,-.235), Vector2(.290,-.243)
]
const SCALLOP := [
	Vector2(.276,-.274), Vector2(.240,-.300), Vector2(.187,-.292),
	Vector2(.140,-.274), Vector2(.104,-.232), Vector2(.074,-.187), Vector2(.020,-.112)
]
const TRAIN := [
	Vector2(.235,-.246), Vector2(.184,-.252), Vector2(.214,-.389),
	Vector2(.196,-.431), Vector2(.156,-.396), Vector2(.085,-.247), Vector2(.020,-.112)
]
const RADII := [.055,.31,.59,.84,1.]


func _wing(side: float, tone: Color) -> ArrayMesh:
	var m := MeshBuilder.new(_silk)
	_fan(m, side, tone, FORE, true)
	_fan(m, side, tone, HIND + (TRAIN if _elder else SCALLOP), false)
	return m.mesh()


func _fan(m: MeshBuilder, side: float, tone: Color, outline: Array, fore: bool) -> void:
	var centre := Vector2(.340,.165) if fore else Vector2(.205,-.141)
	var extent := Vector2(.067,.058) if fore else Vector2(.045,.039)
	var reach := 1.31 if _elder else 1.
	var stride := RADII.size()
	for i in outline.size():
		var v := float(i)/(outline.size()-1)
		var edge: Vector2 = outline[i]
		for j in stride:
			var r: float = RADII[j]
			var p := edge*r
			var bow := sin(PI*r)*(.035*sin(PI*v)+.006*cos(8.*TAU*v))
			var z := bow - .070*r*r
			if not fore: z -= .025 + .023*smoothstep(0.,.31,r) + .018*r*r
			var at := Vector3(side*p.x, p.y + (.012 if fore else -.024), z)
			var k := m.point(at*reach, tone, r, v, (p-centre)/extent)
			if i == 0 or j == 0: continue
			if side > 0.: m.quad(k-stride-1, k-stride, k, k-1)
			else: m.quad(k-stride-1, k-1, k, k-stride)


func _thorax(size: float, tone: Color) -> ArrayMesh:
	var m := MeshBuilder.new(_silk)
	var down := tone.lerp(PEARL, .56)
	# Tapered abdomen, two luminous bands and a scalloped collar of down.
	_spindle(m, size, 0., 12, [
		[-.267,0.,-.052, PEARL,1.],
		[-.240,.029,-.047, tone,.94],
		[-.210,.045,-.038, INK,.06],
		[-.181,.050,-.025, tone,.92],
		[-.167,.057,-.019, INK,.06],
		[-.130,.066,-.012, INK,.06],
		[-.114,.070,-.009, tone,.92],
		[-.095,.073,-.006, INK,.06],
		[-.055,.087,0., Color("673557"),.12],
		[-.020,.119,0., tone,.52],
		[.025,.133,.005, down,.38],
		[.059,.118,.009, PEARL,.36],
		[.085,.094,.012, tone,.26],
		[.120,0.,.016, INK,0.]
	], true)
	_spindle(m, size, 0., 10, [
		[.041,0.,.028, INK,.06],
		[.062,.074,.032, INK,.12],
		[.110,.106,.032, Color("533055"),.14],
		[.162,.101,.027, Color("914160"),.22],
		[.206,.071,.021, down,.4],
		[.225,0.,.017, PEARL,.54]
	])
	for side in [-1.,1.]:
		_spindle(m, size, .058*side, 8, [
			[.080,0.,.093, tone,.9],
			[.096,.033,.093, tone,.72],
			[.128,.045,.093, INK,.1],
			[.161,.034,.093, INK,.06],
			[.177,0.,.093, Color("927aba"),.36]
		])
		# A pin of reflected sky high in each eye.
		var glint := Vector3(.058*side-.008,.143,.123)
		var tip := m.point((glint+Vector3.BACK*.006)*size, PEARL, 1.)
		for i in 6:
			var a := TAU*i/6.
			m.point((glint+Vector3(.010*cos(a),-.010*sin(a),.003*sin(a)))*size, Color("b0fbff"), .9)
		m.cap(tip+1, tip, 6)
		for i in 3:
			var y: float = -.006-.038*i
			_stem(m, size, 3, [
				[Vector3(.039*side,y,.038), .014, INK,.1],
				[Vector3((.139-.015*i)*side,y-.032,.096), .010, down,.54],
				[Vector3((.107-.019*i)*side,y-.086,.113), 0., tone,.9]
			])
	return m.mesh()


# Cross sections from lower pole to upper pole: height, radius, depth, tint, glow.
func _spindle(m: MeshBuilder, size: float, x: float, sides: int, rows: Array, tufted := false) -> void:
	var base := m.point(Vector3(x,rows[0][0],rows[0][2])*size, rows[0][3], rows[0][4])
	for j in range(1,rows.size()-1):
		var row: Array = rows[j]
		var ring := m.count
		for i in sides:
			var a := TAU*i/sides
			var y: float = row[0]
			if tufted:
				if y < -.06: y -= .009*absf(sin(a))
				elif i%2 == 1: y -= .017
			var p := Vector3(x+row[1]*cos(a), y, row[2]+.82*row[1]*sin(a))
			m.point(p*size, row[3], row[4])
		if j == 1:
			for i in sides:
				m.tri(base, ring+(i+1)%sides, ring+i)
		else:
			m.join(ring-sides, ring, sides)
	var top: Array = rows.back()
	var tip := m.point(Vector3(x,top[0],top[2])*size, top[3], top[4])
	m.cap(tip-sides, tip, sides)


# A tapered tube with its first section buried in the body.
func _stem(m: MeshBuilder, size: float, sides: int, path: Array) -> void:
	for i in path.size()-1:
		var row: Array = path[i]
		var tangent: Vector3 = (path[i+1][0]-path[maxi(0,i-1)][0]).normalized()
		var across := tangent.cross(Vector3.BACK).normalized()
		var normal := across.cross(tangent)
		var ring := m.count
		for j in sides:
			var a := TAU*j/sides
			var offset: Vector3 = (across*cos(a)+normal*sin(a))*row[1]
			m.point((row[0]+offset)*size, row[2], row[3])
		if i > 0: m.join(ring-sides, ring, sides)
	var end: Array = path.back()
	var tip := m.point(end[0]*size, end[2], end[3])
	m.cap(tip-sides, tip, sides)


func _antennae(size: float, tone: Color) -> ArrayMesh:
	var m := MeshBuilder.new(_silk)
	for side in [-1.,1.]:
		var stalk := [
			[Vector3(.032*side,-.011,-.012), .011, INK,.06],
			[Vector3(.049*side,.041,.007), .009, tone,.56],
			[Vector3(.074*side,.087,.017), .008, tone,.72],
			[Vector3(.111*side,.123,.019), .007, tone,.76],
			[Vector3(.151*side,.141,.016), .006, tone,.8],
			[Vector3(.176*side,.140,.012), .015, GOLD,.92],
			[Vector3(.189*side,.129,.010), .012, PEARL,1.],
			[Vector3(.192*side,.110,.009), 0., tone,.95]
		]
		_stem(m, size, 4, stalk)
		if _elder:
			# Paired vanes along the curved shaft, longest at the bend.
			for i in range(1,5):
				var root: Vector3 = stalk[i][0]
				var length := .068 if i in [2,3] else .046
				for edge in [-1.,1.]:
					var plume := Vector3((.24-.65*edge)*side, .34+.76*edge, -.21)
					var k := m.point((root+plume*length)*size, PEARL, .94)
					m.point((root+Vector3(.011*side,.012,0))*size, tone, .54)
					m.point((root+Vector3(0,0,.010))*size, tone, .72)
					m.point((root-Vector3(.011*side,.012,0))*size, tone, .54)
					m.quad(k, k+1, k+2, k+3)
	return m.mesh()
