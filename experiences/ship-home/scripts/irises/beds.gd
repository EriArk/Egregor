# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A flowering bank is one loose colony and its younger neighbours.
## Decide the habitat once per colony. Root each plant on its own triangle.
const Patches := preload("../underfoot/patches.gd")
const Landscape := preload("../biome_landscape.gd")
const Waterline := preload("../littoral/waterline.gd")
const CELL := 8.
const LIMIT := 5
const RADIUS := .59
const FOOT := .235
const SEA := Patches.Coast.SEA_Y
# Preferred moisture, altitude, density, lean in the prevailing wind.
const HABITATS := {
	"orchard":Vector4(.54,.28,.73,.32),
	"autumn":Vector4(.42,.48,.66,.58),
	"reed":Vector4(.91,.04,.82,.71),
	"fen":Vector4(.79,.19,.72,.48),
	"prism":Vector4(.47,.64,.58,.36),
	"ember":Vector4(.19,.39,.53,.67),
	"steppe":Vector4(.16,.59,.57,.84)
}

class Plant:
	var frame: Transform3D
	var ink: Color
	var rank: float
	var selection := 0
	var planted := false

var patches: Patches
var _line: Waterline
var _soil := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _habitat: Vector4
var _altitude := .0
var _origin := Vector2.ZERO

func prepare(field) -> bool:
	patches = field.underfoot.patches
	if not patches or not HABITATS.has(patches.biome) or patches.shelf.points.is_empty():
		return false
	_origin = Vector2(patches.offset.x,patches.offset.z)
	_altitude = maxf(5.,field.entry.land.radius*.084)
	_habitat = HABITATS[patches.biome]
	if field.littoral:
		_line = field.littoral._edge
	_soil.seed = patches.seed_id+51679
	_soil.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_soil.frequency = .052
	_soil.fractal_octaves = 2
	return true

# Do not assume that low ground is next to water. A cut through a raised
# basin can put a wet niche far from the outer shore.
func _bank(p: Vector2) -> float:
	if not _line:
		return .0
	var key := Vector2i((p/Waterline.CELL).floor())
	if not _line.cells.has(key):
		return .0
	var nearest := 25.
	for i in _line.cells[key]:
		var q := Geometry2D.get_closest_point_to_segment(p,_line.points[i],_line.ends[i])
		nearest = minf(nearest,p.distance_squared_to(q))
	return 1.-smoothstep(.45,5.,sqrt(nearest))

func _root(p: Vector2, scale: float, direction: Vector2, kind: int, vigour: float,
		hue: float, rank: float) -> Plant:
	var local := p-_origin
	var radius := RADIUS*scale
	if not patches.clear(p,radius) or Landscape.reserved(local,radius):
		return null
	var plane := patches.shelf.planting_plane(local)
	if not plane.is_finite() or plane.y<.825 or plane.w<SEA+.23:
		return null
	if not patches._supported(local,plane,FOOT*scale):
		return null
	# Even the low tips on the downhill side must clear high water.
	var normal := Vector3(plane.x,plane.y,plane.z)
	if plane.w-SEA<radius*sqrt(maxf(.0,1.-normal.y*normal.y))+.065:
		return null
	var site := Plant.new()
	var aim := direction.rotated(_rng.randf_range(-1.61,1.61)*(1.-.51*_habitat.w))
	var frame := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,-aim.angle())
	var at := Vector3(p.x,plane.w+patches.offset.y,p.y)
	site.frame = Transform3D(frame.scaled(Vector3.ONE*scale),at)
	site.ink = Color((kind+.5)*.25,hue,_rng.randf(),vigour)
	site.rank = rank
	return site

# The two mature forms are neighbours with different niches. A damp
# hollow favours lamps and flags. Exposed clay carries pads, an orchard
# verge ripens into hips, and an upper glass bench grows fluted fans.
func _mature(water: float, high: float, lee: float, rich: float) -> int:
	var share: float
	match patches.biome:
		"reed": share = .19+.81*water-.29*high
		"fen": share = .36+.5*water+.52*lee+.18*rich
		"orchard": share = .38+.56*water-.32*high+.29*rich
		"autumn": share = .4+.32*high+.39*water-.21*rich
		"steppe": share = 1.-.7*water-.4*lee+.11*high
		"prism": share = .31+.57*high+.42*water
		_: share = .68-.41*water+.37*lee+.18*high
	return 0 if _rng.randf()<clampf(share,.19,.87) else 1

func generate(key: Vector2i) -> Array[Plant]:
	var bed := _colony(key)
	if bed.size()<2 and patches.biome=="ember":
		_ash_seam(key,bed)
	return bed

