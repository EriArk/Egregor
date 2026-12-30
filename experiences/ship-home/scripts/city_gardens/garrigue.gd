# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The shade under a tree and a strip of wind-swept, open gorse read as
## different plant communities at street, tram and approach distances.
const Survey = preload("survey.gd")
const Quay = preload("../city_quay/survey.gd")
const Coast = preload("../island_coast.gd")
const Banks = preload("../shore_ecology.gd")
const Leaf = preload("botany_mesh.gd")
const K = Leaf.K
const Lod = preload("../scenery_lod.gd")
const BUDGET := [225,315]
const STAND_LIMIT := 11 # At most five shrubs and two stones each, within the island budgets.
const SHADE := 0
const SUN := 1
const STONE := 2
const Y := Vector3.UP
var families: Array[Array] = [[],[]]
var stands := PackedVector2Array()
var _rng := RandomNumberGenerator.new()
var _spacing := {}

# Called by the foliage worker. Orient roots to the precise triangle surface,
# even near mountain seams. A local grid limits overdraw in adjoining stands.
func _seat(land: Survey, coast: Coast, terrain: Array, p: Vector2, kind: int,
		spread: float, bearing: float, bank: Banks = null) -> bool:
	if kind != STONE and families[kind].size() >= BUDGET[kind]:
		return false
	var key := Vector2i((p / 1.44).floor())
	if _spacing.has(key) or not land.open(p, 1.55):
		return false
	if spread > .93:
		for axis: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			if not land.open(p + axis * .96, 1.42):
				return false
	var level := coast.shore_height(p, terrain[0], terrain[1], terrain[2])
	var minimum := -.52 if bank else (.7 if kind == SUN else -.1)
	if not is_finite(level) or level < minimum:
		return false
	var right := coast.shore_height(p + Vector2(.48,0),terrain[0],terrain[1],terrain[2])
	var fore := coast.shore_height(p + Vector2(0,.48),terrain[0],terrain[1],terrain[2])
	if not is_finite(right) or not is_finite(fore):
		return false
	var normal := Vector3(level - right, .48, level - fore).normalized()
	if normal.y < .74:
		return false
	var at := Survey.point(p,level) - normal * .076
	_spacing[key] = true
	if kind == STONE:
		bank.add("stone0", at, Vector3(1.24,.61,.86) * spread, Color("a79e90"), bearing, normal)
		return true
	var frame := Basis(Quaternion(Y,normal)) * Basis(Y,bearing)
	var height := clampf(.86 * spread + _rng.randf_range(-.15,.2),.48,1.21)
	var size := Vector3(1.45 * spread, height, spread * _rng.randf_range(.88,1.26))
	families[kind].append(Transform3D(frame * Basis.from_scale(size),at))
	return true

func _room(p: Vector2) -> bool:
	for anchor: Vector2 in stands:
		if anchor.distance_squared_to(p) < 5.5 * 5.5:
			return false
	return true

# Follow the dry shoulder of the flight corridor down to the mouth of
# the inlet. Its opposite bank already has the quay's planted promenade.
func margins(land: Survey, coast: Coast, terrain: Array, bank: Banks,
		bounds: Rect2 = Rect2()) -> int:
	var inlet := Survey.APRON.intersection(Quay.LOT)
	var plots := [inlet, Survey.Site.SERVICE_AREA]
	for district: Array in Survey.District.LOTS.values():
		plots.append(district[0])
	var stones := 0
	for plot: Rect2 in plots:
		for outward: Vector2 in [Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT, Vector2.UP]:
			var tidal := plot == inlet and outward == Vector2.LEFT
			var area := Survey.CENTRE.merge(Quay.LOT) if tidal else Survey.CENTRE
			if bounds.has_area():
				area = area.intersection(bounds)
			var along := outward.orthogonal().abs()
			var start := plot.get_center() + (outward - along) * plot.size * .5
			var pitch := 10. if tidal else 12.
			var length := along.dot(plot.size)
			for i in floori(length / pitch):
				var phase := start.dot(Vector2(.77,.41)) + i * Leaf.GOLDEN
				var run := 9.45 + 1.3 * cos(phase) if tidal else 6.5 + 3.15 * sin(phase)
				# A short frontage has only one pocket, between the crossings.
				if length < 2. * pitch:
					run = length * (.55 + .08 * sin(phase))
				var inset := 4.2 + 1.6 * sin(phase) if tidal else 3.3 + 1.16 * cos(phase)
				var p := start + along * (run + i * pitch) + outward * inset
				if not area.has_point(p) or not _room(p):
					continue
				# Omitting a distant plot in the replay must not resize its neighbours.
				_rng.seed = hash(p)
				var yaw := -along.angle() + .46 * sin(phase)
				var spread := 1.14 + .14 * cos(phase * 1.53) if tidal else .91
				if not _seat(land,coast,terrain,p,SHADE,spread,yaw,bank):
					continue
				stands.append(p)
				var bend := .47 * sin(phase * 1.7) if tidal else 0.
				var sweep := along.rotated(bend) * (2.04 if tidal else 1.54)
				var across := outward.rotated(bend) * (1.24 if tidal else .91)
				for j in range(1,7):
					var a := phase + j * Leaf.GOLDEN
					var q := p + (sweep * cos(a) + across * sin(a)) * sqrt(float(j))
					if not area.has_point(q):
						continue
					var kind := STONE if j == 2 or j == 6 else (SUN if j > 3 else SHADE)
					var size := .89 - .07 * j
					if tidal and kind != STONE:
						size *= 1.21 + .12 * sin(a)
					var planted := _seat(land,coast,terrain,q,kind,size,yaw + .7 * sin(a),bank)
					if planted and kind == STONE:
						stones += 1
				if stands.size() == STAND_LIMIT:
					return stones
	return stones

