# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short-lived upper surface in FieldLanding metres. Read the borrowed mesh
## once, while its tree and stone placements are still in island coordinates.
const Shelf := preload("../biome_shelf.gd")
const Coast := preload("../atlas_coast.gd")
const Trees := preload("../biome_botany.gd")
const Rocks := preload("../biome_geology.gd")
const N := Shelf.N
const SEA := Shelf.SEA - Coast.GAP
const CELL := 4.
const PORT := Rect2(17., -15., 28., 26.)
var centre: Vector2
var radius: float
var peak := Vector3.ZERO
var axis: Vector2
var _corner: Vector2
var _width: int
var _ceiling := PackedFloat32Array()
var _points: PackedVector3Array
var _rings: int
var _origin: Vector3
var _roof: float
# A block starts on all three mesh strides. Pages are in coarse chart
# cells, not metres. Neither index survives the two profile calculations.
const BLOCK := 4
const PAGE := 8
var _pages: Dictionary[Vector2i, Array] = {}
var _covered := PackedByteArray()
var _horizon := false
# A tight second grid inside the apron. A 4-stride triangle high on
# a distant ridge must not exile a low flight above an entire valley.
const PATCH := 64
const STEP := 1.5
const EDGE := .5*PATCH*STEP
var _apron := PackedFloat32Array()
var _nearby := PackedVector4Array()

func trace(field) -> bool:
	var shape := field.terrain.mesh as ArrayMesh
	if not shape or shape.get_surface_count() != 1:
		return false
	var rings := Coast.new(true).land_rings(field.entry.land.form)
	var v: PackedVector3Array = shape.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if v.size() != (rings+Shelf.LAGOON+Shelf.SHELL.size()+1)*N:
		return false
	radius = field.entry.land.radius
	axis = field.climate.weather.axis
	var origin: Vector3 = field.child.position + field.terrain.position
	centre = Vector2(origin.x, origin.z)
	# Both courses stay inside this window, including on the smallest island.
	_width = ceili(3.4*radius/CELL)+4
	_corner = centre - Vector2.ONE*(.5*_width*CELL)
	_ceiling.resize(_width*_width)
	_ceiling.fill(SEA)
	_apron.resize(PATCH*PATCH)
	_apron.fill(SEA)
	_points = v
	_rings = rings
	_origin = origin
	for p in v:
		if p.y+origin.y > peak.y:
			peak = p+origin
	_index()
	var trees: Array = field.terrain.get_meta(&"biome_trees", [])
	if not trees.is_empty():
		var box := Trees.model(field.climate.id,"tree").get_aabb()
		for level in range(1,4):
			box = box.merge(Trees.model(field.climate.id,"tree",level).get_aabb())
		_crowns(trees,box,field.child.position,.75,Trees.width(field.climate.id,"tree"))
	var stones: Dictionary = field.terrain.get_meta(&"biome_stones", {})
	for kind: String in stones:
		var box := Rocks.model(kind).get_aabb().merge(Rocks.model(kind,true).get_aabb())
		_crowns(stones[kind],box,field.child.position,.1,Rocks.width(kind))
	# The same routes survive founding a town or upgrading its windmill.
	# Reserve the tallest roof over the whole parcel, even before it exists.
	_roof = maxf(.0,above(PORT.get_center(),PORT.size*.5))+13.
	# Pad, shuttle, sinkhole arch and console. The distant course also
	# clears the stock descent from behind the landing mat.
	_mark(Vector3(-15.,0.,-11.),Vector3(18.,5.3,13.))
	_local_box(Vector3(-15.,0.,-11.),Vector3(18.,5.3,13.))
	return true

func include_horizon() -> void:
	_horizon = true

# Bound whole blocks from the actual vertices, including the shared outer
# row and the angular seam. A coarse quad may reach into a page even when
# none of its corners lie there. Index its entire enclosing cell rectangle.
func _index() -> void:
	var end := _rings+Shelf.LAGOON
	_horizon = false
	_pages.clear()
	_covered.resize(end*N)
	_covered.fill(0)
	for row in range(0,end,BLOCK):
		var last := mini(row+BLOCK,end)
		for first in range(0,N,BLOCK):
			var start := row*N+first
			var low := _points[start]
			var high := low
			for j in range(row,last+1):
				var base := j*N
				for i in range(first,first+BLOCK+1):
					var p := _points[base+i%N]
					low = low.min(p)
					high = high.max(p)
			high += _origin
			if high.y<=SEA: continue
			low += _origin
			if high.x > -EDGE and high.z > -EDGE and low.x < EDGE and low.z < EDGE:
				_load_block(start)
			var x0 := maxi(0,floori((low.x-_corner.x)/CELL))
			var z0 := maxi(0,floori((low.z-_corner.y)/CELL))
			var x1 := mini(_width-1,floori((high.x-_corner.x)/CELL))
			var z1 := mini(_width-1,floori((high.z-_corner.y)/CELL))
			if x0>x1 or z0>z1: continue
			for z in range(z0/PAGE,z1/PAGE+1):
				for x in range(x0/PAGE,x1/PAGE+1):
					var page := Vector2i(x,z)
					if not _pages.has(page): _pages[page] = []
					_pages[page].append(start)

# Full blocks are written once, even when several pages share them. The
# roof and low pass must see stride 1 only, before any alternate LOD.
func _load_block(start: int) -> void:
	var level := _covered[start]
	if level==2 or (level==1 and not _horizon): return
	var row := start/N
	var first := start%N
	if level==0: _cover(row,first,1)
	if _horizon and row<_rings:
		_cover(row,first,2)
		_cover(row,first,4)
	_covered[start] = 2 if _horizon else 1

