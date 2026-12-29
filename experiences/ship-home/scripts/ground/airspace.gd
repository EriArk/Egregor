# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Swept volumes for a vertical approach. Project the actual tree crowns
## and stone ledges at all LODs, including overhangs above the pilot. The
## landscape's trunk-only walking footprints cannot protect the wings.
const Landscape := preload("../biome_landscape.gd")
const District := preload("../frontier_district.gd")
const Ecology := preload("../frontier_ecology.gd")
const Coast := Landscape.Apron
const CELL := 32.
const REACH := 12.6
# biome_leaves displaces the widest willows by up to .162 m in gusts.
const SWAY := .20
# Hull geometry and collision shell with at least 30 cm on every side.
# EXIT includes the lateral lift, hinged tongue, spawn and walking space.
# BAY keeps the Wayfarer's centreline free past the 11.6 m rear sill run.
const WAYFARER := Rect2(-6.72, -6.62, 13.44, 14.07)
const BISON := Rect2(-6.15, -6.66, 12.3, 13.40)
const BISON_RADIUS := 8.
const BOW := Vector2(0., .26)
const BOW_RADIUS := 6.93
const AFT_NORMAL := Vector2(1., .4) / sqrt(1.16)
const AFT_LIMIT := 7.16
const EXIT := Rect2(4.92, .8, 6.6, 4.06)
const BAY := Rect2(-1.65, 5.46, 3.3, 6.82)

var _cells: Dictionary[Vector2i, PackedVector4Array] = {}
var _outlines: Array[PackedVector2Array] = []
var _bounds: Rect2

func build(terrain: MeshInstance3D, biome: String, bounds: Rect2) -> bool:
	if not Landscape.RECIPES.has(biome) or not terrain.has_meta(&"biome_trees") or not terrain.has_meta(&"biome_stones"):
		return false
	if not terrain.get_meta(&"biome_trees") is Array or not terrain.get_meta(&"biome_stones") is Dictionary:
		return false
	_bounds = bounds
	var trees: Array = terrain.get_meta(&"biome_trees")
	var stones: Dictionary = terrain.get_meta(&"biome_stones")
	if not trees.is_empty():
		var models: Array[Mesh] = []
		for i in 4:
			models.append(Landscape.Plants.model(biome, "tree", i))
		_record(trees, models, true)
	for kind: String in stones:
		_record(stones[kind], [Landscape.Rocks.model(kind), Landscape.Rocks.model(kind, true)])
	# Where present, the field adds low basalt collars after the island
	# survey. These have no walking collider but a shoe could bury a vent.
	var island := terrain.get_parent()
	if biome == "ember" and island and island.get_parent():
		var life := island.get_parent().get_node_or_null("Shorelife") as Ecology
		if life and life._vents:
			for vent in life._vents.sources:
				_index(Vector2(vent.x, vent.z), 1.9)
	return true

# A thin fin can occupy less than half of its bounding disc. Retain the
# convex silhouette of all detail levels on each actual yawed instance.
static func _project(models: Array[Mesh], tree: bool) -> PackedVector2Array:
	var points := PackedVector2Array()
	if tree: # include the actual walking collider
		points.append_array(_rectangle(Rect2(-.061, -.061, .122, .122)))
	for model in models:
		for i in model.get_surface_count():
			for point: Vector3 in model.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				points.append(Vector2(point.x, point.z))
	return Geometry2D.convex_hull(points)

# Generated frames are uniformly scaled, upright about local Y.
func _record(frames: Array, models: Array[Mesh], tree := false) -> void:
	var top := -INF
	for model in models:
		top = maxf(top, model.get_aabb().end.y)
	var outline := PackedVector2Array()
	var width := 0.
	for frame: Transform3D in frames:
		var scale := frame.basis.y.length()
		if frame.origin.y + top * scale < Coast.SEA_Y:
			continue # hanging stones under the lagoon cannot reach a dry site
		if outline.is_empty():
			outline = _project(models, tree)
			for v in outline:
				width = maxf(width, v.length())
		var p := Vector2(frame.origin.x, frame.origin.z) - Coast.PAD_FROM_CENTER
		var basis := Transform2D(Vector2(frame.basis.x.x, frame.basis.x.z),
				Vector2(frame.basis.z.x, frame.basis.z.z), Vector2.ZERO)
		_index(p, scale * width + SWAY, basis * outline)