# The caldera sheds its topsoil. Small tongues of newly exposed basalt
# between dry gullies hold shorter torch plants on the contour. Only use
# open shoulders with at most one existing plant. Keep pairs together
# at normal density even if a nearby shoot falls within a landing.
func _ash_seam(key: Vector2i,bed: Array[Plant]) -> void:
	var centre := (Vector2(key)+Vector2.ONE*.5)*CELL
	var plane := patches.shelf.planting_plane(centre-_origin)
	if not plane.is_finite() or plane.w-SEA<.62:
		return
	var slope := Vector2(plane.x,plane.z)
	var grade := slope.length()
	if grade<.034 or grade>.41:
		return
	var high := smoothstep(2.,_altitude,plane.w-SEA)
	var contour := slope.orthogonal()/grade
	var lee := patches.wind.dot(slope)/grade
	_rng.seed = hash(Vector3i(key.x,key.y,patches.seed_id+70249))
	if _rng.randf()<high*(.62-.28*lee):
		return
	var hub := centre+Vector2(_rng.randf_range(-1.26,1.26),_rng.randf_range(-1.26,1.26))
	var warm := clampf(_rng.randf_range(.21,.7)+.13*lee,.0,1.)
	var start := bed.size()
	# When the one survivor is still on the outer lip, try the measured
	# central face first. Spread a second, shorter arm across its grade.
	var lip := false
	if start:
		var last := bed[0].frame.origin
		lip = centre.distance_squared_to(Vector2(last.x,last.z))>2.45*2.45
		if lip:
			hub = centre
	var count := start+2+int(_rng.randf()>.62)
	var main := 0 if warm>.33 or lip else 3
	for i in 5:
		var t := (i+1)/2*(1. if i%2 else -1.)*_rng.randf_range(.69,.88)
		var p := hub+contour*t+slope/grade*_rng.randf_range(-.27,.27)
		if lip and i==0:
			p = centre
		elif i==4:
			p = centre-slope/grade*_rng.randf_range(1.33,1.73)
		var leading := bed.size()==start
		var kind := main if leading else (2 if i%2 else 3-main)
		var size := _rng.randf_range(.71,.76 if lip else .86) if leading else _rng.randf_range(.49,.68)
		var rank := _rng.randf_range(.27,.68) if leading else _rng.randf_range(.39,.74)
		var crowded := false
		for prev in bed:
			var at := prev.frame.origin
			if p.distance_to(Vector2(at.x,at.z))<.41*(size+prev.frame.basis.y.length()):
				crowded = true
				break
		if crowded:
			continue
		var plant := _root(p,size,contour,kind,.79-.18*high,warm,rank)
		if plant:
			bed.append(plant)
			if bed.size()>=count:
				break

func _colony(key: Vector2i) -> Array[Plant]:
	var bed: Array[Plant] = []
	var min_at := Vector2(key)*CELL
	_rng.seed = hash(Vector3i(key.x,key.y,patches.seed_id+15823))
	var hub := min_at+Vector2(_rng.randf_range(1.54,6.46),_rng.randf_range(1.54,6.46))
	var centre := hub-_origin
	var plane := patches.shelf.planting_plane(centre)
	if not plane.is_finite() or plane.y<.8 or plane.w<SEA+.08:
		return bed
	var bank := _bank(centre)
	var high := smoothstep(1.,_altitude,plane.w-SEA)
	var slope := Vector2(plane.x,plane.z)
	var lee := slope.dot(patches.wind)
	var rich := _soil.get_noise_2dv(hub)
	var water := clampf(.43+.52*bank+.19*(1.-high)+.34*lee+.22*rich-.81*slope.length(),.0,1.)
	var fit := clampf(1.-.76*absf(_habitat.x-water)-.31*absf(_habitat.y-high),.0,1.)
	# Long sweeps across neighbouring cells, with bare breaks. Keep the
	# colours within a group related, independent of the active camera.
	var abundance := _habitat.z*(.41+.61*fit+.63*rich)+.08*bank
	if _rng.randf()>abundance:
		return bed
	var aim := patches.wind.rotated(_rng.randf_range(-.74,.74))
	if slope.length_squared()>.008:
		var contour := slope.orthogonal().normalized()
		if contour.dot(aim)<0.:
			contour = -contour
		aim = aim.lerp(contour,.73-.48*_habitat.w).normalized()
	var hue := clampf(_rng.randf()*.5+.35*water+.15*high,.0,1.)
	var kind := _mature(water,high,lee,rich)
	var total := clampi(roundi(1.1+2.65*fit+1.36*rich+_rng.randf()),2,LIMIT)
	var taken := PackedVector3Array()
	for j in total*2:
		if bed.size()>=total:
			break
		var p := hub
		var t := .0
		if j:
			t = _rng.randf_range(-1.,1.)
			var crosswind := _rng.randf_range(-1.02,1.02)+.46*t*t
			p += aim*(2.18*t)+aim.orthogonal()*crosswind
		var d := p-min_at
		if minf(d.x,d.y)<.49 or maxf(d.x,d.y)>CELL-.49:
			continue
		var leading := bed.is_empty()
		var size := _rng.randf_range(.78,.99) if leading else _rng.randf_range(.54,.89)
		size *= (.85+.15*fit)*(1.-.11*absf(t))
		var root := .38*size
		var crowded := false
		for prev in taken:
			if p.distance_squared_to(Vector2(prev.x,prev.y))<(root+prev.z)*(root+prev.z):
				crowded = true
				break
		if crowded:
			continue
		var variant := kind
		if not leading:
			var roll := _rng.randf()-.31*slope.length()+.12*lee
			if roll<.32:
				variant = 2
			elif roll<.58:
				variant = 3
			elif roll<.81:
				variant = 1-kind
		var colour := clampf(hue+_rng.randf_range(-.21,.21),.0,1.)
		var fertility := clampf(fit*.68+.19*bank+_rng.randf()*.31,.0,1.)
		var rank := _rng.randf_range(.0,.52) if leading else _rng.randf_range(.29,1.)
		var plant := _root(p,size,aim,variant,fertility,colour,rank)
		if plant:
			bed.append(plant)
			taken.append(Vector3(p.x,p.y,root))
	return bed
