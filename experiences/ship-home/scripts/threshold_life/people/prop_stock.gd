# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared by one island wardrobe. The reader sees the -Z side, a passer-by
## sees +Z. Geometry is in bind millimetres, grip centres in bind metres.
# Leave the outside edge of the page or bezel clear for curled fingers.
const RAIL := {
	"book":Vector3(.114,-.017,-.008),
	"slate":Vector3(.112,-.019,0),
	"scanner":Vector3(.101,-.011,0),
	"case":Vector3(.105,-.010,0),
	"cup":Vector3(.061,0,0),
	"ladle":Vector3.ZERO,
}
const TILT := {"book":.64,"slate":.57,"scanner":.32,"case":.16,"cup":0.,"ladle":0.}
const OXIDE := Color("a73634")
const EDGE := Color("203448")
const GRIP := Color("354962")
const MILK := Color("fff2ca")
const PAPER := Color("ffdf9c")
const JADE := Color("197679")
const SEAL := Color("ec6336")
const BRASS := Color("f3b658")
const POOL := Color("27c5bf")
const LIT := Color("92fff6")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const PAINT := """
shader_type spatial;
void fragment() {
	vec3 dye = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	ALBEDO = dye;
	ROUGHNESS = mix(.67,.31,UV.y);
	METALLIC = UV.y * .38;
	EMISSION = dye * (.038 + 1.14 * UV.x);
}
"""
var pieces: Dictionary[String, ArrayMesh] = {}
var floor_mesh: PlaneMesh
var _paint: ShaderMaterial
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _tones := PackedColorArray()
var _finish := PackedVector2Array()
var _indices := PackedInt32Array()


func plane() -> PlaneMesh:
	if not floor_mesh:
		floor_mesh = PlaneMesh.new()
		floor_mesh.size = Vector2(1.35,1.35)
	return floor_mesh


func piece(kind: String) -> ArrayMesh:
	if pieces.has(kind):
		return pieces[kind]
	if not RAIL.has(kind):
		return null
	if not _paint:
		var shader := Shader.new()
		shader.code = PAINT
		_paint = ShaderMaterial.new()
		_paint.shader = shader
	match kind:
		"book": _book()
		"slate": _slate()
		"scanner": _scanner()
		"case": _case()
		"cup": _cup()
		"ladle": _ladle()
	if kind not in ["cup","ladle"]:
		_handles(kind)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _vertices
	data[Mesh.ARRAY_NORMAL] = _normals
	data[Mesh.ARRAY_COLOR] = _tones
	data[Mesh.ARRAY_TEX_UV] = _finish
	data[Mesh.ARRAY_INDEX] = _indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	result.surface_set_material(0,_paint)
	result.resource_name = "Shift " + kind
	pieces[kind] = result
	_vertices = PackedVector3Array()
	_normals = PackedVector3Array()
	_tones = PackedColorArray()
	_finish = PackedVector2Array()
	_indices = PackedInt32Array()
	return result


# Each prism has two solid faces and a bevelled outline. Back and front
# share the same atlas-free paint. Only glass and pilot lights emit.
func _face(points: PackedVector3Array, dye: Color) -> void:
	var first := _vertices.size()
	var n := (points[1]-points[0]).cross(points[2]-points[0]).normalized()
	var paint := Vector2(1. if dye == LIT else 0.,1. if dye in [BRASS,EDGE,POOL] else 0.)
	for i in points.size():
		_vertices.append(points[i]*.001)
		_normals.append(n)
		_tones.append(dye)
		_finish.append(paint)
		if i >= 2:
			_indices.append(first)
			_indices.append(first+i)
			_indices.append(first+i-1)


func _solid(contour: PackedVector3Array, half: Vector3, dye: Color) -> void:
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for i in contour.size():
		var a := contour[i-1]
		var b := contour[i]
		front.append(b+half)
		back.append(b-half)
		_face(PackedVector3Array([a-half,b-half,b+half,a+half]),dye)
	back.reverse()
	_face(front,dye)
	_face(back,dye)


func _tile(p: Vector3, size: Vector3, dye: Color, cut := 0., rotation := Basis.IDENTITY) -> void:
	var a := rotation.x * size.x * .5
	var b := rotation.y * size.y * .5
	var rim := PackedVector3Array([p-a-b,p+a-b,p+a+b,p-a+b])
	if cut > 0.:
		var u := rotation.x*cut
		var v := rotation.y*cut
		rim = PackedVector3Array([p-a-b+u,p+a-b-u,p+a-b+v,p+a+b-v,p+a+b-u,p-a+b+u,p-a+b-v,p-a-b+v])
	_solid(rim,rotation.z*size.z*.5,dye)