func _index(p: Vector2, radius: float, outline := PackedVector2Array()) -> void:
	# Expand by the query reach once. Each preview then reads one bucket,
	# including cross-boundary crowns. No buckets out on the deep shelf.
	var area := Rect2(p, Vector2.ZERO).grow(radius + REACH).intersection(_bounds)
	if not area.has_area():
		return
	var disc := Vector4(p.x, p.y, radius, _outlines.size())
	_outlines.append(outline)
	var lo := Vector2i((area.position / CELL).floor())
	var hi := Vector2i((area.end / CELL).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				_cells[key] = PackedVector4Array()
			_cells[key].append(disc)

static func reserved(xz: Vector2) -> bool:
	# Keep both existing and future works open, regardless of the current
	# survey stage. Includes the freight jetty, launch, stakes and streets.
	var p := xz + Coast.PAD_FROM_CENTER
	# Landscape.reserved also suppresses trees far beyond the apron,
	# right out to sea. That open ground has no buildings or second berth.
	return Coast.GRADE.grow(REACH + 1.).has_point(xz) or District.reserved(p, REACH + 2.) \
			or xz.distance_to(Vector2(-9., 3.)) <= 4.6 + REACH

static func _hits(rect: Rect2, p: Vector2, square: float) -> bool:
	return p.distance_squared_to(p.clamp(rect.position, rect.end)) <= square

# Crop the empty corners of the box with convex bounds. For the saucer,
# the bow is circular and the aft planes enclose both nacelles. Bison's
# rounded banks and low rectangular field collider fit a 7.67 m radius.
static func touches_hull(p: Vector2, radius: float, heavy: bool) -> bool:
	if not _hits(BISON if heavy else WAYFARER, p, radius * radius):
		return false
	if heavy:
		var reach := BISON_RADIUS + radius
		return p.length_squared() <= reach * reach
	if p.y < BOW.y:
		var reach := BOW_RADIUS + radius
		return p.distance_squared_to(BOW) <= reach * reach
	return AFT_NORMAL.dot(Vector2(absf(p.x), p.y)) <= AFT_LIMIT + radius

static func _rectangle(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
			Vector2(box.position.x, box.end.y)])

static func _occupied(box: Rect2, outline: PackedVector2Array) -> bool:
	# Vents use their full circular exclusion. Give all projections wind
	# room, also keeping contact well away from numerical clipping edges.
	return outline.is_empty() or not Geometry2D.intersect_polygons(_rectangle(box.grow(SWAY)), outline).is_empty()

func blocked(xz: Vector2, yaw: float, heavy: bool) -> String:
	var cell := Vector2i((xz / CELL).floor())
	if not _cells.has(cell):
		return ""
	var into_ship := Transform2D(yaw, Vector2.ZERO)
	for disc: Vector4 in _cells[cell]:
		var p := into_ship * (Vector2(disc.x, disc.y) - xz)
		var square := disc.z * disc.z
		var hull := touches_hull(p, disc.z, heavy)
		var exit := _hits(EXIT, p, square)
		var bay := not heavy and _hits(BAY, p, square)
		if not hull and not exit and not bay:
			continue
		var outline := Transform2D(yaw, p) * _outlines[int(disc.w)]
		if hull and _occupied(BISON if heavy else WAYFARER, outline):
			return "obstruction"
		if (exit and _occupied(EXIT, outline)) or (bay and _occupied(BAY, outline)):
			return "access"
	return ""
