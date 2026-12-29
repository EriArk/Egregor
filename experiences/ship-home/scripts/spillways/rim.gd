# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same straight chords as the water mesh. Only the neighbourhood of
## the eye can submit a surface, even on the largest broken crown.
const Coast := preload("../island_coast.gd")
const Shelf := preload("../biome_shelf.gd")
const N := Coast.SEGMENTS
const SIDES := 6
const SLOTS := SIDES*2+1
const FEED := 24.
const MOVE := 3.
const ROW := .2
var ends := PackedVector2Array()
var rays := PackedVector2Array()
var arcs := PackedVector4Array()
var slots := PackedInt32Array()
var plunge := .0
var inner := INF
var outer := .0
var uploads := 0
var _stretch := Vector2.ONE
var _eye := Vector3.INF
var _window := PackedVector4Array()
var _order := PackedInt32Array()

func trace(land: Dictionary, water: ArrayMesh) -> bool:
	if not water or water.get_surface_count()!=1:
		return false
	var stride := Shelf.WATER.size()
	if water.surface_get_array_len(0)!=N*stride+1:
		return false
	var vertices: PackedVector3Array = water.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var coast := Coast.new(true)
	var radius: float = land.radius
	_stretch.y = coast.polar(PI*.5,1.).y
	for i in N:
		var angle := TAU*i/N
		var v := vertices[(i+1)*stride]
		var p := Vector2(v.x,v.z)
		# Refuse unrelated topology. Use the *actual* endpoints rather
		# than rounding a new polar curve over the straight segments.
		var expected := coast.polar(angle,radius*coast.rim(angle,land.angle))
		if absf(v.y-Coast.SEA_Y)>.0005 or p.distance_to(expected)>.002:
			return false
		ends.append(p)
		rays.append(coast.polar(angle,1.))
		outer = maxf(outer,p.length())
	for i in N:
		var q := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,ends[i],ends[i-1])
		inner = minf(inner,q.length())
	# BiomeShelf.build supplies depth = .74 radius. These coefficients
	# and the first sheet row belong to IslandCoast.add_falls.
	plunge = radius*.035*sin(ROW*PI*.68)
	arcs.resize(N)
	arcs.fill(Vector4.ZERO)
	for i in Coast.FALLS.size():
		var arc: Vector2 = Coast.FALLS[i]
		var depth := radius*.74*(.68+.16*sin(i*3.4+land.angle))*ROW*ROW
		for j in int(arc.y):
			arcs[int(arc.x)+j] = Vector4(j/arc.y,1./arc.y,float(i)/Coast.FALLS.size(),depth)
	_window.resize(3*SLOTS)
	_window.fill(Vector4.ZERO)
	return true

func change_range() -> void:
	_eye = Vector3.INF

func sector(p: Vector2) -> int:
	return floori(fposmod((p/_stretch).angle(),TAU)*N/TAU)%N

# No wake for a craft beyond the surveyed water. For the narrow outer
# band, check the actual chord and its neighbours before accepting a hull.
func supports(p: Vector2, radius: float) -> bool:
	if p.length_squared()<(inner-radius)**2:
		return true
	if p.length_squared()>outer*outer:
		return false
	var i := sector(p)
	if (p-ends[i]).dot((ends[(i+1)%N]-ends[i]).orthogonal())>.0:
		return false
	for j in range(i-1,i+2):
		var q := Geometry2D.get_closest_point_to_segment(p,ends[posmod(j,N)],ends[(j+1)%N])
		if p.distance_squared_to(q)<radius*radius:
			return false
	return true

func update(view: MultiMeshInstance3D, ink: ShaderMaterial, eye: Vector3, reach: float) -> void:
	if _eye.distance_squared_to(eye)<MOVE*MOVE and (eye.y>.025)==(_eye.y>.025):
		return
	_eye = eye
	var p := Vector2(eye.x,eye.z)
	var range_sq := p.length_squared()
	_order.clear()
	var border := reach+MOVE+FEED
	if eye.y>.025 and eye.y<reach+MOVE and range_sq>=maxf(.0,inner-border)**2 and range_sq<=(outer+border)**2:
		var spoke := sector(p)
		for j in range(spoke-SIDES,spoke+SIDES+1):
			var i := posmod(j,N)
			var q := Geometry2D.get_closest_point_to_segment(p,ends[i],ends[(i+1)%N])
			if p.distance_squared_to(q)+eye.y*eye.y<=border*border:
				_order.append(i)
	if slots==_order:
		return
	var old := slots
	slots = _order
	_order = old
	if slots.is_empty():
		view.hide()
		view.multimesh.visible_instance_count = 0
		return
	var box := AABB()
	for k in slots.size():
		var i := slots[k]
		var j := (i+1)%N
		var a := ends[i]
		var span := ends[j]-a
		var r := rays[i]
		var s := rays[j]
		var at := Vector3(a.x,.0,a.y)
		view.multimesh.set_instance_transform(k,Transform3D(Basis.IDENTITY,at))
		_window[k*3] = Vector4(a.x,a.y,span.x,span.y)
		_window[k*3+1] = Vector4(r.x,r.y,s.x,s.y)
		_window[k*3+2] = arcs[i]
		if not k:
			box = AABB(at,Vector3.ZERO)
		for corner: int in [i,j]:
			var b := ends[corner]
			var floor_at := b-rays[corner].normalized()*FEED
			var pour := b+rays[corner]*plunge
			box = box.expand(Vector3(floor_at.x,.0,floor_at.y))
			box = box.expand(Vector3(b.x,.0,b.y))
			if arcs[i].w>.0:
				box = box.expand(Vector3(pour.x,-arcs[i].w,pour.y))
	view.custom_aabb = box.grow(.26)
	ink.set_shader_parameter(&"window",_window)
	view.multimesh.visible_instance_count = slots.size()
	view.show()
	uploads += 1
