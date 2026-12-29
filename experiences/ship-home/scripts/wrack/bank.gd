# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A dry-side survey of the actual directed crossings traced by Littoral.
## Coordinates here are island metres until planting. Never sample a smooth
## height function, the distant LOD, an offshore stack or the hanging keel.
const Waterline := preload("../littoral/waterline.gd")
const Patches := preload("../underfoot/patches.gd")
const Landscape := preload("../biome_landscape.gd")
const Coast := Waterline.Coast
const SEA := Coast.SEA_Y
const N := Coast.SEGMENTS
const CELL := Waterline.CELL
const OUTER := 4
const MISSING := Vector4(0,1,0,-INF)
const SPAN := {"orchard":10.1,"autumn":10.9,"fen":13.8,"reed":10.2,"prism":11.6,"ember":12.2,"steppe":13.7}
const SPACE := 6.8
const PAD := .597
const HEIGHT := .318
const TOWARD := [.0,.47,.94,1.41]
const RIM := [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]


class Mark:
	var edge: Vector2
	var inland: Vector2
	var id: String
	var seed_id: int


class Sprig:
	var pose: Transform3D
	var ink: Color
	var rank: float


class Garden:
	var root: Sprig
	var pod: Dictionary
	var litter: Array[Sprig] = []


var cells: Dictionary[Vector2i,Array] = {}
var keys: Dictionary[String,bool] = {}
var offset := Vector3.ZERO
var biome := ""
var _origin := Vector2.ZERO
var _rings := 0
var _points := PackedVector3Array()
var _shore: Waterline
var _patches: Patches


func prepare(field) -> bool:
	if not field.underfoot or not field.littoral or not field.terrain:
		return false
	_patches = field.underfoot.patches
	_shore = field.littoral._edge
	if not _patches or not _shore or _shore.points.is_empty() or not SPAN.has(_patches.biome):
		return false
	_points = _patches.shelf.points
	_rings = Coast.new(true).land_rings(field.entry.land.form)
	# Both producers validate the full index strip against the same mesh.
	if _points.size()!=N*(_rings+Waterline.Shelf.LAGOON+Waterline.Shelf.SHELL.size()+1):
		return false
	offset = field.child.position+field.terrain.position
	if not offset.is_finite() or offset!=_patches.offset:
		return false
	_origin = Vector2(offset.x,offset.z)
	biome = _patches.biome
	var prefix := String(field.entry.key)+"/wrack/v1/"
	var rng := RandomNumberGenerator.new()
	rng.seed = _patches.seed_id+34721
	# Space the projected sites first. No terrain probes, scenery loads
	# or new cells for the interior. The sampler is independent of camera,
	# quality, weather and the order in which nearby marks are developed.
	for i in _shore.points.size():
		var a := _shore.points[i]
		var delta := _shore.ends[i]-a
		var length := delta.length()
		if length<.03:
			continue
		var along := delta/length
		var inland := -along.orthogonal()
		var spacing := float(SPAN[biome])*(1.-.21*inland.dot(_patches.wind))
		var step := rng.randf()*spacing
		var slot := 0
		while step<length:
			var edge := a+along*step
			if _separated(edge):
				var mark := Mark.new()
				mark.edge = edge
				mark.inland = inland
				mark.id = prefix+str(i)+"/"+str(slot)
				mark.seed_id = mark.id.hash()
				var cell := Vector2i((edge/CELL).floor())
				if not cells.has(cell):
					cells[cell] = []
				cells[cell].append(mark)
				keys[mark.id] = false
			slot += 1
			step += spacing*rng.randf_range(.88,1.36)
	return not keys.is_empty()


