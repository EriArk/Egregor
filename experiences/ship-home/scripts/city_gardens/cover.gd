# SPDX-License-Identifier: GPL-3.0-or-later
extends "../region_foliage.gd"
## One worker survey for the whole resident island, using the standard
## RegionStep dependency. Do not run the generic meadow beneath city lawns.
const Survey = preload("survey.gd")
const Green = preload("green.gd")
const Sward = preload("sward.gd")
const Scrub = preload("garrigue.gd")
const Swales = preload("swales.gd")
const EDGE_LIMIT := 4600
const PARK_LIMIT := 4700
const TOWN_LIMIT := 4300
const WILD_LIMIT := 5600
const BANK_LIMIT := 650
const CELL_LIMIT := 890
const BUDGET := EDGE_LIMIT + PARK_LIMIT + TOWN_LIMIT + WILD_LIMIT
const PORTIONS := 12
const WILD_CELL := 32.
const TOWN_RATE := .68
const WILD_RATE := .0052
const FACE_LIMIT := 14
const UP := Vector3.UP
var thicket := Scrub.new()
var drifts := preload("hillside.gd").new()
var _lanes: Array
var _rng := RandomNumberGenerator.new()
var _cells := {}
var _wild := {}
var _stones := {}
var _bank_cells: Array[Array] = []
var _loads := PackedInt32Array()
var _portions: Array[Array] = []
var _field: Node3D
var _ink: ShaderMaterial
var _uv_scale := 0.
var counts := {"edges":0, "park":0, "town":0, "wild":0, "banks":0}

func _init(lanes: Array) -> void:
	_lanes = lanes.duplicate(true)

# Called by RegionFoliage.start with copied values and real terrain triangles.
# No scene tree, GPU data, or shared noise/random state on this thread.
func _plan(origin: Vector3, faces: PackedVector3Array, market: bool, terrain: Array,
		trees: Array, habitat: Dictionary, layout: Dictionary, cut: Rect2) -> void:
	var land := Survey.new(_lanes, layout, cut)
	var shore := Coast.new(true)
	shore.market_district = market
	for tree: Transform3D in trees:
		var p := Survey.xz(tree.origin - origin)
		land.reserve(Rect2(p - Vector2.ONE * .43, Vector2.ONE * .86))
	_rng.seed = habitat.tile_seed + 9017
	banks.rng.seed = habitat.tile_seed + 821
	counts.banks += thicket.margins(land, shore, terrain, banks)
	_margins(land, shore, terrain)
	_rng.seed = habitat.tile_seed + 3071
	_park()
	_rng.seed = habitat.tile_seed + 1501
	_fallow(faces, land, habitat.tile_seed)
	drifts.sow(faces,land,habitat.tile_seed,PORTIONS)
	thicket.plan(land, shore, terrain, trees, origin, habitat.tile_seed)
	_distribute()

func _tuft(p: Vector3, n: Vector3, width: float, size: float, group: String) -> void:
	var wild := group == "wild"
	var cells := _wild if wild else _cells
	var pitch := WILD_CELL if wild else Sward.CELL
	var point := Survey.xz(p)
	var key := Vector2i((point / pitch).floor())
	if cells.has(key) and cells[key].size() >= CELL_LIMIT:
		return
	var dye := Sward.tint(point, wild).lerp(Color("e6dc80"), _rng.randf() * .14)
	Sward.sow(cells, p, n, width, size, _rng.randf() * TAU, dye, pitch)
	counts[group] += 1

# Follow the walking graph itself, including raised ramps. The first sleeve
# grows up beside the support beam. The second breaks into scalloped patches.
func _margins(land: Survey, shore: Coast, terrain: Array) -> void:
	for lane: Dictionary in _lanes:
		var a := Survey.xz(lane.a)
		var b := Survey.xz(lane.b)
		var run := a.distance_to(b)
		if run < 3.6:
			continue
		var along := a.direction_to(b)
		var across := along.orthogonal()
		var count := ceili(run / .36)
		for sign_x: float in [-1., 1.]:
			var turn := _rng.randf() * TAU
			for i in count:
				var t := (i + _rng.randf_range(.16, .84)) / count
				var wave := sin(t * run * .84 + turn)
				for row in (2 if wave > -.32 else 1):
					if counts.edges >= EDGE_LIMIT:
						return
					var gap := .58 + row * .41 + _rng.randf_range(-.041, .047) + .031 * wave
					var p := a.lerp(b, t) + across * (sign_x * (float(lane.width) * .5 + gap))
					p += along * row * .14
					if not land.open(p, .34):
						continue
					var y := shore.shore_height(p, terrain[0], terrain[1], terrain[2])
					if not is_finite(y) or y < -.52:
						continue
					var dx := shore.shore_height(p + Vector2(.21, 0), terrain[0], terrain[1], terrain[2])
					var dz := shore.shore_height(p + Vector2(0, .21), terrain[0], terrain[1], terrain[2])
					if not is_finite(dx) or not is_finite(dz):
						continue
					var n := Vector3(y - dx, .21, y - dz).normalized()
					if n.y < .92:
						continue
					# The soil sits below the stone. A taller edge here lets tips
					# catch the sky without lifting roots off the real triangle.
					var drop := clampf(lerpf(lane.a.y, lane.b.y, t) - y - .10, .0, .25)
					var h := .277 + .47 * drop + wave * .045 + row * .08 + _rng.randf_range(-.048, .055)
					var at := Survey.point(p, y)
					_tuft(at, n, .84, h, "edges")
					if row and i % 11 == 2 and wave > .08:
						_accent(at, n, "rosette", .69, Color("87c464"))

