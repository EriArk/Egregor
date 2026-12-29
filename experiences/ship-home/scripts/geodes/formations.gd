# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bed-attached silhouettes. All large projections share the shell's actual
## collision faces. No bodies are added for gravel, paint or droplets.
const Shell = preload("shell.gd")
const Cut = Shell.Cut
const Surface = Shell.Surface
const TALUS := [Vector2(0., .92), Vector2(.62, 1.), Vector2(.94, .72), Vector2(1., .49)]
const PIPE := [Vector2(0., 1.), Vector2(.21, .93), Vector2(.91, .79), Vector2(1., .72)]
const DRIP := [Vector2(0., 1.), Vector2(.36, .6), Vector2(1., .04)]
const CHIP := [Vector2(0., 1.), Vector2(.78, .89), Vector2(1., .43)]
const TABLE := [Vector2(0., 1.), Vector2(.48, .72), Vector2(.76, .86), Vector2(.84, 1.), Vector2(1., .78)]
const FIN := [Vector2(0., 1.), Vector2(.63, .79), Vector2(.81, .61), Vector2(1., .07)]
const QUARTZ := [Vector2(0., .83), Vector2(.22, 1.), Vector2(.79, .89), Vector2(1., .06)]
const COLUMN := [Vector2(0., 1.33), Vector2(.18, .83), Vector2(.5, .62), Vector2(.7, .72),
		Vector2(.84, 1.), Vector2(1., 2.05)]
var footings := PackedVector3Array()
var banks := PackedVector3Array()
var shallows := PackedVector3Array()
var ceiling := PackedVector3Array()
var walls: Array[Transform3D] = []
var _shell: Shell
var _mesh: Surface
var _cut: Cut
var _rng := RandomNumberGenerator.new()
var _roots := PackedVector3Array()
var _templates: Dictionary[Vector3i, Surface] = {}


func _init(shell: Shell) -> void:
	_shell = shell
	_cut = shell.cut
	_mesh = shell.stone
	_rng.seed = int(_cut.sample("crust") * 268435456.)
	_seam()
	_piers()
	_skirts()
	_teeth()
	_gravel()
	_sockets()


func _rand(low: float, high: float) -> float:
	return _rng.randf_range(low, high)


## Reuse the fluted sections within a visit. A single indexed batch is
## cheaper to render than hundreds of nodes, and the same transform puts
## each physical face exactly where it is painted.
func _spire(base: Vector3, axis: Vector3, size: Vector2, profile: Array, n: int,
		contact: bool, gem := false) -> void:
	var frame := Basis(Vector3.UP, _rand(0., TAU)).scaled(Vector3(size.x, 1., size.y))
	frame.y = axis
	var transform := Transform3D(frame, base)
	var id := Vector3i(hash(profile), n, _rng.randi_range(0, 2))
	if not _templates.has(id):
		_templates[id] = _section(profile, n, gem)
	var model := _templates[id]
	var first := _mesh.points.size()
	_mesh.points.append_array(transform * model.points)
	_mesh.tags.append_array(model.tags)
	_mesh.wash.append_array(model.wash)
	for index in model.indices:
		_mesh.indices.append(first + index)
	if contact:
		_mesh.solid.append_array(transform * model.solid)


func _section(profile: Array, n: int, gem: bool) -> Surface:
	var model := Surface.new()
	var facets := PackedVector3Array()
	var tint := _rand(-.13, .16)
	var variation := .027 if gem else .095
	for j in n:
		var angle := TAU * j / n
		var radius := 1. + _rand(-variation, variation)
		facets.append(Vector3(cos(angle), 0., sin(angle)) * radius)
	for ring: Vector2 in profile:
		var section := model.points.size()
		for v in facets:
			var rise := ring.x
			if rise > 0.:
				rise += _rand(-variation, variation) * .32
			var p := Vector3.UP * rise + v * ring.y * _rand(1. - variation, 1. + variation)
			var ao := .51 + .49 * smoothstep(0., .45, rise)
			var tag := Vector2(Shell.GEM, ring.x) if gem else Vector2(Shell.STONE, tint)
			model.vertex(p, tag, Vector2(ao, 0.))
		if section > 0:
			model.join(section - n, section, n, true)
	var cap := model.points.size() - n
	for k in range(1, n - 1):
		model.triangle(cap, cap + k, cap + k + 1, true)
	return model


