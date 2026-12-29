# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single-use planting plan. Only the compact instancing buffers remain
## after attachment. All sampling is local to the aquifer, including on
## islands whose surface settlement or landing bearing has changed.
const Cavern = preload("../geodes/cavern.gd")
const Seed = preload("../region_generator.gd")
const ART := "res://assets/frontier/geode_life/"
const BANK := 0
const VINE := 1
const ORE := 2
const SPRING := 3
const WINGS := 4
const SKIM := 5
const SHELF := 6
const PAD := 7
const WATER := ["fen", "reed", "prism"]
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const OPEN := 1.54
var cave: Cavern
var rng := RandomNumberGenerator.new()
var frames: Dictionary[String, Array] = {}
var spores := PackedVector3Array()
var capsules := PackedVector3Array()
var stripe := .0


func _init(room: Cavern) -> void:
	cave = room
	rng.seed = int(Seed.sample(room.key + "/aquifer/garden-v1") * 268435456.)
	stripe = _rand(.0, TAU)
	_seam()
	_source()
	_understorey()
	_water()
	_arch()


func _rand(a: float, b: float) -> float:
	return rng.randf_range(a,b)


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


# Test the closest segment on a bend, not just the nearest sample. Rows
# in all three room types are equidistant along Z and over 1.1 m apart.
func clear_of_trail(p: Vector3, radius: float) -> bool:
	var t := cave.trail
	var row := roundi((t[0].z-p.z)/(t[0].z-t[1].z))
	var q := flat(p)
	var margin := OPEN+radius
	for i in range(maxi(0,row-3),mini(t.size()-1,row+4)):
		var near := Geometry2D.get_closest_point_to_segment(q,flat(t[i]),flat(t[i+1]))
		if q.distance_squared_to(near) < margin*margin:
			return false
	return true


func _plant(id: String, at: Vector3, scale: float, kind: int, basis := Basis.IDENTITY) -> void:
	var cluster := Transform3D(basis.scaled(Vector3.ONE*scale),at)
	if kind != SHELF:
		cluster.basis = cluster.basis.rotated(Y, _rand(-PI,PI))
	var gene := Color(rng.randf(), rng.randf(), rng.randf(), kind*.125)
	frames.get_or_add(id,[]).append([cluster,gene])


func _count(id: String) -> int:
	return frames[id].size() if frames.has(id) else 0


func _free(p: Vector3, stop: float) -> bool:
	var v := flat(p)
	if v.distance_squared_to(flat(cave.mouth)) < 13. or v.distance_squared_to(flat(cave.gate)) < 10.:
		return false
	if v.distance_squared_to(flat(cave.fall)) < 3.69 or v.distance_squared_to(flat(cave.ore)) < 2.88:
		return false
	for q in capsules:
		if v.distance_squared_to(flat(q)) < stop*stop:
			return false
	return true


func _root(p: Vector3, wet: bool) -> Vector3:
	p.y = cave.ground_at(flat(p))
	if not p.is_finite() or not clear_of_trail(p,.565):
		return Vector3.INF
	if wet:
		if p.y > cave.water_y-.076 or flat(p).distance_to(flat(cave.fall)) < 1.89:
			return Vector3.INF
		for offset: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var bed := cave.ground_at(flat(p)+offset*.42)
			if not is_finite(bed) or bed > cave.water_y-.012:
				return Vector3.INF
		p.y = cave.water_y+.009
	elif p.y < cave.water_y+.04 or flat(cave.ore).distance_to(flat(p)) < 1.37:
		return Vector3.INF
	return p


func _insects(p: Vector3, water: bool, size: float) -> void:
	if not clear_of_trail(p,.71) or _count("moth")+_count("skimmer") >= 18:
		return
	_plant("skimmer" if water else "moth",p,size,SKIM if water else WINGS)


func _flower(p: Vector3, wet: bool, size: float) -> void:
	capsules.append(p)
	_plant("lily" if wet else "star",p,size,SPRING if wet else ORE)
	var head := p+Y*size*(.364 if wet else 1.066)
	spores.append(head)
	_insects(head+Y*.41,wet,_rand(.74,.92))


# Two flanking clusters leave a window through to the real quartz fan.
# A bend can put a requested root across the tread or outside the hull.
func _seam() -> void:
	var d := (cave.ore-cave.vein).slide(Y).normalized()
	var along := d.cross(Y)
	for s: float in [-1.,1.]:
		var base := Vector3.INF
		for reach: float in [2.23,2.52,2.86,3.07]:
			for spread: float in [1.37,1.57,1.79]:
				base = _root(cave.vein+d*reach+along*s*spread,false)
				if base.is_finite():
					break
			if base.is_finite():
				break
		if base.is_finite():
			_flower(base,false,_rand(.88,1.))
	if _count("star") < 2:
		_nearest(false)


