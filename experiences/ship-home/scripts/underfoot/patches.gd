# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Deterministic, disposable cells in FieldLanding metres. Retain the
## existing shelf's vertex positions only. No collision queries or bodies.
const Coast := preload("../atlas_coast.gd")
const Hollow := preload("../hollows/site.gd")
const Shelf := preload("../biome_shelf.gd")
const Site := preload("../overlook/site.gd")
const Village := preload("../districts/survey.gd")
const Airspace := preload("../ground/airspace.gd")
const CELL := 4.
const LIMIT := 9
const RADIUS := .38 # encloses every varied model, including tilt
const RIM_ERROR := .0017 # metres of departure from the root's triangle
# Index broad existing features in groups of four cells on each axis.
const BUCKET := CELL*4.
const MOORING := Vector2(-9.,3.)
const UP := Vector3.UP
# Test the four corners of a square enclosing each model's low edge.
# Its corners reach farther than the circular placement bounds.
const RIM := [Vector2(.92,.92),Vector2(.92,-.92),Vector2(-.92,.92),Vector2(-.92,-.92)]

class Specimen:
	var frame: Transform3D
	var pigment: Color
	var rank: float

var biome: String
var offset: Vector3
var bounds: AABB
var shelf := Shelf.new()
var seed_id: int
var wind: Vector2
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _obstacles: Dictionary[Vector2i, PackedVector3Array] = {}

func build(field) -> bool:
	var terrain: MeshInstance3D = field.terrain
	var mesh := terrain.mesh as ArrayMesh
	if not mesh or mesh.get_surface_count() != 1 or terrain.basis != Basis.IDENTITY:
		return false
	var rings := Coast.new(true).land_rings(field.entry.land.form)
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if points.size() != (1+rings+Shelf.LAGOON+Shelf.SHELL.size())*Shelf.N \
			or arrays[Mesh.ARRAY_INDEX] != Shelf._strip(rings,1):
		return false
	shelf.points = points
	offset = field.child.position + terrain.position
	bounds = AABB(mesh.get_aabb().position+offset,mesh.get_aabb().size)
	biome = field.climate.id
	seed_id = field.climate.tile_seed
	wind = field.climate.weather.axis
	# Recreate Landscape.prepare's first draw. Each specimen cell still
	# starts from its own seed, independent of this island-space survey.
	_rng.seed = seed_id+101
	shelf.set_wind(field.entry.land,_rng.randf()*TAU)
	_noise.seed = seed_id
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = .085
	_noise.fractal_octaves = 2
	for foot: Vector3 in terrain.get_meta(&"biome_footprints",PackedVector3Array()):
		_reserve(Vector2(foot.x+offset.x,foot.y+offset.z),foot.z)
	if field.wildlife and field.wildlife._vents:
		for vent: Vector3 in field.wildlife._vents.sources:
			_reserve(Vector2(vent.x,vent.z),1.9)
	for stake: Vector3 in field.marks.values():
		_reserve(Vector2(stake.x,stake.z),1.65)
	return true

