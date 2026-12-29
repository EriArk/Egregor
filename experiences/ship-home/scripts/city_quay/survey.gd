# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sound the triangles of this visit's harbour. The rendered polar facets
## cut through the analytical inlet at an angle, especially at its mouth.
const Coast = preload("../island_coast.gd")
const Site = preload("../nearshore/site.gd")
const Plan = preload("../nearshore/plan.gd")
const SEA := Coast.SEA_Y
const LOT := Rect2(-52, 41, 58, 68)
const APRON := Rect2(-48, 45, 30, 64)
const CHANNEL := Rect2(-42, 56, 26, 53)
const KEEL := AABB(Vector3(-36.7, .002, 38.98), Vector3(13.4, 21., 42.))
const LIFT := AABB(Vector3(-18.46, -.5, 53.48), Vector3(9., 134., 10.2))
const DRY := Rect2(-19., 42.85, 15., 10.3)
const PIER := Rect2(-13.87, 55.57, 3.74, 2.86)
const TRAM := Rect2(-2.65, 75.35, 9.3, 9.3)
const LOW := -.024
var coast := Coast.new(true)
var roads: Array[Rect2] = []
var other: Array[Rect2] = []
var _lines := {}
var launch_edge := PackedVector2Array()


func _init(trail: Plan, layout: Dictionary) -> void:
	# gardens() contains the blanket lawn exclusion for the entire port.
	# Respect the actual streets inside it, plus any additional owner lots.
	var masks := trail.gardens()
	for area: Rect2 in layout.get("waterfront", []):
		if area.intersects(LOT) and not masks.has(area):
			other.append(area)
	for lane: Dictionary in trail.lanes:
		var a := xz(lane.a)
		var b := xz(lane.b)
		if a.y == Site.WALK_IN.z and b.x == Site.CORNERS.launch.x and b.y < a.y:
			var dir := a.direction_to(b)
			var lip := Vector2(-dir.y, dir.x) * (float(lane.width) * .5)
			launch_edge = PackedVector2Array([a + lip, b + lip])
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(Plan.curb(lane.width) + .07)
		if box.intersects(LOT):
			roads.append(box)
	roads.append(DRY.grow(.13))
	roads.append(PIER.grow(.13))
	roads.append(Rect2(-55.5, 35.5, 16.3, 13.))
	roads.append(TRAM)


static func xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


static func at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func rect(bounds: AABB) -> Rect2:
	return Rect2(xz(bounds.position), xz(bounds.size))


func height(p: Vector2) -> float:
	return coast.shore_height(p, Site.RADIUS, Site.ANGLE, "ridge")


func open(area: Rect2) -> bool:
	if not LOT.encloses(area):
		return false
	for box: Rect2 in other:
		if box.intersects(area):
			return false
	return true


func planted(p: Vector2, r: float) -> bool:
	var bed := Rect2(p, Vector2.ZERO).grow(r)
	if not open(bed):
		return false
	for zone: Rect2 in roads:
		if zone.intersects(bed):
			return false
	return true


# Clearance for pieces whose tops need flight registration. Use the
# same swept approach as the flight solver, not just the parked keel.
static func raised(area: Rect2) -> bool:
	return not (area.intersects(APRON) or area.intersects(CHANNEL) or
			area.intersects(rect(LIFT)) or area.intersects(rect(KEEL).grow(3.1)))


# Probe from the dry side. Before the two pens join a single midpoint
# search across the basin can find the ship channel instead of Alder.
func water(z: float, east := true) -> float:
	var key := roundi(1000. * (z if east else -z))
	if _lines.has(key):
		return _lines[key]
	var dry := -6. if east else -47.
	var step := -1.24 if east else 1.24
	var wet := dry
	for i in 16:
		wet = dry + step
		var y := height(Vector2(wet, z))
		if not is_finite(y):
			break
		if y <= SEA:
			for j in 6:
				var x := (dry + wet) * .5
				if height(Vector2(x, z)) > SEA:
					dry = x
				else:
					wet = x
			_lines[key] = (dry + wet) * .5
			return _lines[key]
		dry = wet
	_lines[key] = INF
	return INF
