# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small runs of grass on the earth between terraces. The first pass favours
## the banks, the second fills open lawns. All roots use the actual triangle.
const Survey = preload("survey.gd")
const Sward = preload("sward.gd")
const PASSES := 2
var _runs: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _rng := RandomNumberGenerator.new()
var _planted := {}

# face is twice the triangle area, oriented towards the walkable surface.
func candidate(i: int, center: Vector2, face: Vector3) -> void:
	if not Survey.CENTRE.grow(3.).has_point(center):
		return
	if face.y * face.y < .48 * face.length_squared():
		return
	# Spread the first swath across slopes, including the transition to
	# flat soil. Avoid growing down near-vertical breaks in a retaining wall.
	var bank := face.y * face.y < .965 * face.length_squared()
	_runs[0 if bank else 1].append(i)

func sow(faces: PackedVector3Array, land: Survey, tile: int, cells: Dictionary,
		limit: int, cell_limit: int) -> int:
	_rng.seed = tile + 49543
	var planted := 0
	for pass_id in PASSES:
		var ids := _runs[pass_id]
		var quota := limit if pass_id else ceili(.52 * limit)
		for j in range(ids.size() - 1,-1,-1):
			if planted >= quota:
				break
			var pick := _rng.randi_range(0,j)
			var i := ids[pick]
			ids[pick] = ids[j]
			var a := faces[i]
			var u := faces[i+1]-a
			var v := faces[i+2]-a
			var face := v.cross(u)
			var n := face.normalized()
			var tries := mini(12, floori(face.y * (.94 if pass_id == 0 else .31) + _rng.randf()))
			for k in tries:
				if planted >= quota:
					break
				var r := sqrt(_rng.randf())
				var s := _rng.randf() * r
				var foot := a + u*s + v*(r-s)
				var center := Survey.xz(foot)
				var key := Vector2i((center / 1.33).floor())
				if not Survey.CENTRE.has_point(center) or foot.y < -.44 or _planted.has(key):
					continue
				if not land.open(center, .48):
					continue
				var added := _run(land,center,foot,Vector2(s,r-s),u,v,n,cells,quota-planted,cell_limit)
				if added:
					_planted[key] = true
					planted += added
	return planted

func _run(land: Survey, center: Vector2, foot: Vector3, uv: Vector2, u: Vector3, v: Vector3,
		n: Vector3, cells: Dictionary, remaining: int, cell_limit: int) -> int:
	var normal := Survey.xz(n)
	var bearing := normal.angle()+PI*.5 if normal.length_squared()>.009 else .39*sin(center.y*.37)
	var along := Vector2.from_angle(bearing + _rng.randf_range(-.34,.34))
	var cross := along.orthogonal()
	var wet := 1.-smoothstep(-.4,1.8,foot.y)
	var curl := .5+.5*sin(.61*center.y+.43*center.x+.65*cos(center.y*.77))
	var size := .20 + .14*curl + .073*wet + .26*(1.-n.y)
	var count := _rng.randi_range(7,14)
	var out := 0
	var a := Survey.xz(u)
	var b := Survey.xz(v)
	var area := a.cross(b)
	var colour := Sward.tint(center).lerp(Color("4fa877"),.38*wet)
	for step in count:
		if out >= remaining:
			break
		var t := 0. if not step else (step * 2. / count - 1.)
		var delta := along * (t * 1.48) + cross * (.33*sin(2.7*t)+_rng.randf_range(-.28,.28))
		if not step: delta = Vector2.ZERO
		var coords := uv + Vector2(delta.cross(b),a.cross(delta))/area
		if minf(coords.x,coords.y) < 0. or coords.x + coords.y > 1.:
			continue
		var p := center+delta
		var key := Vector2i((p/Sward.CELL).floor())
		if cells.has(key) and cells[key].size()>=cell_limit or not land.open(p,.43):
			continue
		var at := foot + u * (coords.x-uv.x) + v * (coords.y-uv.y)
		if at.y < -.52:
			continue
		var height := size * (1.-.43*absf(t)) * _rng.randf_range(.82,1.14)
		var tint := colour.lerp(Color("edcc66"), .11 * absf(t)+_rng.randf()*.07)
		Sward.sow(cells,at,n,_rng.randf_range(.87,1.21),height,_rng.randf()*TAU,tint)
		out += 1
	return out