# A small margin lets a specimen near the cell boundary see the same
# trunk, rock, vent or instrument as its neighbour across that boundary.
func _reserve(p: Vector2, radius: float) -> void:
	var extent := Vector2.ONE*(radius+.6)
	var lo := Vector2i(((p-extent)/BUCKET).floor())
	var hi := Vector2i(((p+extent)/BUCKET).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var cell := Vector2i(x,z)
			if not _obstacles.has(cell):
				_obstacles[cell] = PackedVector3Array()
			_obstacles[cell].append(Vector3(p.x,p.y,radius))

func clear(p: Vector2, r: float) -> bool:
	return not Site.reserved(p,r) and open_ground(p,r)

# The broad lookout reservation includes both shoulders. The short verge
# can use those after separately checking the real walk and lookout banks.
func open_ground(p: Vector2, r: float) -> bool:
	if Coast.GRADE.grow(r).has_point(p) or p.distance_to(MOORING) < 4.6+r \
			or Airspace.BAY.grow(r).has_point(p) or Hollow.reserved(p,r) \
			or Village.reserved(p+Coast.PAD_FROM_CENTER,r+.5):
		return false
	var cell := Vector2i((p/BUCKET).floor())
	if _obstacles.has(cell):
		for circle: Vector3 in _obstacles[cell]:
			if p.distance_squared_to(Vector2(circle.x,circle.y)) < (r+circle.z)*(r+circle.z):
				return false
	return true

# Use the yawed, measured landing and boarding envelopes. The parked
# centre need not be near the original berth, even on the first visit.
static func boarding(p: Vector2, margin: float, heavy: bool) -> bool:
	return Airspace.touches_hull(p,margin,heavy) or Airspace.EXIT.grow(margin).has_point(p) \
			or (not heavy and Airspace.BAY.grow(margin).has_point(p))

# Match the visible face, deliberately including the 28 mm gap below the
# walking collider. Reject a clump when its outer roots would bridge two
# different grades. Don't smooth the terrain or float the entire plant.
func _supported(at: Vector2, plane: Vector4, radius: float) -> bool:
	for axis: Vector2 in RIM:
		var d := axis*radius
		var y := plane.w - (plane.x*d.x+plane.z*d.y)/plane.y
		if y < Coast.SEA_Y+.065 or absf(shelf.planting_plane(at+d).w-y) > RIM_ERROR:
			return false
	return true

# The first form is most common on the biome's characteristic substrate.
# On tidal banks leave more valves than living shoots. Higher and drier
# ground favours the straw. A bare slope sheds plates and fallen leaves.
func _form(h: float, ny: float, patch: float, roll: float) -> int:
	var tidal := 1.-smoothstep(.27,1.72,h-Coast.SEA_Y)
	var slope := 1.-smoothstep(.84,.998,ny)
	var weights: Vector2
	match biome:
		"reed": weights = Vector2(.15+.33*patch,.05+.67*tidal)
		"fen": weights = Vector2(.16+.34*patch,.11+.52*tidal)
		"orchard": weights = Vector2(.07+.31*patch,.49-.28*slope)
		"autumn": weights = Vector2(.28+.25*patch,.16+.19*tidal)
		"steppe": weights = Vector2(.24+.16*patch,.53-.34*slope)
		"prism": weights = Vector2(.21+.39*slope,.17+.22*patch)
		_: weights = Vector2(.2+.24*patch,.11+.26*tidal)
	if roll < weights.x:
		return 0
	return 1 if roll < weights.x+weights.y else 2

static func _inside(start: Vector2, p: Vector2) -> bool:
	var f := p-start
	return minf(f.x,f.y) >= .18 and maxf(f.x,f.y) <= CELL-.18

# Spacing and contact apply equally to a parent stone and its spalls.
func _plant(cell: Vector2i, p: Vector2, size: float, taken: PackedVector3Array,
		direction: Vector2, axes: Vector3, patch: float, i: int, splinter := -1) -> Specimen:
	var radius := size*RADIUS
	if not clear(p,radius):
		return null
	for prev in taken:
		if p.distance_squared_to(Vector2(prev.x,prev.y)) < .533*(radius+prev.z)*(radius+prev.z):
			return null
	var at := p - Vector2(offset.x,offset.z)
	var plane := shelf.planting_plane(at)
	if not plane.is_finite() or plane.y < .82 or plane.w < Coast.SEA_Y+.1:
		return null
	if not _supported(at,plane,radius):
		return null
	var normal := Vector3(plane.x,plane.y,plane.z)
	var along := direction + Vector2(normal.x,normal.z)*1.34
	var yaw := -along.angle() + _rng.randf_range(-1.63,1.63) + PI*(i%2)
	var rotation := Basis(Quaternion(UP,normal))*Basis(UP,yaw)
	var variant := splinter
	if variant < 0:
		# Alternate arrangements change the cast of individual pieces,
		# independently of the seed stream and quality thinning.
		var kind := _form(plane.w,plane.y,patch,_rng.randf())
		variant = kind + 3*(hash(Vector3i(cell.x,cell.y,i+seed_id)) & 1)
	var item := Specimen.new()
	item.frame = Transform3D(rotation*Basis.from_scale(axes*size),Vector3(p.x,plane.w+offset.y,p.y))
	var glow := .12+.88*smoothstep(.38,.97,_rng.randf()) if biome == "ember" else _rng.randf_range(.34,.95)
	item.pigment = Color((variant+.5)/6.,_rng.randf(),_rng.randf(),glow)
	item.rank = _rng.randf()
	taken.append(Vector3(p.x,p.y,radius))
	return item

# The first large clinker to break in a deposit leaves a few smaller
# crust fragments at its foot. They spend the same cell budget.
func _spall(result: Array[Specimen], taken: PackedVector3Array, cell: Vector2i,
		direction: Vector2, count: int) -> void:
	var parent := result[-1]
	var size := parent.frame.basis.y.length()
	var at := Vector2(parent.frame.origin.x,parent.frame.origin.z)
	var axis := direction.rotated(_rng.randf_range(-PI,PI))
	var limit := mini(count,result.size()+2)
	var variant := 2 if parent.pigment.r > .5 else 5
	for i in 6:
		if result.size() >= limit:
			break
		var along := axis.rotated(2.4*i+_rng.randf_range(-.41,.41))
		var p := at + along*size*_rng.randf_range(.44,.81)
		if not _inside(Vector2(cell)*CELL,p):
			continue
		var chip := _plant(cell,p,minf(.68,size*_rng.randf_range(.46,.74)),
				taken,along,Vector3(.84,1.,.91),.0,20+i,variant)
		if chip:
			chip.rank = lerpf(chip.rank,parent.rank,.52)
			result.append(chip)
			variant = 7-variant # exchange the two arrangements of ash

func generate(cell: Vector2i) -> Array[Specimen]:
	var result: Array[Specimen] = []
	var start := Vector2(cell)*CELL
	var centre := start + Vector2.ONE*(CELL*.5)
	_rng.seed = hash(Vector3i(cell.x,cell.y,seed_id))
	var richness := _noise.get_noise_2dv(centre)
	# Fractures leave islands of debris on the two lips of an old flow.
	# The middle band remains bare. Plants grow in broader connected beds.
	if biome in ["ember","prism"]:
		richness = 2.*absf(richness)-.43
	var patch := smoothstep(-.4,.36,richness+_rng.randf_range(-.12,.12))
	if patch < .14:
		return result
	var direction := wind.rotated(_rng.randf_range(-1.19,1.19))
	var hub := centre + Vector2(_rng.randf_range(-.94,.94),_rng.randf_range(-.94,.94))
	var count := ceili(LIMIT*patch)
	var taken := PackedVector3Array()
	var spalls := biome == "ember" and count > 2
	for i in count*2:
		if result.size() >= count:
			break
		# Long windswept pockets with a few outlying fragments. Independent
		# cell seeds make a return on the opposite heading identical.
		var t := _rng.randf_range(-1.,1.)
		var crosswise := _rng.randf_range(-.82,.82) + .51*t*t
		var p := hub + direction*(1.84*t) + direction.orthogonal()*crosswise
		if not _inside(start,p):
			continue
		var size := _rng.randf_range(.56,1.26)*(1.-.24*absf(t))
		var axes := Vector3(1.-.16*absf(crosswise),1.,.93+.12*t)
		var item := _plant(cell,p,size,taken,direction,axes,patch,i)
		if not item:
			continue
		result.append(item)
		if spalls and size > .72 and floori(item.pigment.r*6.)%3 == 0:
			_spall(result,taken,cell,direction,count)
			spalls = false
	return result
