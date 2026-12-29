# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A physical query for the current Atlas island. All positions are local to
## FieldLanding, the prepared berth is (0,0,0), and yaw turns about +Y.
## Querying never moves the ship, alters the terrain or grants a landing.
const Surface := preload("ground/surface.gd")
const Airspace := preload("ground/airspace.gd")
const Footprint := preload("ground/footprint.gd")
const Pad := preload("frontier_pad.gd")
const RISE := 5.35
const STROKE := 1.35
const GATE := Vector2(5.85, 3.85)
const TOE := Vector2(6.95, 2.60)
const SPAWN := Vector2(7.52, 1.95)

var _surface := Surface.new()
var _air := Airspace.new()

func clear() -> void:
	_surface = Surface.new()
	_air = Airspace.new()

func build(terrain: MeshInstance3D, entry: Dictionary) -> bool:
	clear()
	if not is_instance_valid(terrain) or entry.get("kind") != "island":
		return false
	if not entry.get("land") is Dictionary or not entry.get("habitat") is Dictionary:
		return false
	if not entry.land.get("form") is String or not entry.habitat.get("biome") is String:
		return false
	var form: String = entry.land.form
	if form.is_empty() or not _surface.build(terrain, form) \
			or not _air.build(terrain, entry.habitat.biome, _surface.bounds):
		clear()
		return false
	return true

func bounds() -> Rect2:
	return _surface.bounds

func height(xz: Vector2) -> float:
	return _surface.contact(xz).w

## Gravity marker order on both exteriors: fore port, fore starboard,
## aft port, aft starboard. The Wayfarer pair is offset .26 m aft.
static func supports(industrial: bool) -> PackedVector2Array:
	var p := Pad.BISON if industrial else Pad.SAUCER
	return PackedVector2Array([Vector2(-p.x, p.z - p.y), Vector2(p.x, p.z - p.y),
			Vector2(-p.x, p.z + p.y), Vector2(p.x, p.z + p.y)])

static func _point(xz: Vector2, y: float) -> Vector3:
	return Vector3(xz.x, y, xz.y)

static func _normal(p: Vector4) -> Vector3:
	return Vector3(p.x, p.y, p.z)

## A rejected solution still supplies a finite preview and the index of
## a failing support, if known. Only ok authorizes using the walking poses.
func query(xz: Vector2, yaw: float, industrial: bool) -> Dictionary:
	var valid := xz.is_finite() and is_finite(yaw) and bounds().has_area() \
			and bounds().grow(Airspace.REACH).has_point(xz)
	if not xz.is_finite():
		xz = Vector2.ZERO
	if not is_finite(yaw):
		yaw = 0.
	var y := height(xz) if valid else -INF
	var preview := _point(xz, y if is_finite(y) else Surface.Coast.SEA_Y)
	var site := {"ok": false, "reason": "unsupported", "foot": -1, "yaw": yaw,
			"center": preview, "hull": preview + Vector3.UP * RISE,
			"feet": PackedVector3Array(), "normals": PackedVector3Array()}
	var frame := Transform2D(-yaw, xz)
	var shoes := supports(industrial)
	var lo := INF
	var hi := -INF
	var bad := ""
	for i in shoes.size():
		var at := frame * shoes[i]
		var hit := _surface.contact(at) if valid else Surface.MISSING
		site.feet.append(_point(at, hit.w if is_finite(hit.w) else preview.y))
		site.normals.append(_normal(hit))
		lo = minf(lo, hit.w)
		hi = maxf(hi, hit.w)
		if not is_finite(hit.w):
			bad = "unsupported"
			site.foot = i
		elif bad.is_empty() and (hit.w < Footprint.DRY or hit.y < Footprint.MIN_NORMAL_Y):
			bad = "water" if hit.w < Footprint.DRY else "grade"
			site.foot = i
	if valid and Airspace.reserved(xz):
		site.reason = "reserved"
		site.foot = -1
		return site
	if not is_finite(y):
		site.foot = -1
		return site
	if y < Footprint.DRY:
		site.reason = "water"
		if bad != "water":
			site.foot = -1
		return site
	if not bad.is_empty():
		site.reason = bad
		return site
	if hi - lo > STROKE * 2.:
		site.reason = "grade"
		return site
	site.reason = _air.blocked(xz, yaw, industrial)
	if not site.reason.is_empty():
		return site

	var gate := _surface.contact(frame * GATE)
	var toe := _surface.contact(frame * TOE)
	var spawn := _surface.contact(frame * SPAWN)
	var bottom := minf(lo, minf(gate.w, toe.w))
	var top := maxf(hi, maxf(gate.w, toe.w))
	if bottom < Footprint.DRY or spawn.w < Footprint.DRY or top - bottom > STROKE * 2. \
			or minf(gate.y, minf(toe.y, spawn.y)) < Footprint.MIN_NORMAL_Y:
		site.reason = "access"
		return site

	# Choose a level hull within the common stroke of all four legs and
	# the boarding lift. Raise it only as much as the actual relief needs.
	var fit := Footprint.new()
	fit.prepare(shoes, site.feet, site.normals, yaw, _point(GATE, gate.w),
			_point(TOE, toe.w), _normal(gate))
	fit.level = clampf((hi + lo) * .5, top - STROKE, bottom + STROKE)
	site.reason = fit.check(_surface, xz, yaw, industrial, bottom + STROKE)
	if not site.reason.is_empty():
		site.foot = fit.foot
		return site
	site.ok = true
	site.center = _point(xz, fit.level)
	site.hull = site.center + Vector3.UP * RISE
	site.gate = _point(frame * GATE, gate.w)
	site.gate_normal = _normal(gate)
	site.toe = _point(frame * TOE, toe.w)
	site.spawn = _point(frame * SPAWN, spawn.w + .10)
	return site
