# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A read-only pass over the polar triangles already indexed by the coves.
## No raycasts, second terrain generator, scene references or random streams
## shared with the island. Use island XZ for the shelf, field XZ for people.
const Map := preload("../tidelands/bays.gd")
const Seed := Map.Survey.Seed
const N := Map.Surface.N
const ROWS := Map.Surface.Shelf.LAGOON
const LIMIT := 9
const LAND := 17.25  # Airspace.REACH is 12.6 m, before the retreating camera.
const LIP := 22.
const SWIM := 8.5
const DEPTH := 32.
const HALF := deg_to_rad(51.)
const FAR := 176.
const CAMERA := 16.
var examined := 0
var _east := Vector2.ZERO
var _west := Vector2.ZERO
var _horizon := FAR

# The low silt bars drop below legible scale first in delta haze.
static func distance_scale(biome: String) -> float:
	return .75 if biome=="reed" else 1.

# Crossing.plot may choose any of seven lanes on this same arc. Reserve
# their convex fan, expanded by the orbit of the returning camera. The
# windage and elliptical projection matter on the narrow river deltas.
func _approach(entry: Dictionary) -> void:
	var distance: float = entry.land.radius*(1.96+.13*Seed.sample(entry.key+"/quay/range"))
	var road := acos(Map.Coast.PAD_FROM_CENTER.x/distance)+.27*(Seed.sample(entry.key+"/quay/lee")-.5)
	_east = (Vector2.from_angle(road-.64)*Vector2(1.,.90)).normalized()
	_west = (Vector2.from_angle(road+.64)*Vector2(1.,.90)).normalized()

func _reserved(q: Vector2, at: Vector2, radius: float, bays: Map, shoals) -> bool:
	if _east.cross(q)>-radius-24. and _west.cross(q)<radius+24.: return true
	if at.length()<radius+36. or Map.Survey.LANDING.grow(radius+12.).has_point(at) \
			or Map.Survey.PARCEL.grow(radius+12.).has_point(at):
		return true
	for bay in bays.sites:
		var stand := at-Map.plan(bay.stand)
		var nearest := minf(stand.length(),at.distance_to(Map.plan(bay.centre)))
		if nearest<radius+9.: return true
		# Inland rivers can face every point of the compass. Protect the
		# full viewing cone even on Far, including the observer's boom and
		# the whole outcrop. Behind that range no batch can be submitted.
		if nearest>_horizon+radius+CAMERA: continue
		var axis := Map.plan(-bay.frame.basis.z)
		var v := stand+axis*4.5
		var forward := v.dot(axis)
		if forward>0. and absf(v.cross(axis))*cos(HALF)-forward*sin(HALF)<radius+1.:
			return true
	if shoals:
		for school in shoals.schools:
			if at.distance_to(Map.plan(school.pool.centre))<radius+12. \
					or at.distance_to(Map.plan(school.pool.stand))<radius+12.:
				return true
	return false

