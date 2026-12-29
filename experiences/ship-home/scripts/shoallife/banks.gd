# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All candidates come from an actual wet/dry edge. Work in island metres
## until the final conversion to the landing frame. Reuse the two surveys
## already made for the plants above and below the high-water line.
const Littoral := preload("../littoral/littoral.gd")
const Drifts := Littoral.Drifts
const Shelf := Littoral.Waterline.Shelf
const N := Shelf.N
const SEA := Shelf.SEA
const DEPTH := .39
const RADIUS := 2.32
const LIMIT := 12
const SAMPLE_LIMIT := 160
const SEPARATION := 15.5

class Pool:
	var centre: Vector3
	var stand: Vector3
	var out: Vector3
	var seed_id: int

var _points := PackedVector3Array()
var _rings := 0
var _plants: Drifts
var _grown := {}
var _offset: Vector3

# A line connecting the ends of a row cuts both spokes. The rows are
# nested, including the non-uniform lagoon bands and the outer stacks.
func _distance(p: Vector2, i: int, k: int, row: int) -> float:
	var a := _points[row*N+i]
	var b := _points[row*N+k]
	return (p-Vector2(a.x,a.z)).dot(Vector2(b.z-a.z,a.x-b.x).normalized())

func _first(p: Vector2, i: int, k: int, radius: float) -> int:
	var lo := 1
	var hi := _rings+Shelf.LAGOON
	while lo < hi:
		var mid := (lo+hi)/2
		if _distance(p,i,k,mid)>radius:
			lo = mid+1
		else:
			hi = mid
	return lo

# Collider height and normal including the last dry row. The visible
# ground and water both sit a small gap below the physical floor.
func _plane(p: Vector2) -> Vector4:
	var i := posmod(floori(Vector2(p.x,p.y/.9).angle()*(N/TAU)),N)
	var k := (i+1)%N
	var row := _first(p,i,k,.0)
	if row>_rings:
		return Vector4.INF
	var base := (row-1)*N
	var a := _points[base+i]
	var b := _points[base+N+i]
	var c := _points[base+N+k]
	var d := p-Vector2(a.x,a.z)
	var diagonal := c-a
	var n := diagonal.cross(b-a) if row==1 or Vector2(diagonal.x,diagonal.z).cross(d)<.0 \
			else (_points[base+k]-a).cross(diagonal)
	n = n.normalized()
	if n.y < .74:
		return Vector4.INF
	return Vector4(n.x,n.y,n.z,a.y-(d.x*n.x+d.y*n.z)/n.y)

# Reject a disk intersecting even a short diagonal at the minimum depth.
# Every face in the sector is affine. A shallow patch must either contain
# the centre, or the swept disk must cross its depth contour.
static func _deep(p: Vector2, a: Vector3, b: Vector3, c: Vector3) -> bool:
	const LOW := SEA-DEPTH
	if maxf(a.y,maxf(b.y,c.y)) < LOW:
		return true
	var x := Vector2(a.x,a.z)
	var y := Vector2(b.x,b.z)
	var z := Vector2(c.x,c.z)
	if Geometry2D.is_point_in_polygon(p,PackedVector2Array([x,y,z])):
		var n := (b-a).cross(c-a)
		if absf(n.y)<.00001 or a.y-Vector2(n.x,n.z).dot(p-x)/n.y>=LOW:
			return false
	if minf(a.y,minf(b.y,c.y))>=LOW:
		return true
	# Put the single corner on the opposite side first.
	if (a.y<LOW)==(b.y<LOW):
		return _miss(p,c,a,b,LOW)
	if (a.y<LOW)==(c.y<LOW):
		return _miss(p,b,a,c,LOW)
	return _miss(p,a,b,c,LOW)

static func _miss(p: Vector2, a: Vector3,b: Vector3,c: Vector3,h: float) -> bool:
	var x := a.lerp(b,(h-a.y)/(b.y-a.y))
	var y := a.lerp(c,(h-a.y)/(c.y-a.y))
	var q := Geometry2D.get_closest_point_to_segment(p,Vector2(x.x,x.z),Vector2(y.x,y.z))
	return p.distance_squared_to(q)>RADIUS*RADIUS

