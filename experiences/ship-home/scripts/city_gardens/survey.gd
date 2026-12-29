# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Island metres. Broad phase for thousands of small roots, then an actual
## capsule or parcel test. A survey contains only values, never scene nodes.
const Site = preload("../nearshore/site.gd")
const District = Site.District
const CELL := 10.
const APRON := Rect2(-48., 50., 36., 2. * Site.RADIUS)
const CENTRE := Rect2(-61., -25., 132., 95.)
const DECK := Vector2(Site.LAST_FLOOR.x, Site.LAST_FLOOR.z)
const DECK_RADIUS := 9.20 # 9 m disc, edge strip and maintenance gap
const FOREST_GAP := 7.
const TRAM_APPROACH := Rect2(2., 59., 90., 10.)
const TREE_LIMIT := 112
var parcels := {}
var streets := {}

static func xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

static func point(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

static func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / CELL).floor())

static func _index(bins: Dictionary, box: Rect2, value: Variant) -> void:
	var lo := _cell(box.position)
	var hi := _cell(box.end)
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, z)
			if not bins.has(key):
				bins[key] = []
			bins[key].append(value)

func reserve(area: Rect2) -> void:
	if area.has_area():
		_index(parcels, area.grow(1.6), area)

func _init(lanes: Array, layout: Dictionary, cut: Rect2) -> void:
	# Replacing only the road rectangles with their actual spans leaves
	# both shoulders of diagonal paths available. Never shorten an orchard
	# reservation, a building service bay or a utility crossing.
	var spans := {}
	for lane: Dictionary in lanes:
		var a := xz(lane.a)
		var b := xz(lane.b)
		var width: float = lane.width
		var extent := Rect2(a, Vector2.ZERO).expand(b)
		spans[extent.grow(width * .5 + .21)] = true
		var joint := maxf(1.42, width * .704) + .08
		_index(streets, extent.grow(joint + 2.), [a, b, width * .5 + .16, joint])
	for lot: Rect2 in layout.get("waterfront", []):
		if lot != Site.SERVICE_AREA and not spans.has(lot):
			reserve(lot)
	for platform: Array in [Site.SHIPYARD, Site.FERRY]:
		var size: Vector2 = platform[1]
		reserve(Rect2(xz(platform[0]) - size * .5, size).grow(.18))
	for district: Array in District.LOTS.values():
		reserve(district[0])
	for id: String in Site.BUILDINGS:
		var frame := Site.frame(id)
		reserve(Rect2(xz(frame.origin) - Vector2.ONE * 5.2, Vector2.ONE * 10.4))
		for exit: Vector3 in [frame.basis.x, frame.basis.z]:
			var axis := xz(exit)
			var half := axis.abs() * 1.46 + axis.orthogonal().abs() * 1.62
			reserve(Rect2(xz(frame.origin) + axis * 6. - half, half * 2.))
	reserve(APRON)
	# The ramp is a separate run between the two deeds, not a lawn.
	reserve(Rect2(83., 56., 8., 16.))
	if cut.has_area():
		reserve(cut.grow(12.))

func open(p: Vector2, radius: float) -> bool:
	# Low blades may occupy the gap behind a dock. Keep woody plants
	# and stones clear of the entire launch and servicing envelope.
	if p.distance_squared_to(DECK) <= (DECK_RADIUS + radius) * (DECK_RADIUS + radius):
		return false
	if radius > .75 and Site.SERVICE_AREA.grow(radius).has_point(p):
		return false
	var key := _cell(p)
	if parcels.has(key):
		for zone: Rect2 in parcels[key]:
			if zone.grow(radius).has_point(p):
				return false
	if streets.has(key):
		for row: Array in streets[key]:
			var a: Vector2 = row[0]
			var b: Vector2 = row[1]
			if minf(p.distance_to(a), p.distance_to(b)) < float(row[3]) + radius:
				return false
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < float(row[2]) + radius:
				return false
	return true

# Keep all solid trees out of town except for the individually surveyed
# Orchard and park specimens. This includes airspace above a tramway.
static func forest_clear(p: Vector2, layout: Dictionary, cut: Rect2) -> bool:
	if CENTRE.grow(FOREST_GAP).has_point(p) or APRON.grow(FOREST_GAP).has_point(p):
		return false
	if TRAM_APPROACH.grow(FOREST_GAP).has_point(p) or not District.lot_at(p, FOREST_GAP).is_empty():
		return false
	if cut.has_area() and cut.grow(15.).has_point(p):
		return false
	for area: Rect2 in layout.get("waterfront", []):
		if area.grow(FOREST_GAP).has_point(p):
			return false
	return true

# Heights, yaw and the 10 cm sink use the island's original trunk contract.
# Each windbreak has a mature spine, younger trees downwind, and an opening
# on its sheltered side. Neighbouring drifts must not share a trunk.
static func woodland(surface, center: Vector3, terrain: Array, layout: Dictionary, cut: Rect2) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var bases := PackedVector2Array()
	var radius: float = terrain[0]
	var phase: float = terrain[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 73301 + roundi(phase * 100.)
	# Rougher cliff reservations can consume an entire grove. Extra sites
	# are sampled only until the existing collision and canopy cap is met.
	for i in 82:
		var a := i * 2.399963 + phase + rng.randf_range(-.08, .08)
		# Bring occasional windbreaks to the city shoulders. Leave the
		# approaches, parks and the fruit garden to their own gardeners.
		var garden := i%3==1
		var bank := radius * float(surface.headland(a, phase)) * (rng.randf_range(.43,.63)
			if garden else rng.randf_range(.60, .86))
		var anchor: Vector2 = surface.polar(a, bank)
		var axis := Vector2.from_angle(a + rng.randf_range(1.1, 2.2))
		var head := rng.randf_range(7.8, 12.6) if not garden else rng.randf_range(6.6,9.1)
		var count := rng.randi_range(4, 9)
		for j in count:
			# Mature trees shelter several younger satellites on a lee
			# side. An irregular fan keeps windbreaks from reading as rows.
			var turn := j*2.39996+rng.randf_range(-.39,.39)
			var ring := sqrt(float(j))*rng.randf_range(4.53,6.34)
			var p := anchor + axis * (ring*cos(turn))
			p += axis.orthogonal() * (ring*.79*sin(turn)+j*.48)
			if not forest_clear(p, layout, cut):
				continue
			var crowded := false
			for other in bases:
				if p.distance_squared_to(other) < 4.4 * 4.4:
					crowded = true
					break
			if crowded:
				continue
			var y: float = surface.shore_height(p, radius, phase, terrain[2])
			if not is_finite(y) or y < -.26 or y > radius * .20:
				continue
			var stable := true
			for step: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var edge: float = surface.shore_height(p + step, radius, phase, terrain[2])
				if not is_finite(edge) or absf(edge - y) > .68:
					stable = false
					break
			if not stable:
				continue
			var size := head * (1. - .36 * j / count) * rng.randf_range(.9, 1.05)
			var spin := Basis(Vector3.UP, a + rng.randf_range(-1.1, 1.1))
			result.append(Transform3D(spin.scaled(Vector3.ONE * size), center + point(p, y - .10)))
			bases.append(p)
			if result.size() == TREE_LIMIT:
				return result
	return result