func _cover(begin: int, first: int, stride: int) -> void:
	var end := mini(begin+BLOCK,_rings+Shelf.LAGOON if stride==1 else _rings)
	for row in range(begin,end,stride):
		var next := mini(row+stride,_rings) if row < _rings else row+1
		for i in range(first,first+BLOCK,stride):
			var k := (i+stride)%N
			var a := _points[row*N+i]
			var b := _points[row*N+k]
			var c := _points[next*N+i]
			var d := _points[next*N+k]
			var high := a.max(b).max(c).max(d)+_origin
			if high.y <= SEA: continue
			var low := a.min(b).min(c).min(d)+_origin
			_mark(low,high)
			if stride == 1 and high.x > -EDGE and high.z > -EDGE and low.x < EDGE and low.z < EDGE:
				_local_triangle(a+_origin,c+_origin,d+_origin)
				if row: _local_triangle(a+_origin,d+_origin,b+_origin)

# The maximum of a plane over an intersecting grid square is attained
# at its uphill corner. Restrict that bound by the triangle's own peak.
func _local_triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	var lo := a.min(b).min(c)
	var hi := a.max(b).max(c)
	if hi.y<=SEA: return
	var n := (b-a).cross(c-a)
	if absf(n.y)<.00001 or hi.y-lo.y<.25:
		_local_box(lo,hi)
		return
	var grade := -Vector2(n.x,n.z)/n.y
	var offset := a.y-grade.dot(Vector2(a.x,a.z)) + STEP*(maxf(.0,grade.x)+maxf(.0,grade.y))
	_local_box(lo,hi,grade,offset)

func _local_box(a: Vector3,b: Vector3,grade:=Vector2.ZERO,offset:=INF) -> void:
	var x0 := maxi(0,floori((a.x+EDGE)/STEP))
	var z0 := maxi(0,floori((a.z+EDGE)/STEP))
	var x1 := mini(PATCH,1+floori((b.x+EDGE)/STEP))
	var z1 := mini(PATCH,1+floori((b.z+EDGE)/STEP))
	if x0>=x1 or z0>=z1: return
	for z in range(z0,z1):
		var line := offset+grade.y*(z*STEP-EDGE)
		for x in range(x0,x1):
			var h := minf(b.y,line+grade.x*(x*STEP-EDGE))
			_apron[z*PATCH+x] = maxf(_apron[z*PATCH+x],h)

func local_top(at: Vector2,extent: float) -> float:
	var lo := Vector2i(((at+Vector2.ONE*(EDGE-extent))/STEP).floor())
	var hi := Vector2i(((at+Vector2.ONE*(EDGE+extent))/STEP).floor())
	if lo.x<0 or lo.y<0 or hi.x>=PATCH or hi.y>=PATCH:
		return above(at,Vector2.ONE*extent)
	var h := _roof if PORT.grow(extent).has_point(at) else SEA
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			h = maxf(h,_apron[z*PATCH+x])
	# A yawed mesh box can extend far beyond a narrow basalt column.
	# Use the same all-level radial footprint that kept the pad clear.
	for c in _nearby:
		if c.w > h and at.distance_squared_to(Vector2(c.x,c.y)) < (c.z+extent)*(c.z+extent):
			h = c.w
	return h

func _crowns(poses: Array, box: AABB, at: Vector3, sway: float, span: float) -> void:
	for pose: Transform3D in poses:
		var bounds := (pose*box).grow(sway)
		if bounds.end.y+at.y > SEA:
			_mark(bounds.position+at,bounds.end+at)
			var p := pose.origin+at
			var r := span*pose.basis.y.length()+sway
			if absf(p.x) < EDGE+r and absf(p.z) < EDGE+r:
				_nearby.append(Vector4(p.x,p.z,r,bounds.end.y+at.y))

func _mark(a: Vector3, b: Vector3) -> void:
	var x0 := maxi(0,floori((a.x-_corner.x)/CELL))
	var z0 := maxi(0,floori((a.z-_corner.y)/CELL))
	var x1 := mini(_width,1+floori((b.x-_corner.x)/CELL))
	var z1 := mini(_width,1+floori((b.z-_corner.y)/CELL))
	if x0>=x1 or z0>=z1: return
	for z in range(z0,z1):
		var offset := z*_width
		for x in range(x0,x1):
			_ceiling[offset+x] = maxf(_ceiling[offset+x],b.y)

func above(at: Vector2, extent: Vector2) -> float:
	var lo := Vector2i(((at-extent-_corner)/CELL).floor()).max(Vector2i.ZERO)
	var hi := Vector2i(((at+extent-_corner)/CELL).floor()).min(Vector2i.ONE*(_width-1))
	var h := _roof if PORT.intersects(Rect2(at-extent,extent*2.)) else SEA
	if lo.x>hi.x or lo.y>hi.y: return h
	for z in range(lo.y/PAGE,hi.y/PAGE+1):
		for x in range(lo.x/PAGE,hi.x/PAGE+1):
			var page := Vector2i(x,z)
			if not _pages.has(page): continue
			for start: int in _pages[page]: _load_block(start)
			if _horizon: _pages.erase(page)
	for z in range(lo.y,hi.y+1):
		var offset := z*_width
		for x in range(lo.x,hi.x+1):
			h = maxf(h,_ceiling[offset+x])
	return h

# Keep the summit flock above the low sweep where their routes intersect.
# Both charts are discarded as soon as the two profiles have been made.
func reserve(p: Vector3, half_width: float, top: float) -> void:
	_mark(p-Vector3(half_width,0.,half_width),p+Vector3(half_width,top,half_width))