func _seam() -> void:
	var anchor := _shell.ore
	var inward := _shell.inward
	var along := inward.cross(Vector3.UP)
	_roots.append(Vector3(anchor.x, 1.52, anchor.z))
	_spire(anchor - inward * .44 - Vector3.UP * 1.45, Vector3.UP * 3.23 - inward * .35,
			Vector2(1.14, 1.63), TALUS, 8, true)
	# The exposed vein is a single fan, brightest on the face looking at
	# the field station. The smaller terminations grow out of its foot.
	for i in range(-3, 4):
		var h := 3.67 - absf(i * .72) + _rand(-.24, .18)
		var base := anchor + along * (.24 * i) - Vector3.UP * .7 + inward * _rand(.17, .41)
		var axis := Vector3.UP * h + along * (.21 * i) + inward * _rand(.06, .36)
		_spire(base, axis, Vector2(.34, .39), QUARTZ, 6, true, true)
	for i in range(-3, 4):
		var base := anchor + along * (.25 * i) - Vector3.UP * .32 + inward * .75
		_spire(base, Vector3.UP * _rand(.59, 1.37) + along * (i * .103) + inward * .28,
				Vector2(.21, .23), QUARTZ, 5, false, true)


func _piers() -> void:
	var s := _cut.side
	var targets: Array[Vector2]
	match _cut.layout:
		"lagoon": targets = [Vector2(10., .69 * s), Vector2(22., .35 * s), Vector2(26., .65 * s)]
		"rift": targets = [Vector2(9., .64 * s), Vector2(21., -.77 * s)]
		"vault": targets = [Vector2(11., -.64 * s), Vector2(18., .69 * s), Vector2(25., .52 * s)]
	for target in targets:
		var row := int(target.x)
		var goal := _cut.nave[row] + Vector3.RIGHT * _cut.width[row] * target.y
		var best := 25.
		var top := Vector3.INF
		for p in _shell.ceiling:
			var d := Vector2(p.x - goal.x, p.z - goal.z).length_squared()
			if d >= best or not _clear(p, 3.92):
				continue
			best = d
			top = p
		if top == Vector3.INF:
			continue
		var foot := Vector3(top.x, _cut.ground(Vector2(top.x, top.z)), top.z)
		var r := minf(_rand(1.34, 2.17), (top.y - foot.y) * .19)
		_roots.append(Vector3(foot.x, r * 1.44, foot.z))
		if foot.y < .36:
			footings.append(Vector3(foot.x, r, foot.z))
		var base := foot - Vector3.UP * 1.89
		var axis := top - base + Vector3.UP * 2.
		_spire(base, axis, Vector2(r, r * .94), COLUMN, 9, true)
		for i in 4:
			var offset := Vector3(cos(i * 1.57), 0., sin(i * 1.57)) * r * .77
			var rise := axis * _rand(.33, .81)
			_spire(base + offset, rise - offset * .44, Vector2(.43, .48) * r, FIN, 5, false)