func _disc(p: Vector3, radius: float, depth: float, dye: Color, axis := Basis.IDENTITY, count := 12) -> void:
	var rim := PackedVector3Array()
	for i in count:
		var a := TAU*i/count
		rim.append(p + radius*(axis.x*cos(a) + axis.y*sin(a)))
	_solid(rim,axis.z*depth*.5,dye)


static func rail_axis(kind: String) -> Basis:
	if kind in ["cup","ladle"]:
		return Basis.IDENTITY
	return Basis(X,-float(TILT[kind])-.15)


func _handles(kind: String) -> void:
	var axis := rail_axis(kind)
	for side: float in [-1.,1.]:
		var p: Vector3 = RAIL[kind]*Vector3(side,1.,1.)*1000.
		# An actual slot between each grip and the body leaves space for
		# the middle and distal phalanges, including on the thick case.
		var spindle := axis*Basis(X,-PI*.5)
		# Leave the full palm width between the brass collars. The front
		# and back flats on the heavier grips give the finger pads room
		# to roll with the wrist without moving either mounting centre.
		var profile := spindle
		if kind == "scanner" or kind == "case":
			profile.y *= .90
		_disc(p,10.5,77.,GRIP,profile,10)
		for end: float in [-1.,1.]:
			var ferrule := p+axis.y*end*36.
			_disc(ferrule,12.,6.,BRASS,spindle,10)
			var lug := ferrule-X*side*17.
			lug.z = (p.z+ferrule.z)*.5
			_tile(lug,Vector3(35,7,13.+absf(p.z-ferrule.z)),EDGE,1.)


func _book() -> void:
	# Folded chart, sewn red spine, layered paper, register marks and
	# a brass double orbit on the outside. Two pages meet at the seam.
	for s: float in [-1.,1.]:
		var wing := Basis(Y,s*.19)
		var cover := Vector3(0,0,12)+wing.x*44.*s
		_tile(cover,Vector3(91,127,6),OXIDE,5.,wing)
		_tile(cover-wing.z*7.,Vector3(86,118,9),PAPER,2.,wing)
		_tile(cover-wing.z*12.,Vector3(84,116,2),MILK,2.,wing)
		_tile(cover+wing.z*4.,Vector3(76,111,2.4),BRASS,4.,wing)
		_tile(cover+wing.z*5.7,Vector3(71,106,2),JADE,3.,wing)
		for j in 5:
			var span := 53.-8.*(j%3)
			var p := cover-wing.z*13.7+Y*(19.-12.*j)
			_tile(p,Vector3(span,3.,1.6),JADE if j else OXIDE,0.,wing)
		_tile(cover-wing.z*13.7+Y*37.,Vector3(39,8,1.6),BRASS,1.,wing)
		_disc(cover+wing.z*7.5+Y*12.,18.,2.5,BRASS,wing)
		_disc(cover+wing.z*9.+Y*12.,13.,2.,EDGE,wing)
		_tile(cover+wing.z*11.+Y*12.,Vector3(13,13,3),MILK,0.,wing*Basis(Z,PI*.25))
	_tile(Z*12.,Vector3(13,129,13),OXIDE,3.)
	for h: float in [-47.,-37.,37.,47.]:
		_tile(Z*18.+Y*h,Vector3(14,5,3),BRASS)
	_tile(Vector3(-15,-62,-4),Vector3(10,31,3),SEAL,2.,Basis(Z,-.08))


func _slate() -> void:
	_tile(Vector3.ZERO,Vector3(169,121,15),EDGE,12.)
	_tile(Z*8.,Vector3(161,114,6),MILK,11.)
	_tile(Z*11.,Vector3(151,104,4),JADE,9.)
	_tile(Vector3(0,0,13),Vector3(19,100,5),EDGE,6.)
	for s: float in [-1.,1.]:
		_tile(Vector3(47*s,31,14),Vector3(37,7,3),LIT,2.)
		_tile(Vector3(46*s,-37,14),Vector3(42,6,3),BRASS,2.)
	_disc(Z*16.,21.,4.,BRASS)
	_disc(Z*19.,16.,3.,EDGE)
	_tile(Z*21.,Vector3(13,13,3),POOL,2.,Basis(Z,PI*.25))
	# Inside the raised lip a survey line runs between amber waypoints.
	_tile(-Z*7.,Vector3(150,103,4),JADE,7.)
	_tile(-Z*9.,Vector3(142,94,3),EDGE,5.)
	for j in 4:
		_tile(Vector3(-50+32*j,0,-11),Vector3(2,81,2),GRIP)
	var last := Vector3(-53,-14,-13)
	for p: Vector3 in [Vector3(-22,18,-13),Vector3(10,6,-13),Vector3(46,27,-13)]:
		_tile((p+last)*.5,Vector3(p.distance_to(last),4,2),POOL,0.,Basis(Z,atan2(p.y-last.y,p.x-last.x)))
		_disc(p-Z*2.,5.,2.5,LIT,Basis.IDENTITY,8)
		last = p
	_tile(Vector3(21,-32,-12),Vector3(66,7,3),BRASS,2.)
	_tile(Vector3(-42,-32,-12),Vector3(31,7,3),LIT,2.)


