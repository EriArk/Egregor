# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Two reusable indexed surfaces. Sizes in metres, except the dimensionless
## crest coordinates. Run in an isolated project with an output directory.
const SLICES := 24
# Negative values are fractions of the first waterfall row, with the seam
# at zero. Positive values extend upstream in physical metres.
const ROWS := [-1.,-.62,-.34,-.16,-.065,.0,.12,.28,.53,.86,1.29,1.96,2.89,4.13,5.86,8.3,11.8,16.1,20.2,24.]
const APRON := [-.16,.0,.225,.56,1.06]
# Axial distance to half-beam at the actual wetted cross sections.
# The four independent cylinders are narrower at their copper valves.
const FLOAT := [
	Vector2(-6.17,.28),Vector2(-6.08,.30),Vector2(-5.91,.53),Vector2(-5.62,.61),
	Vector2(5.62,.61),Vector2(5.91,.53),Vector2(6.08,.30),Vector2(6.17,.28)]
# Raked section intersections at y=-.85 from the three vessel lofts.
# Ferry and lighter use the same lower shell. This keeps the bake
# independent of the optional vessel scripts. The geometry test checks
# these stations against the actual vessels' waterline when present.
const KEELS := {
	"packet":[Vector2(-5.6315,.3090),Vector2(-5.3660,.6720),Vector2(-4.7019,.8975),
		Vector2(-4.3053,.9145),Vector2(-2.1872,.9189),Vector2(-1.8087,1.2942),
		Vector2(-1.2097,1.5642),Vector2(1.2893,1.5642),Vector2(2.7644,1.4585),
		Vector2(3.9270,1.1920),Vector2(4.8280,.7415),Vector2(5.3501,.2964),Vector2(5.5634,.0380)],
	"wheel":[Vector2(-4.0635,1.0535),Vector2(-3.8759,1.3530),Vector2(-3.3321,1.4608),
		Vector2(-1.2896,1.4810),Vector2(1.3191,1.4810),Vector2(3.0925,1.4511),
		Vector2(4.4441,1.3037),Vector2(4.9433,1.0399),Vector2(5.2579,.6160),Vector2(5.3874,.1988)],
	"jet":[Vector2(-4.9204,1.1202),Vector2(-4.6091,1.4199),Vector2(-3.8821,1.5800),
		Vector2(-1.3796,1.5800),Vector2(1.4190,1.5800),Vector2(3.1349,1.5168),
		Vector2(4.2452,1.2195),Vector2(5.2741,.7179),Vector2(5.4792,.4518)]}

var _points := PackedVector3Array()
var _uv := PackedVector2Array()
var _index := PackedInt32Array()
var _face := PackedVector2Array()
var _out := ""
var _failed := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Provide an existing output directory")
		quit(2)
		return
	_out = args[0]
	for j in SLICES+1:
		for i in ROWS.size():
			_points.append(Vector3(float(j)/SLICES,.0,ROWS[i]))
			if i and j:
				# Across the rim, both source and spillway triangles split
				# from the inner left to the outer right corner.
				_quad(ROWS.size())
	_save("roller")
	for family: String in KEELS:
		for x: float in [-5.42,-1.84,1.84,5.42]:
			_skin(FLOAT,0,x)
		for id in [1,2]:
			_skin(KEELS[family],id,.0)
		_save(family)
	quit(int(_failed))

func _quad(stride: int) -> void:
	var c := _points.size()-1
	_index.append_array(PackedInt32Array([c-stride-1,c-1,c-stride,c-stride,c-1,c]))

# A closed, bevelled ribbon with a small overlap under the hull. Keep
# the vertices evenly spaced for dipping the narrow glassy return wave.
func _skin(profile: Array,id: int,x: float) -> void:
	var path := PackedVector2Array()
	for i in profile.size()*2:
		var mirror := i>=profile.size()
		var p: Vector2 = profile[profile.size()*2-i-1 if mirror else i]
		if mirror:
			p.y = -p.y
		path.append(Vector2(x-p.y,p.x+.25) if not id else p)
	var normals := PackedVector2Array()
	for i in path.size():
		var n := (path[i]-path[i-1]).orthogonal().normalized()
		var m := (path[(i+1)%path.size()]-path[i]).orthogonal().normalized()
		# The profile winds clockwise. Its left normal points outward.
		normals.append(-(n+m)/maxf(.72,1.+n.dot(m)))
	var along := .0
	var lengths := PackedFloat32Array([.0])
	for i in path.size():
		along += path[i].distance_to(path[(i+1)%path.size()])
		lengths.append(along)
	for i in path.size():
		var k := (i+1)%path.size()
		var n := ceili(path[i].distance_to(path[k])/.42)
		for j in range(n+int(k==0)):
			var t := float(j)/n
			var p := path[i].lerp(path[k],t)
			var facing := normals[i].lerp(normals[k],t)
			var fraction := lerpf(lengths[i],lengths[i+1],t)/along
			for row in APRON.size():
				var d: float = APRON[row]
				var v := p+facing*d
				_points.append(Vector3(v.x,id,v.y))
				_uv.append(Vector2(fraction,d))
				_face.append(facing.normalized())
				if row and (i or j):
					_quad(APRON.size())

func _save(label: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_INDEX] = _index
	if not _uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = _uv
		arrays[Mesh.ARRAY_TEX_UV2] = _face
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.resource_name = "Spillways_"+label
	mesh.resource_scene_unique_id = mesh.resource_name
	var path := _out.path_join(label+".res")
	var result := ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
	if result==OK:
		var uid := ("Spillways/1/"+label).sha256_text().left(15).hex_to_int()
		result = ResourceSaver.set_uid(path,uid)
	print(label," vertices=",_points.size()," triangles=",_index.size()/3," result=",result)
	_failed = _failed or result!=OK or mesh.get_surface_count()!=1
	_points.clear()
	_index.clear()
	_uv.clear()
	_face.clear()