# Look for a shallow shelf on either side of the falling sheet, in the
# camera foreground from the dry station. Pads float at the water table.
func _source() -> void:
	var d := (cave.fall-cave.spring).slide(Y).normalized()
	var along := d.cross(Y)
	for s: float in [-1.,1.]:
		for j in 2:
			var base := Vector3.INF
			# Narrow rifts can put the impact less than five metres from
			# the pilot. Search sideways before going behind the waterfall.
			for reach: float in [3.22,3.46,3.81,4.23,4.74]:
				for skew: float in [1.04,1.36,1.71,2.12]:
					var p := cave.spring+d*(reach+j*1.09)+along*s*(skew+j*.75)
					base = _root(p,true)
					if base.is_finite() and _free(base,1.066):
						break
					base = Vector3.INF
				if base.is_finite():
					break
			if base.is_finite():
				_flower(base,true,_rand(.85,1.12) if j==0 else _rand(.59,.81))
	if _count("lily") < 2:
		_nearest(true)


func _nearest(wet: bool) -> void:
	var id := "lily" if wet else "star"
	var station := cave.spring if wet else cave.ore
	var candidates := cave.shallows if wet else cave.banks
	while _count(id) < 2:
		var best := INF
		var selected := Vector3.INF
		for p in candidates:
			var d := p.distance_squared_to(station)
			if d >= best or not _free(p,.98):
				continue
			var base := _root(p,wet)
			if base.is_finite():
				selected = base
				best = d
		if not selected.is_finite():
			break
		_flower(selected,wet,.88)


# A local shuffle avoids concentrating every plant in the first chamber.
func _shuffle(points: PackedVector3Array) -> PackedVector3Array:
	var copy := points.duplicate()
	for i in range(copy.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var tmp := copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	return copy


func _understorey() -> void:
	var species := cave.biome
	var bloom := 32 if species in ["fen","reed","prism"] else 28
	var order := _shuffle(cave.banks)
	# Prioritise the processional side of a wide pool, leaving some open
	# banks in each hall. The second pass populates the far side.
	for pass_id in 2:
		for p in order:
			if _count(species)>=bloom and _count("fern")>=20:
				return
			if (pass_id==0) != (not clear_of_trail(p,2.49)) or not _free(p,1.07):
				continue
			var native := _count(species)<bloom and (_count("fern")>=20 or rng.randf()<.68)
			var scale := _rand(.68,1.) if native else _rand(.56,1.11)
			if not clear_of_trail(p,.566):
				continue
			_plant(species if native else "fern",p,scale,BANK)
			if native:
				var tip := p+Y*scale*1.14
				if rng.randf()<.62:
					spores.append(tip)
				if rng.randf()<.42:
					_insects(tip+Y*.32,false,_rand(.54,.87))


func _water() -> void:
	for p in _shuffle(cave.shallows):
		if _count("floats")>=14:
			break
		if not _free(p,1.04):
			continue
		var root := _root(p,true)
		if not root.is_finite():
			continue
		_plant("floats",root,_rand(.62,1.),PAD)
		if rng.randf()<(.67 if cave.biome in WATER else .42):
			_insects(root+Y*_rand(.26,.49),true,_rand(.62,.92))


func _arch() -> void:
	var start := rng.randi_range(0,maxi(0,cave.walls.size()-1))
	for j in cave.walls.size():
		var frame := cave.walls[(start+j)%cave.walls.size()]
		if _count("shelves")>=7:
			break
		if _free(frame.origin,.96) and clear_of_trail(frame.origin,.69):
			_plant("shelves",frame.origin,_rand(.66,1.),SHELF,frame.basis)
	for p in _shuffle(cave.ceiling):
		if _count("pendant")>=19:
			break
		if p.distance_squared_to(cave.mouth)<22. or flat(p).distance_to(flat(cave.fall))<2.6:
			continue
		if flat(p).distance_to(flat(cave.lip))<1.94:
			continue
		var size := _rand(.63,1.)
		var ground := cave.ground_at(flat(p))
		if not is_finite(ground) or p.y-size*2.26<ground+3.14:
			continue
		_plant("pendant",p,size,VINE)
		spores.append(p-Y*(1.97*size))


func mount(parent: Node3D, material: ShaderMaterial) -> void:
	for id in frames:
		var batch := MultiMesh.new()
		batch.mesh = load(ART+id+".res")
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.instance_count = frames[id].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,frames[id][i][0])
			batch.set_instance_custom_data(i,frames[id][i][1])
		var draw := MultiMeshInstance3D.new()
		draw.name = id.to_pascal_case()
		draw.multimesh = batch
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.extra_cull_margin = .92 if id in ["moth","skimmer"] else .41
		draw.material_override = material
		parent.add_child(draw)