func _skirts() -> void:
	var profile := TALUS
	match _cut.biome:
		"ember": profile = PIPE
		"prism": profile = FIN
		"fen", "reed": profile = DRIP
		"steppe": profile = TABLE
	for i in range(2, Cut.ROWS - 1, 2):
		for hand: float in [-1., 1.]:
			if _rng.randf() < .22:
				continue
			var run := (_cut.nave[i].x - _cut.tread[i].x) * hand + _cut.width[i]
			var d := run - _rand(.24, 1.13)
			var p := _cut.floor_point(i, hand * d)
			var radius := minf((_gap(p) - 1.51) * .81, _rand(1.05, 2.17))
			if radius < .56 or not _clear(p, radius + .95):
				continue
			var h := _rand(.68, 2.26)
			if profile == PIPE or profile == FIN:
				h *= 2.63
			if profile == TABLE or profile == DRIP:
				h *= 1.74
			var base := p - Vector3.UP * 1.61
			var axis := Vector3(hand * _rand(-.27, .47), h + 1.61, _rand(-.34, .34))
			_spire(base, axis, Vector2(radius, radius * .98), profile, 7, true)
			_roots.append(Vector3(p.x, radius, p.z))
			if profile == PIPE or profile == DRIP or profile == FIN:
				for k: float in [-1., 1.]:
					var lower := base + Vector3(-.52 * hand, 0., .76 * k) * radius
					var satellite := minf(radius, (_gap(lower) - 1.56) / .83)
					if satellite > .46:
						_spire(lower, axis * _rand(.62, 1.15), Vector2(.68, .58) * satellite, profile, 5, true)


func _gap(p: Vector3) -> float:
	# Use actual segment distance near a curve. A thin walkable centre
	# line is insufficient for a capsule and an over-shoulder camera.
	var row := roundi(_cut.row(p.z))
	var gap := INF
	var a := Vector2(p.x, p.z)
	for i in range(maxi(row - 4, 0), mini(row + 4, Cut.ROWS)):
		var b := _cut.tread[i]
		var c := _cut.tread[i + 1]
		var nearest := Geometry2D.get_closest_point_to_segment(a, Vector2(b.x, b.z), Vector2(c.x, c.z))
		gap = minf(gap, a.distance_squared_to(nearest))
	return sqrt(gap)


func _clear(p: Vector3, radius: float) -> bool:
	if _gap(p) < radius:
		return false
	var a := Vector2(p.x, p.z)
	for root in _roots:
		if a.distance_to(Vector2(root.x, root.z)) < root.y + radius * .31:
			return false
	return a.distance_to(Vector2(_shell.fall.x, _shell.fall.z)) > radius + 1.15


func _teeth() -> void:
	for p in _shell.ceiling:
		var gap := p.y - _cut.ground(Vector2(p.x, p.z))
		if gap < 5.32:
			continue
		if _rng.randf() < .55:
			ceiling.append(p)
			continue
		var depth := minf(_rand(1.22, 4.68), gap * .39)
		var width := _rand(.34, .93)
		_spire(p + Vector3.UP * .86, Vector3(.05, -depth - .86, .08), Vector2(width, width),
				DRIP, 5, true)
		for k: float in [-1., 1.]:
			var base := p + Vector3(width * k * .53, .82, .16)
			_spire(base, Vector3(.05, -depth * _rand(.36, .84) - .82, .08),
					Vector2(.35, .38) * width, DRIP, 4, false)


func _gravel() -> void:
	for i in 91:
		var j := _rng.randi_range(2, Cut.ROWS - 2)
		var s := 1. if _rng.randf() < .5 else -1.
		var span := (_cut.nave[j].x - _cut.tread[j].x) * s + _cut.width[j]
		var d := _rand(1.35, span - .51)
		var root := _cut.floor_point(j, d * s)
		var size := _rand(.067, .32) * minf(1., d * .31)
		var base := root - Vector3.UP * size * .75
		_spire(base, Vector3.UP * size * 1.31, Vector2(size * 1.43, size), CHIP, 5, false)


func _sockets() -> void:
	for frame in _shell.wall_sockets:
		if _clear(frame.origin, 1.83):
			walls.append(frame)
	for i in range(3, Cut.ROWS - 1):
		for s: float in [-1., 1.]:
			var span := _cut.width[i] + s * (_cut.nave[i].x - _cut.tread[i].x)
			var d := _rand(2.24, 3.46)
			while d < span - 1.14:
				var p := _cut.floor_point(i, s * d)
				if _clear(p, 2.13):
					if p.y < .09:
						shallows.append(p)
					else:
						banks.append(p)
				d += _rand(1.47, 2.54)
