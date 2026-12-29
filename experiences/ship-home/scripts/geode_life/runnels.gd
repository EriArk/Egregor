# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A split seam of cushion moss, with narrow luminous veins and occasional
## sporangia. Follow the triangulated bank. Stop where the stone falls away.
const Garden = preload("garden.gd")
const Y := Vector3.UP
var points := PackedVector3Array()
var colours := PackedVector2Array()
var extras := PackedVector2Array()
var indices := PackedInt32Array()
var plan: Garden
var green: Color
var fire: Color


func _init(garden: Garden) -> void:
	plan = garden
	var room := garden.cave
	var ink: Array = room.PALETTES[room.biome]
	green = Color(ink[3]).lerp(Color("298566"), .54)
	var wet := signf(room.fall.x-room.spring.x)
	for side: float in [1.,-1.]:
		fire = Color(ink[5 if side==wet else 4]).lightened(.27)
		_seep(side)


func _vertex(p: Vector3, ink: Color, heat: float) -> void:
	points.append(p)
	colours.append(Vector2(ink.r,ink.g))
	extras.append(Vector2(ink.b,8.+heat))


func _face(a: int,b: int,c: int) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)


func _spore(p: Vector3, scale: float) -> void:
	var start := points.size()
	var h := scale*.114
	for d: Vector3 in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]:
		_vertex(p+Y*h+d*.037*scale,fire,.79)
	_vertex(p-Y*.04,green,.13)
	_vertex(p+Y*h*1.32,Color("feffcf"),1.)
	for i in 4:
		var a := start+i
		var b := start+(i+1)%4
		_face(start+4,a,b)
		_face(start+5,b,a)


func _seep(side: float) -> void:
	var room := plan.cave
	var prev := -1
	var seed := plan.stripe+side*3.78
	for n in range(13,(room.trail.size()-1)*4+1):
		var i := mini(n/4,room.trail.size()-2)
		var t := float(n)*.25
		var p := room.trail[i].lerp(room.trail[i+1],t-i)
		var patch := sin(t*1.36+seed)+.63*sin(t*2.97-seed)
		var reach := 2.22+.17*sin(t*.98+seed)+.21*sin(t*2.2+seed*.63)
		p.x += side*reach
		var center := Garden.flat(p)
		p.y = room.ground_at(center)
		if patch<-.86 or not p.is_finite() or p.y<room.water_y+.014 or not plan.clear_of_trail(p,.37):
			prev = -1
			continue
		if center.distance_to(Garden.flat(room.ore))<.97 or center.distance_to(Garden.flat(room.fall))<1.6:
			prev = -1
			continue
		var width := .119+.078*patch+.021*sin(8.*t)
		var left := center-Vector2.RIGHT*width
		var right := center+Vector2.RIGHT*width
		var lo := room.ground_at(left)
		var hi := room.ground_at(right)
		if not is_finite(lo) or not is_finite(hi):
			prev = -1
			continue
		var depth := minf(.077,.69*width)
		var from := points.size()
		var tint := green.lerp(Color("9edb67"),.13+.11*sin(t*5.3))
		var bright := .73+.25*sin(t*7.1)
		_vertex(Vector3(left.x,lo-.057,left.y),green.darkened(.52),.0)
		_vertex(Vector3(left.x+.014,lo+depth*.39,left.y),tint,.08)
		_vertex(p+Vector3(-width*.17,depth,0.),fire,bright)
		_vertex(p+Vector3(width*.17,depth*.88,0.),fire,bright)
		_vertex(Vector3(right.x-.014,hi+depth*.54,right.y),tint,.12)
		_vertex(Vector3(right.x,hi-.05,right.y),green.darkened(.53),.0)
		if prev>=0 and points[prev+2].distance_squared_to(points[from+2])<.48:
			for j in 5:
				_face(prev+j,from+j,from+j+1)
				_face(prev+j,from+j+1,prev+j+1)
			if patch>.23 and n%3==0:
				_spore(points[from+(1 if n%2 else 4)],.89+.39*cos(5.4*t))
		else:
			_spore(p,.88)
		prev = from


func mount(parent: Node3D, material: ShaderMaterial) -> void:
	if indices.is_empty():
		return
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = colours
	data[Mesh.ARRAY_TEX_UV2] = extras
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var draw := MeshInstance3D.new()
	draw.name = "Runnels"
	draw.mesh = mesh
	draw.material_override = material
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(draw)
