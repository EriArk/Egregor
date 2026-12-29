# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the shelf's water crossings in terrain metres. No retained scene,
## timer or player. ShipSound fades all three beds, including on departure.
const Coast := preload("../island_coast.gd")
const N := Coast.SEGMENTS
const ROOMS := [&"under", &"supper", &"hydro", &"garden"]
const FAR := 36.

# Distance to a segment, interpolated rock exposure and mouth mask. The
# angular window overlaps its neighbours. Ease out the two outer candidates
# so dropping one cannot cause a jump above a deeply indented cove.
static func sample(line: PackedVector4Array, p: Vector2) -> Vector3:
	var ray := atan2(p.y / .90, p.x) * N / TAU
	var sector := floori(ray)
	var left := line[posmod(sector, N)]
	var right := line[posmod(sector + 1, N)]
	if not left.is_finite() or not right.is_finite():
		return Vector3.INF
	var cover := smoothstep(0., 1., lerpf(left.w, right.w, ray - sector))
	var best := FAR * FAR
	var rock := 0.
	if cover > .0:
		for i in range(sector - 4, sector + 5):
			var a := line[posmod(i, N)]
			var b := line[posmod(i + 1, N)]
			# A river is open water, never a chord between its banks.
			if a.w <= .0 or b.w <= .0 or not a.is_finite() or not b.is_finite():
				continue
			var start := Vector2(a.x, a.y)
			var edge := Vector2(b.x, b.y) - start
			var length2 := edge.length_squared()
			if length2 < .0001:
				continue
			var t := clampf((p - start).dot(edge) / length2, .0, 1.)
			var fade := FAR * maxf(.0, absf(i + .5 - ray) - 3.5)
			var d2 := p.distance_squared_to(start + edge*t) + fade*fade
			if d2 < best:
				best = d2
				rock = lerpf(a.z, b.z, t)
	return Vector3(sqrt(best), clampf(rock, 0., 1.), cover)

static func mix(wanted: Dictionary, field, feet: Vector3) -> void:
	var shore = field.shore
	if not shore is Node3D or shore.is_queued_for_deletion() or not feet.is_finite():
		return
	var node = shore.get(&"terrain")
	if typeof(node) != TYPE_OBJECT or not is_instance_valid(node) or not node is MeshInstance3D:
		return
	var terrain: MeshInstance3D = node
	if not terrain.is_inside_tree() or terrain.is_queued_for_deletion():
		return
	var body := terrain.get_parent_node_3d()
	if not body or body != shore.get(&"child") or body.get_parent() != shore or body.is_queued_for_deletion():
		return
	if field.get(&"room") or field.get(&"film") or wanted.get("tide", .0) > .19:
		return # The fishing override is already at .24.
	for key in ROOMS:
		var visit = field.get(key)
		if visit and visit.get(&"room"):
			return
	var line = terrain.get_meta(&"biome_swell", false)
	if not line is PackedVector4Array or line.size() != N:
		return
	# The borrowed island is translated relative to the pad on touchdown.
	var at := feet - body.position - terrain.position
	if not at.is_finite():
		return
	var height := absf(at.y - Coast.SEA_Y)
	if height >= 14.:
		wanted.tide = .0
		return
	var point := Vector2(at.x, at.z)
	var hit := sample(line, point)
	if not hit.is_finite():
		return
	var reach := hit.z * (1. - smoothstep(1.8, FAR, hit.x)) * (1. - smoothstep(1.2, 14., height))
	if reach <= .0:
		wanted.tide = .0
		return
	var close := reach * (1. - smoothstep(.9, 16., hit.x)) * (1. - smoothstep(.65, 8., height))
	var weather = shore.climate.weather
	var gust := smoothstep(.26, .99, weather.wind.length())
	var onshore := .5 - .5 * point.normalized().dot(weather.wind.normalized())
	var push := gust * (.56 + .44 * onshore)
	var rain := smoothstep(.025, .92, weather.rain)
	wanted.tide = reach * (.137 + .033 * push + .014 * hit.y) * (1. - .16 * rain)
	# Leave a little inland character, even on the wet sand. Keep space
	# for the rain, wildlife and the distinct calls at a tide pool.
	if wanted.has("birds"): wanted.birds *= 1. - .84 * reach
	if wanted.has("atlas_sward"): wanted.atlas_sward *= 1. - .81 * reach
	if wanted.has("atlas_dusk"): wanted.atlas_dusk *= 1. - .71 * reach
	if wanted.has("atlas_ochre"): wanted.atlas_ochre *= 1. - .60 * reach
	if wanted.has("windscape"): wanted.windscape *= 1. - .24 * reach
	if close <= .0 or wanted.has("atlas_motor") or wanted.has("atlas_rail"):
		return # Reserve the two available voices for the nearby hoist.
	var level := close * (.112 + .035 * push) * (1. - .32 * rain)
	if field.get(&"contact") == "tide_pool":
		level *= .48
	# Equal power through mixed stretches. The two recordings share RMS.
	var blend := smoothstep(.04, .96, hit.y) * PI * .5
	var wash := level * cos(blend)
	var vent := level * sin(blend)
	if wash > .0001: wanted.atlas_backwash = wash
	if vent > .0001: wanted.atlas_blowhole = vent
