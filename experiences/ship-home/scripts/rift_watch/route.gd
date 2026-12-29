# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Coordinates live on the moving encounter, never in absolute world space.
## Sample a short spoke only after the original clearing has been accepted.
const SEGMENTS := 6
const GAP := 2.35
const MARGIN := 0.39
const HEIGHT := 1.48
const FX = preload("../echo_fx.gd")


static func _clear(r, a: Vector3, b: Vector3, side: Vector3) -> bool:
	for signum in [-1, 1]:
		var off := side * float(signum) * MARGIN
		if not r.spell_path(a + off + Vector3.UP * .42, b + off + Vector3.UP * .42):
			return false
		if not r.spell_path(b + off + Vector3.UP * .15, b + off + Vector3.UP * HEIGHT):
			return false
	return true


static func _safe(r, at: Vector3, dock: Vector3) -> bool:
	if not at.is_finite() or at.distance_to(dock) < 11.:
		return false
	var f = r.ship.flight
	var point: Vector3 = r.position + at
	if f.island_depots.has(r.site) and point.distance_to(f.island_depots[r.site]) < 7.:
		return false
	if f.market and f.Regions.BERTH_CONTACT[r.site] == f.Regions.BAZAAR_CONTACT:
		var v: Vector3 = point - f.BERTHS[r.site]
		var place: Vector2 = Vector2(v.x, v.z) + f.coast.PAD_FROM_CENTER
		for plot: Rect2 in f.coast.MARKET_PLOTS:
			if plot.grow(2.).has_point(place):
				return false
	return true


static func lane(r) -> Array[Vector3]:
	var dock: Vector3 = r.to_local(r.dock_point())
	var points: Array[Vector3] = []
	for end: Vector3 in r.spots:
		if not _safe(r, end, dock):
			continue
		var side := end.cross(Vector3.UP).normalized()
		points.assign([end])
		for j in range(1, SEGMENTS + 1):
			var p: Vector3 = r.floor_at(end.lerp(Vector3.ZERO, float(j) / SEGMENTS))
			var prior: Vector3 = points.back()
			if not _safe(r, p, dock) or absf(prior.y - p.y) > .63 or not _clear(r, prior, p, side):
				break
			points.append(p)
		if points.size() == SEGMENTS + 1 and points.back().length() < .12:
			return points
	return []


static func spot(path: Array[Vector3], fraction: float, index: int, count: int) -> Vector3:
	var gap := GAP / Vector2(path[0].x, path[0].z).length()
	var t := (fraction * (1. - gap * (count - 1)) + index * gap) * SEGMENTS
	var i := clampi(floori(t), 0, SEGMENTS - 1)
	return path[i].lerp(path[i + 1], clampf(t - i, 0., 1.))


static func post(r, at: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = "WatchRadio"
	r.add_child(p)
	p.position = at
	r.fx.part(p, "ring", Vector3.UP * .08, Vector3(.58,.3,.58), FX.ICE)
	r.fx.part(p, "gem", Vector3.UP * .55, Vector3(.32,1.05,.31), FX.CORE)
	r.fx.part(p, "orb", Vector3.UP * 1.04, Vector3(.44,.18,.44), FX.CORE)
	r.fx.part(p, "orb", Vector3.UP * 1.21, Vector3(.17,.32,.17), FX.GOLD)
	for i in 2:
		var d := float(i)
		r.fx.part(p, "ring", Vector3.UP * (1.39 + d * .14), Vector3(.17,.20,.17) * (1. + d * .55), FX.ICE)
	return p


class Scout extends RefCounted:
	var suit := preload("res://addons/avatar/character_vitals.gd").new()
	var body := Node3D.new()
	var pilot := Node3D.new()
	var tone: Color

	func _init(r, index: int, start: Vector3) -> void:
		# No physics body and no membership in Echo.foes. A pressure pod
		# follows the surveyed floor and takes area damage only from echoes.
		tone = FX.ICE if index == 0 else FX.GOLD
		suit.configure(112., 0., 32.)
		r.add_child(body)
		body.position = start
		body.add_child(pilot)
		pilot.position.y = .84
		r.fx.part(pilot, "orb", Vector3.ZERO, Vector3(.53,.72,.48), FX.CORE)
		r.fx.part(pilot, "ring", Vector3.DOWN * .25, Vector3(.29,.5,.29), tone)
		r.fx.part(pilot, "orb", Vector3.UP * .43, Vector3(.62,.54,.57), tone)
		r.fx.part(pilot, "orb", Vector3(0,.44,.13), Vector3(.57,.4,.44), FX.CORE)
		r.fx.part(pilot, "gem", Vector3(0,.12,-.31), Vector3(.41,.59,.33), tone)
		for signum in [-1, 1]:
			var x := float(signum)
			r.fx.part(pilot, "orb", Vector3(x*.10,.45,.33), Vector3(.06,.105,.036), tone)
			r.fx.part(pilot, "orb", Vector3(x*.33,.02,.05), Vector3(.17,.38,.21), tone).rotation.z = x*.35
			r.fx.part(pilot, "gem", Vector3(x*.16,.72,-.02), Vector3(.10,.22,.13), FX.CORE).rotation.z = -x*.4

	func move(r, to: Vector3, index: int) -> void:
		var direction := to - body.position
		body.position = to
		pilot.position.y = .84 + sin(r.clock * 3.2 + index * PI) * .045
		if direction.length_squared() > .000001:
			body.rotation.y = atan2(direction.x, direction.z)
		else:
			r._face(body)

	func dismiss() -> void:
		if is_instance_valid(body):
			body.hide()
			body.queue_free()
