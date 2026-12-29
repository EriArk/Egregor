# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Integration surface for the resident shore, district architects, and
## pre-registration of the existing wild orchard trunks. All inputs local.
const Survey = preload("survey.gd")
const Green = preload("green.gd")
const Sward = preload("sward.gd")
const Planting = preload("plantings.gd")
const TidalPark = preload("tidal_park.gd")
const Site = Survey.Site
const UP := Vector3.UP
const COURTS := [
	["fan", 6.68], ["cascade", 6.36], ["bloom", 3.72],
	["bloom", 3.42], ["fan", 5.75], ["fan", 5.32]]
const MAX_SWEEPS := 26
const EDGES := ["clinic", "reception", "academy", "cafe", "lab", "council", "smith", "archive"]

static func trees(surface, center: Vector3, terrain: Array, layout: Dictionary,
		cut: Rect2) -> Array[Transform3D]:
	return Survey.woodland(surface, center, terrain, layout, cut)

static func lawn(parent: Node3D, area: Rect2, level: float) -> Node3D:
	return Sward.planters(parent, [area], level)

# The campus supplies the finished soil, kerbs and airspace. Seal every
# tree before adding soft underplanting, never one box across the court.
static func campus(parent: Node3D, layer: int, areas: Array, level: float) -> Dictionary:
	var plot := Planting.new(layer, "AcademyGardens")
	for i in mini(areas.size(), COURTS.size()):
		var area: Rect2 = areas[i]
		var p := area.get_center()
		var height := minf(COURTS[i][1], minf(area.size.x, area.size.y) * .96)
		plot.tree(Survey.point(p, level), height, COURTS[i][0], i * 2.38)
		if i == 5 and area.size.x >= 12.:
			for sign_x: float in [-1., 1.]:
				var q := p + Vector2(4.01, 1.07) * sign_x
				plot.tree(Survey.point(q, level), 4.91 + .46 * sign_x, "spire", sign_x)
	for i in areas.size():
		var area: Rect2 = areas[i]
		for j in 3:
			var d := Vector2.from_angle(i * 2.13 + j * 1.12)
			var p := area.get_center() + d * (area.size * .5 - Vector2.ONE * 1.02)
			var colour := Color("65d5cc") if i % 2 == 0 else Color("ffcb60")
			plot.drift(Survey.point(p, level), i * .26 + j, colour, .71 + .073 * j)
	Sward.planters(plot.k.root, areas, level, true)
	return plot.publish(parent)

func mount(parent: Node3D, layer: int, plan, layout: Dictionary) -> Dictionary:
	var result := {}
	var hulls: Array[AABB] = []
	for phase: Callable in assembly(parent, layer, plan, layout, hulls, result):
		phase.call()
	return result

# Feed these steps to Grounds.assembly in order, before register_site.
# Only an empty, parent-owned root is allocated up front. If a visit ends
# mid-build the root goes with the island and the queue releases the pen.
static func assembly(parent: Node3D, layer: int, plan, layout: Dictionary,
		hulls: Array[AABB], report: Dictionary = {}) -> Array[Callable]:
	var park := TidalPark.new(layer)
	parent.add_child(park.k.root)
	var work: Array[Callable] = []
	for first in range(0, Green.SPECIMENS.size(), 4):
		work.append(park.crowns.bind(first, 4))
	work.append(park.beds)
	work.append(park.drifts)
	work.append(park.pavement)
	work.append(func() -> void:
		report.merge(park.publish(parent), true)
		hulls.append_array(park.k.hulls))
	work.append(func() -> void:
		# Read reservations here, after the orchard and site works finish.
		var survey := Survey.new(plan.lanes, layout, Rect2())
		var fringes := _borders(park.k.root, layer, survey, plan.lanes)
		report["borders"] = fringes.plants
		report["triangles"] += fringes.triangles)
	return work

# Short, recognisable flower sweeps pick up the colours of the neighbouring
# service and the existing orchard. Each individual root follows the surface.
# Give the walk from the portal and three public forecourts first choice.
# Preserve route order within each tier so ties never reshuffle the beds.
static func _priority_lanes(lanes: Array) -> Array:
	var squares := []
	var inclines := []
	var alleys := []
	for lane: Dictionary in lanes:
		var start: String = lane.get("room_a", "")
		if start in ["low", "fountain", "promenade", "clinic", "steps", "bell", "academy", "cafe", "table"]:
			squares.append(lane)
		elif not is_equal_approx(lane.a.y, lane.b.y):
			inclines.append(lane)
		else:
			alleys.append(lane)
	return squares + inclines + alleys

static func _borders(parent: Node3D, layer: int, land: Survey, lanes: Array) -> Dictionary:
	var cut := Planting.new(layer, "CivicFlowersWest")
	var east := Planting.new(layer, "CivicFlowersEast")
	var accepted := PackedVector3Array()
	for lane: Dictionary in _priority_lanes(lanes):
		if accepted.size() >= MAX_SWEEPS:
			break
		var a := Survey.xz(lane.a)
		var b := Survey.xz(lane.b)
		var run := a.distance_to(b)
		if run < 5.6:
			continue
		var d := (b - a) / run
		for side: float in [-1., 1.]:
			if accepted.size() >= MAX_SWEEPS:
				break
			var offset := d.orthogonal() * side * (float(lane.width) * .5 + 1.19)
			for t: float in [.41, .67, .26]:
				var p := a.lerp(b, t) + offset
				if not Survey.CENTRE.has_point(p) or not land.open(p, .53):
					continue
				var y := cut.k.survey.floor_at(p)
				if not is_finite(y) or y < -.32:
					continue
				var role := _role(p)
				var sweep := PackedVector3Array()
				for j in 5:
					var q := p + d * (.34 * (j - 2)) + d.orthogonal() * sin(j * 1.36) * .13
					var grade := cut.k.survey.floor_at(q)
					if not is_finite(grade) or absf(grade - y) > .21 or not land.open(q, .42):
						break
					sweep.append(Survey.point(q, grade))
				if sweep.size() < 5:
					continue
				var plants := cut if p.x < -12. else east
				plants.k.use(Planting.K.INSIDE)
				for j in sweep.size():
					var yaw := d.angle() + 2.4 * j
					var root := sweep[j] - UP * .028
					plants.grass(root, .24 + .036 * j, yaw, j == 4)
					if j % 2:
						plants.flower(root, .81 + .075 * j, role, yaw, j == 3)
				accepted.append(Survey.point(p, y))
				land.reserve(Rect2(p - Vector2.ONE * 1.1, Vector2.ONE * 2.2))
				break
	var triangles := 0
	for planting: Planting in [cut, east]:
		planting.k.body.free()
		if planting.k.sheet.indices.is_empty():
			planting.k.root.free()
		else:
			triangles += int(planting.publish(parent).triangles)
	return {"plants":accepted, "triangles":triangles}

static func _role(p: Vector2) -> String:
	var role := "academy"
	var closest := INF
	for id: String in EDGES:
		var dist := p.distance_squared_to(Survey.xz(Site.at(id)))
		if dist < closest:
			closest = dist
			role = id
	return role