func plan(land: Survey, coast: Coast, terrain: Array, trees: Array, origin: Vector3, tile: int) -> void:
	_rng.seed = tile + 33917
	# Clusters skirt the outside of the tree crown. Never put a high
	# understory beneath the trunk or wall in the accessible park.
	for tree: Transform3D in trees:
		var root := Survey.xz(tree.origin - origin)
		var arc := .3 + sin(root.y * .051 - root.x * .039) + _rng.randf_range(-2.,2.)
		for i in _rng.randi_range(2,5):
			var bearing := arc + i * .524
			var p := root + Vector2.from_angle(bearing) * _rng.randf_range(2.9,5.45)
			_seat(land,coast,terrain,p,SHADE,_rng.randf_range(.61,1.36),-bearing + PI * .5)
	_rng.seed = tile + 7903
	# Wind shapes trailing bands along the hill. The smaller last flush
	# branches off the main line instead of matching its spacing.
	for i in 182:
		if families[SUN].size() >= BUDGET[SUN]:
			break
		var p := Vector2.from_angle(i * Leaf.GOLDEN) * _rng.randf_range(62.,terrain[0] * .93) * Vector2(1.,.9)
		var u := p.normalized().orthogonal().rotated(.5 * sin(.041 * p.y + .037 * p.x))
		var v := u.orthogonal()
		var n := _rng.randi_range(5,10)
		var wide := _rng.randf_range(.86,1.45)
		for j in n:
			var t := float(j) / (n - 1)
			var q := p + u * j * _rng.randf_range(1.46,1.92)
			q += v * (_rng.randf_range(-1.12,.94) + 3.6 * (t * t - .35))
			var size := wide * (.49 + .51 * sin(t * PI))
			_seat(land,coast,terrain,q,SUN,size,-u.angle() + _rng.randf_range(-.6,.62))
			if j % 3 == 1:
				_seat(land,coast,terrain,q - v * 2.,SUN,size * .81,-u.angle() + .8)
	_spacing.clear()

# Two outlined masses survive the far cut. A third lobe and individual
# leaf fans step in close to the camera. Each bed shares the baked pair.
static func _prototype(kind: int, near: bool) -> ArrayMesh:
	var k := K.new("thicket",Transform3D.IDENTITY,0,["466844","719449","384620","798441",.07])
	var leaf := Leaf.new(k)
	var wet := kind == SHADE
	var deep := Color("164e49") if wet else Color("385037")
	var mid := Color("46834f") if wet else Color("719342")
	var rim := Color("9fcf76") if wet else Color("c8c75d")
	for j in (3 if near else 2):
		var axis := Leaf.direction([.38,3.32,-1.28][j] + (.11 if wet else .0))
		var foot: Vector3 = axis * [.4,.52,.46][j]
		var at: Vector3 = foot + Y * ([.43,.26,.18][j] + (.12 if wet else .0))
		var scale_m := Vector3([.86,.71,.61][j],[.58,.43,.38][j],[.89,.7,.47][j])
		var dye := mid.lerp(rim,[.42,.06,.52][j])
		var points := leaf.spray(at,axis,scale_m,deep,dye,j * 1.85 + kind,6 if near else 4,-.24)
		if near:
			for i in [0,2,4]:
				var shoulder := points[i].lerp(at + Y * scale_m.y, .51 if i else .33)
				var tip: Vector3 = (points[i] - at).normalized()
				var out: Vector3 = tip * (.42 if wet else .3) + Y * (.17 if wet else .26)
				leaf.blade(shoulder,out,.115 if wet else .064,.085,mid,rim)
				if i == 0:
					leaf.blade(shoulder,out.rotated(Y,.85) * .77,.072,.08,mid,rim)
	var mesh := k.sheet.mesh()
	mesh.surface_set_material(0,K.Finish.shared())
	k.root.free()
	return mesh

func mount(parent: Node3D, kind: int) -> void:
	if families[kind].is_empty():
		return
	var group := Node3D.new()
	group.name = "WoodlandEdge" if kind == SHADE else "Windbreak"
	parent.add_child(group)
	var models := [_prototype(kind,true),_prototype(kind,false)]
	Lod.grove(group,models,families[kind],[108.,516.],104.)