func _separated(p: Vector2) -> bool:
	var lo := Vector2i(((p-Vector2.ONE*SPACE)/CELL).floor())
	var hi := Vector2i(((p+Vector2.ONE*SPACE)/CELL).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var cell := Vector2i(x,z)
			if cells.has(cell):
				for other: Mark in cells[cell]:
					if p.distance_squared_to(other.edge)<SPACE*SPACE:
						return false
	return true


# The normal planting query ends at 97% of the last land ring. The
# foreshore commonly lies beyond that ring. Walk the few actual shelves
# from the last land edge, with the same diagonal as Shelf._strip.
func face(p: Vector2) -> Vector4:
	var angle := Vector2(p.x,p.y/.90).angle()
	var i := posmod(floori(angle*N/TAU),N)
	var k := (i+1)%N
	var a := _points[_rings*N+i]
	var b := _points[_rings*N+k]
	var u := Vector2(a.x,a.z)
	var v := Vector2(b.x,b.z)
	var depth := p.cross(v-u)/u.cross(v)
	var row := maxi(0,floori(depth*_rings))
	if depth>=1.:
		row = _rings
		while row<_rings+OUTER:
			# Both ends of each inner edge have to be dry. The selected
			# face then has a continuous dry connection back to the rim.
			# A submerged band followed by an offshore stack is ineligible.
			if minf(a.y,b.y)<=SEA:
				return MISSING
			a = _points[(row+1)*N+i]
			b = _points[(row+1)*N+k]
			u = Vector2(a.x,a.z)
			v = Vector2(b.x,b.z)
			if (p-u).cross(v-u)<=.0:
				break
			row += 1
		if row>=_rings+OUTER:
			return MISSING
	var base := row*N
	a = _points[base+i]
	b = _points[base+N+i]
	var c := _points[base+N+k]
	var d := p-Vector2(a.x,a.z)
	if row and Vector2(c.x-a.x,c.z-a.z).cross(d)>.0:
		b = c
		c = _points[base+k]
	var normal := (c-a).cross(b-a).normalized()
	if normal.y<.01:
		return MISSING
	return Vector4(normal.x,normal.y,normal.z,a.y-(d.x*normal.x+d.y*normal.z)/normal.y)


func _dry(p: Vector2, radius: float) -> bool:
	# The nearest water may be the other side of a narrow bar.
	var cell := Vector2i((p/CELL).floor())
	if not _shore.cells.has(cell):
		return false
	var near := INF
	for i in _shore.cells[cell]:
		var at := Geometry2D.get_closest_point_to_segment(p,_shore.points[i],_shore.ends[i])
		near = minf(near,p.distance_squared_to(at))
	return near>radius*radius and near<=3.86*3.86


func _clear(p: Vector2, radius: float) -> bool:
	# Keep the future district, two stakes, rock, trunk and vent radii,
	# original flight corridor, overlook and cave approaches reserved.
	return not Landscape.reserved(p,radius) and _patches.clear(p+_origin,radius)


func _supported(p: Vector2, hit: Vector4, radius: float) -> bool:
	for delta: Vector2 in RIM:
		var d := delta*radius
		var level := hit.w-(d.x*hit.x+d.y*hit.z)/hit.y
		if level<SEA+.044 or absf(face(p+d).w-level)>.006:
			return false
	return true


# The walking collider is 28 mm above the painted island. Check the
# approach from inland with room for a capsule on either shoulder.
func _approach(p: Vector2, axis: Vector2) -> Vector3:
	var stand := Vector3.INF
	for distance: float in TOWARD:
		var at := p+axis*distance
		var plane := face(at)
		if plane.y<.903 or plane.w<SEA+.224 or not _clear(at,.51):
			return Vector3.INF
		if distance==.94:
			stand = Vector3(at.x,plane.w+Coast.GAP,at.y)+offset
		for s: float in [-.34,.34]:
			var side := face(at+axis.orthogonal()*s)
			if side.y<.903 or side.w<SEA+.147 or absf(side.w-plane.w)>.171:
				return Vector3.INF
	return stand


func _sprig(at: Vector2, plane: Vector4, size: float, forward: Vector2, rng: RandomNumberGenerator) -> Sprig:
	var normal := Vector3(plane.x,plane.y,plane.z)
	var turn := Basis(Vector3.UP,atan2(forward.x,forward.y))
	var sprig := Sprig.new()
	var basis := (Basis(Quaternion(Vector3.UP,normal))*turn).scaled(Vector3.ONE*size)
	sprig.pose = Transform3D(basis,Vector3(at.x,plane.w,at.y)+offset)
	sprig.ink = Color(rng.randf(),rng.randf(),(plane.w-SEA)*.75,1.)
	return sprig


func _parent(mark: Mark, garden: Garden, rng: RandomNumberGenerator) -> Vector2:
	var size := rng.randf_range(.927,1.078)
	for shift: float in [rng.randf_range(1.16,1.89),2.39,.791,3.09]:
		var at := mark.edge+mark.inland*shift
		var plane := face(at)
		if plane.w<SEA+.224 or plane.w>SEA+1.093 or plane.y<.927:
			continue
		if not _dry(at,PAD) or not _clear(at,PAD) or not _supported(at,plane,.304*size):
			continue
		var stand := _approach(at,mark.inland)
		if not stand.is_finite():
			continue
		var root := _sprig(at,plane,size,mark.inland.rotated(rng.randf_range(-.64,.64)),rng)
		var pod := root.pose*(Vector3.UP*HEIGHT)
		var ground := Vector3(pod.x,face(Vector2(pod.x,pod.z)-_origin).w+offset.y+Coast.GAP,pod.z)
		if not ground.is_finite() or pod.y-ground.y<.15 or pod.y-ground.y>.45:
			continue
		garden.root = root
		garden.pod = {"key":mark.id,"point":pod,"stand":stand,"ground":ground,"biome":biome}
		return at
	return Vector2.INF


func develop(mark: Mark) -> Garden:
	var rng := RandomNumberGenerator.new()
	rng.seed = mark.seed_id
	var garden := Garden.new()
	var hub := _parent(mark,garden,rng)
	var used := PackedVector2Array()
	var along := mark.inland.orthogonal()
	var hand := 1. if rng.randf()<.5 else -1.
	for i in 4:
		var at := mark.edge+along*hand*rng.randf_range(.79,2.01)+mark.inland*rng.randf_range(.59,2.57)
		hand = -hand
		var size := rng.randf_range(.64,1.083)
		var plane := face(at)
		if plane.w<SEA+.112 or plane.w>SEA+1.16 or plane.y<.885:
			continue
		var radius := .421*size
		if hub.is_finite() and hub.distance_to(at)<PAD+radius:
			continue
		if not used.is_empty() and used[0].distance_to(at)<.89:
			continue
		if not _dry(at,radius) or not _clear(at,radius) or not _supported(at,plane,.291*size):
			continue
		var sprig := _sprig(at,plane,size,mark.inland.rotated(rng.randf_range(-.87,.87)),rng)
		sprig.rank = rng.randf_range(.16,.53) if used.is_empty() else rng.randf_range(.39,1.)
		garden.litter.append(sprig)
		used.append(at)
		if used.size()==2:
			break
	return garden