func _park() -> void:
	var area := Green.LOT.grow(-.46)
	var walk := Green.avenue()
	var nx := ceili(area.size.x / .509)
	var nz := ceili(area.size.y / .509)
	for z in nz:
		for x in nx:
			var uv := Vector2((x + _rng.randf_range(.11, .89)) / nx, (z + _rng.randf_range(.11, .89)) / nz)
			var p := area.position + area.size * uv
			if not Green.clear(p, walk, .42):
				continue
			var edge := Green.track(p, 1.28) or Green.bed(p, 1.2) or walk.grow(1.3).has_point(p)
			var h := _rng.randf_range(.13, .21) + (.09 if edge else .0)
			_tuft(Survey.point(p, Green.LEVEL), UP, 1.07, h, "park")
			if counts.park >= PARK_LIMIT:
				return

# Select drifts by projected square metres, not by triangle count. On the
# long wedges near the sea, all members use barycentric coordinates on the
# same face. Neither a vertical cliff nor the underside can sprout a tuft.
func _fallow(faces: PackedVector3Array, land: Survey, tile: int) -> void:
	var sites := PackedInt32Array()
	var strips := Swales.new()
	var fringe := Survey.CENTRE.grow(4.)
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if maxf(a.y, maxf(b.y, c.y)) < -.54:
			continue
		var face := (c - a).cross(b - a)
		if face.y <= .001:
			continue
		var middle := Survey.xz((a + b + c) / 3.)
		var town := fringe.has_point(middle)
		if town:
			strips.candidate(i,middle,face)
		if face.y * face.y < .76 * face.length_squared():
			continue
		var expected := (TOWN_RATE if town else WILD_RATE) * face.y
		var count := mini(FACE_LIMIT, floori(expected + _rng.randf()))
		for j in count:
			sites.append(i)
	# Seed around the entire coast before any limit is reached. The source
	# faces come in bearing order, which must not starve the final headland.
	for j in range(sites.size() - 1, -1, -1):
		var k := _rng.randi_range(0, j)
		var i := sites[k]
		sites[k] = sites[j]
		var a := faces[i]
		var b := faces[i + 1] - a
		var c := faces[i + 2] - a
		var face := c.cross(b)
		var n := face.normalized()
		var r := sqrt(_rng.randf())
		var t := r * _rng.randf()
		var at := a + b * (r - t) + c * t
		var p := Survey.xz(at)
		if at.y < -.54 or not land.open(p, .47):
			continue
		if Survey.CENTRE.has_point(p):
			if counts.town < TOWN_LIMIT / 4. and n.y > .93:
				var wave := .5 + .5 * sin(.42 * p.x + .18 * p.y)
				_tuft(at, n, 1.12, _rng.randf_range(.14, .24) + wave * .06, "town")
		elif counts.wild < WILD_LIMIT:
			# A triangle sampled for the lawn can reach beyond the town.
			# Keep every grass run, but give its accents the open coast rate.
			var chance := 1.
			if fringe.has_point(Survey.xz((a + faces[i + 1] + faces[i + 2]) / 3.)):
				chance = minf(1., WILD_RATE * face.y / minf(FACE_LIMIT, TOWN_RATE * face.y))
			_drift(land, at, n, a, b, c, r - t, t, chance)
		if counts.town >= TOWN_LIMIT / 4. and counts.wild >= WILD_LIMIT:
			break
	counts.town += strips.sow(faces,land,tile,_cells,TOWN_LIMIT-counts.town,CELL_LIMIT)
	_stones.clear()