func _scanner() -> void:
	# Short optical drum on the far side. Scope, scale and thumb studs
	# face the operator. Leave the two lower corners free for fingers.
	_tile(Vector3.ZERO,Vector3(143,99,37),EDGE,16.)
	_tile(Z*17.,Vector3(139,90,14),BRASS,13.)
	_tile(Z*24.,Vector3(126,78,8),MILK,11.)
	var lens := Vector3(-12,9,29)
	_disc(lens,34.,15.,EDGE)
	_disc(lens+Z*9.,30.,7.,POOL)
	_disc(lens+Z*14.,26.,5.,GRIP)
	_disc(lens+Z*17.,20.,4.,JADE)
	_disc(lens+Z*20.,13.,3.,LIT)
	_disc(lens+Vector3(8,7,22),6.,2.,MILK,Basis.IDENTITY,8)
	for j in 3:
		_tile(Vector3(41,21-14*j,29),Vector3(23,6,4),LIT if j<2 else SEAL,2.)
	_tile(Vector3(0,49,7),Vector3(64,14,27),GRIP,6.)
	_tile(Vector3(0,50,21),Vector3(42,6,3),LIT,1.)
	_tile(-Z*19.,Vector3(117,78,6),JADE,8.)
	_tile(Vector3(0,6,-23),Vector3(100,50,4),EDGE,4.)
	for i in 6:
		var h := 9.+float((i*7)%19)
		_tile(Vector3(i*14-35,-13+h*.5,-26),Vector3(7,h,2),LIT if i<4 else BRASS)
	for s: float in [-1.,1.]:
		_tile(Vector3(s*45,-29,-23),Vector3(19,10,6),SEAL,3.)


func _case() -> void:
	# Small dispatch box with leather corners and a stamped band.
	_tile(Vector3.ZERO,Vector3(148,103,58),OXIDE,9.)
	_tile(Z*3.,Vector3(150,107,30),PAPER,10.)
	_tile(Z*22.,Vector3(144,99,24),BRASS,10.)
	_tile(Z*32.,Vector3(136,89,8),OXIDE,7.)
	for s: float in [-1.,1.]:
		_tile(X*45.*s,Vector3(11,109,77),GRIP,2.)
		_tile(X*45.*s+Vector3(0,19,39),Vector3(17,18,4),MILK,3.)
		_tile(X*45.*s+Vector3(0,19,42),Vector3(9,7,3),BRASS,2.)
	_tile(Z*37.,Vector3(62,49,4),MILK,4.)
	_disc(Vector3(-9,0,40),15.,3.,JADE)
	_tile(Vector3(-9,0,42),Vector3(11,11,2),PAPER,0.,Basis(Z,PI*.25))
	for j in 3:
		_tile(Vector3(17,10.-j*10.,40),Vector3(12,4,3),EDGE)
	_tile(Vector3(0,-7,-30),Vector3(66,58,4),MILK,4.)
	for j in 5:
		_tile(Vector3(-22+j*10,-5,-33),Vector3(4+j%2,34,3),EDGE)


func _cup() -> void:
	var axis := Basis(X,-PI*.5)
	_disc(Vector3.ZERO,34.,78.,JADE,axis)
	_disc(Y*34.,36.,10.,MILK,axis)
	_disc(Y*39.,32.,3.,OXIDE,axis)
	_disc(Y*40.,27.,2.,PAPER,axis)
	_disc(-Y*31.,35.,6.,BRASS,axis)
	_disc(X*61.,10.,75.,GRIP,axis,10)
	for s: float in [-1.,1.]:
		_tile(Vector3(48,s*35.,0),Vector3(39,8,16),MILK,3.)


func _ladle() -> void:
	_tile(Vector3.ZERO,Vector3(17,83,19),OXIDE,5.)
	_tile(Y*34.,Vector3(19,10,21),BRASS,3.)
	_tile(-Y*78.,Vector3(10,90,11),GRIP,2.)
	var bowl := Vector3(0,-123,21)
	var axis := Basis(X,-PI*.5)
	_disc(bowl-Y*7.,26.,14.,GRIP,axis)
	_disc(bowl,34.,10.,BRASS,axis)
	_disc(bowl+Y*5.,29.,4.,OXIDE,axis)
	_disc(bowl+Y*7.,24.,2.,PAPER,axis)