func _basin(p: Vector2) -> bool:
	var q := Vector2(p.x,p.y/.9)
	if q.length() < RADIUS*2.:
		return false
	var spread := asin(RADIUS/(.9*q.length()))
	var start := floori((q.angle()-spread)*(N/TAU))
	var end := floori((q.angle()+spread)*(N/TAU))
	for sector in range(start,end+1):
		var i := posmod(sector,N)
		var k := (i+1)%N
		var first := _first(p,i,k,RADIUS)
		for row in range(first,_rings+Shelf.LAGOON+1):
			var base := (row-1)*N
			var a := _points[base+i]
			var c := _points[base+N+k]
			if not _deep(p,a,_points[base+N+i],c) or not _deep(p,a,c,_points[base+k]):
				return false
			if _distance(p,i,k,row)<-RADIUS:
				break
			if row==_rings+Shelf.LAGOON:
				return false
	return true

# Include every potential leaf and stone, even the smaller pieces hidden
# at low ground cover. Never insert anything into Littoral's active cells.
func _open(p: Vector2) -> bool:
	if not _plants.clear(p,RADIUS):
		return false
	var width := Vector2.ONE*(RADIUS+Drifts.SPAN)
	var low := Vector2i(((p-width)/Drifts.CELL).floor())
	var high := Vector2i(((p+width)/Drifts.CELL).floor())
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var cell := Vector2i(x,z)
			for foot: Vector3 in _plants._occupied.get(cell,[]):
				if p.distance_squared_to(Vector2(foot.x,foot.y))<pow(RADIUS+foot.z,2.):
					return false
			if not _plants.anchors.has(cell):
				continue
			if not _grown.has(cell):
				_grown[cell] = _plants.grow(cell)
			for piece: Drifts.Piece in _grown[cell]:
				var at := piece.pose.origin
				var radius := RADIUS+Drifts.RADIUS*piece.pose.basis.x.length()
				if p.distance_squared_to(Vector2(at.x,at.z))<radius*radius:
					return false
	return true

func _bank(patches, foot: Vector2, out: Vector2) -> Vector3:
	for step: float in [1.02,1.91,3.26,5.1]:
		var p := foot-out*step
		var plane := _plane(p)
		if not plane.is_finite() or plane.w<SEA+.16 or plane.w>SEA+3.6:
			continue
		var local := p+Vector2(_offset.x,_offset.z)
		if not patches.clear(local,.43):
			continue
		var back := _plane(p-.64*out)
		if back.is_finite() and back.w>=SEA+.14 and absf(back.w-plane.w)<.42:
			return Vector3(local.x,plane.w,local.y)
	return Vector3.INF

static func _apart(p: Vector3, pools: Array[Pool]) -> bool:
	for other in pools:
		if p.distance_squared_to(other.centre)<SEPARATION*SEPARATION:
			return false
	return true

func find_pools(shore: Littoral, patches) -> Array[Pool]:
	var pools: Array[Pool] = []
	var line := shore._edge
	if line.points.is_empty() or not shore._rafts or patches.shelf.points.is_empty():
		return pools
	_points = patches.shelf.points
	_rings = _points.size()/N-Shelf.LAGOON-Shelf.SHELL.size()-1
	_plants = shore._drifts
	_offset = shore.position
	# Inspect the accessible side nearest the landing first. Retain the
	# same survey at all quality levels and after a district is rebuilt.
	var options: Array[Vector2] = []
	var stride := maxf(1.,float(line.points.size())/SAMPLE_LIMIT)
	var start := fposmod(patches.seed_id*.017,stride)
	var origin := Vector2(_offset.x,_offset.z)
	for j in mini(SAMPLE_LIMIT,line.points.size()):
		var i := floori(start+j*stride)
		options.append(Vector2((line.points[i]+origin).length_squared(),i))
	options.sort()
	for option in options:
		var i := int(option.y)
		var p := line.points[i].lerp(line.ends[i],.51)
		var out := (line.ends[i]-line.points[i]).orthogonal().normalized()
		if out==Vector2.ZERO:
			continue
		var sample := p+out*(4.43+.47*sin(i*5.81+start))
		var centre := _offset+Vector3(sample.x,0.,sample.y)
		if not _apart(centre,pools):
			continue
		var stand := _bank(patches,p,out)
		if not stand.is_finite() or not _open(sample) or not _basin(sample):
			continue
		var pool := Pool.new()
		pool.centre = centre
		pool.stand = stand
		pool.out = Vector3(out.x,0.,out.y)
		pool.seed_id = patches.seed_id+149*i
		pools.append(pool)
		if pools.size()>=LIMIT:
			break
	return pools