func _drift(land: Survey, at: Vector3, n: Vector3, a: Vector3, b: Vector3,
		c: Vector3, s: float, t: float, chance: float) -> void:
	var p := Survey.xz(at)
	var heath := sin(p.x * .096 + .82 * sin(p.y * .18)) + .83 * cos(.15 * p.y)
	if heath < -.93:
		return
	var pitch := clampf(.69 + heath * .29, .4, 1.1)
	var n_blades := mini(_rng.randi_range(4, 10), WILD_LIMIT - int(counts.wild))
	for j in n_blades:
		var f := 0. if j == 0 else minf(.69, (j + 1.) * .52 / maxf(1., maxf(b.length(), c.length())))
		var k := sqrt(_rng.randf())
		var m := k * _rng.randf()
		var q := a + b * lerpf(s, k - m, f) + c * lerpf(t, m, f)
		if q.y < -.54 or not land.open(Survey.xz(q), .56):
			continue
		_tuft(q, n, 1.34, pitch * _rng.randf_range(.26, .53), "wild")
	if not land.open(p, 1.35):
		return
	if n.y < .94 or at.y < .05:
		_accent(at - n * .09, n, "stone0", .75, Color("ae9f8b"), chance)
	elif heath > .87:
		_accent(at, n, "spike", .86, Color("f4c96a"), chance)
	elif heath > .02:
		_accent(at, n, "shrub", 1.14, Color("76ad56"), chance)
	else:
		_accent(at, n, "rosette", 1.15, Color("78c49a"), chance)

func _accent(at: Vector3, n: Vector3, kind: String, size: float, colour: Color, chance := 1.) -> void:
	# Always draw size and yaw, even when the bank fills up. Neither the
	# quota nor the separate thinning stream may shift the next grass run.
	var scale_m := Vector3(size, size * .88, size) * _rng.randf_range(.84, 1.07)
	var yaw := _rng.randf() * TAU
	if counts.banks >= BANK_LIMIT or (chance < 1. and banks.rng.randf() >= chance):
		return
	if kind == "stone0":
		var key := Vector2i((Survey.xz(at) / 2.8).floor())
		if _stones.has(key):
			return
		_stones[key] = true
	banks.add(kind, at, scale_m, colour, yaw, n)
	counts.banks += 1

func _distribute() -> void:
	Sward.mix_rows(_cells, _rng)
	Sward.mix_rows(_wild, _rng)
	_loads.resize(PORTIONS)
	for i in PORTIONS:
		_portions.append([])
		_bank_cells.append([])
	# Assign whole banks to uploads too. A single large final flush would
	# introduce a spike after the individual grass uploads had finished.
	var next := 0
	for cell: Vector2i in banks.groups:
		_bank_cells[next].append(cell)
		next = (next + 1) % PORTIONS
	for rows: Array in _cells.values() + _wild.values():
		var slot := 0
		for j in range(1, PORTIONS):
			if _loads[j] < _loads[slot]:
				slot = j
		_portions[slot].append(rows)
		_loads[slot] += rows.size()
	_cells.clear()
	_wild.clear()
	_lanes.clear()

# Called before the worker returns. Only bind here, read the buffers after
# collect(). A pending unload drops the jobs with their resident island.
func stages(shore: Node3D, climate) -> Array[Callable]:
	var steps: Array[Callable] = [_begin.bind(shore, climate)]
	for i in PORTIONS:
		steps.append(_upload.bind(i, shore, climate))
	return steps

func _begin(shore: Node3D, climate) -> void:
	_field = Node3D.new()
	_field.name = "ThresholdLawns"
	shore.add_child(_field)
	_ink = Sward.material(climate.ground)
	if climate.ground and climate.ground.get_shader_parameter("occlusion"):
		_uv_scale = climate.ground.get_shader_parameter("shade_scale")
	climate.sward = _ink
	climate.canopies.append(_ink)

func _upload(slot: int, shore: Node3D, climate) -> void:
	for rows: Array in _portions[slot]:
		Sward.draw(_field, rows, _ink, _uv_scale)
	_portions[slot].clear()
	drifts.upload(shore,slot,_ink,_uv_scale)
	if slot < thicket.families.size():
		thicket.mount(shore,slot)
	if _bank_cells[slot].is_empty():
		return
	var bank := Banks.new()
	bank.rng.seed = banks.rng.seed + slot
	for key: Vector2i in _bank_cells[slot]:
		bank.groups[key] = banks.groups[key]
		banks.groups.erase(key)
	_bank_cells[slot].clear()
	bank.flush(shore, false, climate.understory)