# Compute a conservative vertical interval over the entire footprint and a
# wet margin. Every point of either triangle lies within its four corner
# samples. Even a stack between two test rays will therefore be excluded.
static func _depth(bays: Map, q: Vector2, at: Vector2, radius: float) -> float:
	var grid := bays.floor_map._outer
	var polar := Vector2(q.x,q.y/.90)
	var margin := radius+LIP
	if polar.length()*.90 <= margin: return .0
	var sector := polar.angle()*(N/TAU)
	var span := asin(margin/(polar.length()*.90))*(N/TAU)
	var first := floori(sector-span)
	var end := floori(sector+span)+1
	for s in range(first,end):
		var i := posmod(s,N)
		var k := (i+1)%N
		var a := Map.plan(grid[i])
		var b := Map.plan(grid[k])
		if s==floori(sector) and (b-a).cross(q-a)>=.0: return .0
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q,a,b))<radius+LAND: return .0
		a = Map.plan(grid[ROWS*N+i])
		b = Map.plan(grid[ROWS*N+k])
		if s==floori(sector) and (b-a).cross(q-a)<=.0: return .0
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q,a,b))<margin: return .0
	var low := bays.ground(Map.at(at,Map.SEA))
	if not is_finite(low) or low>Map.SEA-.8: return .0
	var wet := radius+SWIM
	var datum := Map.Coast.SEA_Y
	for s in range(first,end):
		var i := posmod(s,N)
		var k := (i+1)%N
		for row in ROWS:
			var a := grid[row*N+i]
			var b := grid[row*N+k]
			var c := grid[(row+1)*N+i]
			var d := grid[(row+1)*N+k]
			var lo := Map.plan(a.min(b).min(c).min(d))
			var hi := Map.plan(a.max(b).max(c).max(d))
			if q.distance_squared_to(q.clamp(lo,hi))>wet*wet: continue
			var high := maxf(maxf(a.y,b.y),maxf(c.y,d.y))
			if high>datum-.6: return .0
			low = minf(low,minf(minf(a.y,b.y),minf(c.y,d.y))-Map.Coast.GAP)
	var depth := Map.SEA-low+.5
	return depth if depth<DEPTH else .0

func survey(field, bays: Map, art: Array[ArrayMesh]) -> Array[Dictionary]:
	var beds: Array[Dictionary] = []
	var grid := bays.floor_map._outer
	examined = 0
	if grid.size()!=(ROWS+1)*N or art.size()!=2: return beds
	var origin := Map.plan(field.child.position+field.terrain.position)
	if not origin.is_equal_approx(bays.floor_map._origin): return beds
	var solids: PackedVector3Array = field.terrain.get_meta(&"biome_footprints",PackedVector3Array())
	var seed_id: int = field.entry.habitat.seed
	var size: float = field.entry.land.radius
	_approach(field.entry)
	_horizon = FAR*distance_scale(field.climate.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_id+7003
	var cap := clampi(roundi(size/23.),6,LIMIT)
	var gap := clampf(size*.3,36.,89.)
	var start := rng.randi_range(0,N-1)
	var first := rng.randi_range(0,1)
	# Visit each spoke at most once. The stride traverses all 112 sectors
	# while spreading the first choices around the island.
	for probe in N:
		examined += 1
		var i := (start+probe*43)%N
		var a := Map.plan(grid[i])
		var b := Map.plan(grid[(i+1)%N])
		var land := a.lerp(b,rng.randf_range(.15,.85))
		var normal := (b-a).orthogonal().normalized()
		var out := normal.lerp(land.normalized(),.38).normalized()
		var kind := (first+beds.size())%2
		var width := rng.randf_range(.78,1.13)*clampf(size/225.,1.,1.25)
		var height := width*rng.randf_range(.74,1.31)
		var scale3 := Vector3(width,height,width*rng.randf_range(.79,1.06))
		var radius := float(art[kind].get_meta(&"reach"))*maxf(scale3.x,scale3.z)+.6
		var q := land+out*(radius+LAND+rng.randf_range(3.5,17.))
		var at := q+origin
		if _reserved(q,at,radius,bays,field.shoals): continue
		var blocked := false
		for old in beds:
			if at.distance_to(Map.plan(old.pose.origin))<gap+radius+old.radius:
				blocked = true
				break
		if blocked: continue
		var depth := _depth(bays,q,at,radius)
		if depth<=0.: continue
		for p in solids:
			if q.distance_to(Vector2(p.x,p.y))<radius+p.z+2.:
				blocked = true
				break
		if blocked: continue
		var turn := rng.randf_range(-.31,.31)+PI*rng.randi_range(0,1)
		var axis := Basis.looking_at(Map.at(out.rotated(turn),.0)).scaled_local(scale3)
		var pose := Transform3D(axis,Map.at(at,Map.SEA))
		var ink := Color(depth/DEPTH,rng.randf(),rng.randf(),rng.randf())
		beds.append({"pose":pose,"radius":radius,"kind":kind,"ink":ink,"out":out})
		if beds.size()>=cap: break
	return beds
