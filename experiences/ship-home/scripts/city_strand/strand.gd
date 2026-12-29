# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small, non-solid strand dressing. The ground, channels, overhead
## clearances and paths all continue to belong to their original owners.
const Profile = preload("profile.gd")
const Shingle = preload("shingle.gd")
const Saltbush = preload("saltbush.gd")
const Survey = Profile.Survey
const K = Shingle.K
const LOD = preload("../scenery_lod.gd")
const STEP := 7
const DISTANT := 480
const DETAIL := 512
const REACH := 928.
# Wind gaps visible behind the outer shelf and below the northern divide.
# These are search axes, in metres. The actual crests and site reservations
# have first choice of the ground. No blanket infill on the meadow.
const GAPS := {
	0: [Vector2(202., 6.), Vector2(.34, .94)],
	1: [Vector2(195., 21.), Vector2(-.42, .91)],
	81: [Vector2(-8., -137.), Vector2(.85, -.53)],
	83: [Vector2(13., -146.), Vector2(.93, .37)]
}

var land := Profile.new()
var outline := K.Sheet.new()
var group: Node3D

# The queue creates no detached nodes. A cancelled visit drops its cache
# with the remaining callables, and all published views with the island.
static func assembly(origin: Node3D, trail, layout: Dictionary) -> Array[Callable]:
	var bank := new()
	var work: Array[Callable] = []
	# Streaming spends a frame per job. Pair short spans, but keep the
	# largest upload on its own step. The closures own the survey.
	var draw := func(start: int) -> void:
		if start == 0:
			bank._begin(origin, trail, layout)
		bank._section(start)
		if start + STEP < Profile.Coast.SEGMENTS:
			bank._section(start + STEP)
	for first in range(0, Profile.Coast.SEGMENTS, 2 * STEP):
		work.append(draw.bind(first))
	work.append(func() -> void: bank._finish())
	return work

func _begin(origin: Node3D, trail, layout: Dictionary) -> void:
	land.reserve(trail, layout)
	group = Node3D.new()
	group.name = "OuterStrand"
	origin.add_child(group)

func _section(first: int) -> void:
	var kit := K.new("Saltbush", Transform3D.IDENTITY, 0, ["254e42","80bc95","a6b86e","dfb66b",.38])
	var beds := Saltbush.new(kit)
	kit.sheets[K.FRAME] = outline
	var near := kit.sheets[K.CARVING]
	# Limits are indices, local to this span. A reservation can remove
	# a pocket without shifting the budget or seed of the next headland.
	var budget := Vector2i(outline.indices.size() + 3 * DISTANT, 3 * DETAIL)
	var cuts: Array[Profile.Cut] = []
	for j in range(first, mini(first + STEP, Profile.Coast.SEGMENTS)):
		if GAPS.has(j):
			var gap: Array = GAPS[j]
			beds.drift(land, gap[0], gap[1], j + 140, .4, budget, true)
		var cut := land.edge(j)
		cuts.append(cut)
		if cut.span >= 2.8 and cut.shelter + .195 * Survey.grain(j, 1, 12) < .375:
			Shingle.tongues(outline, land, cut, j, budget.x)
	# Dress the backshore after giving the exposed noses their outline.
	for i in cuts.size():
		var j := first + i
		var cut := cuts[i]
		if cut.span < 2.8:
			continue
		var shelter := cut.shelter
		if shelter + .32 * Survey.grain(j, 3, 12) < .59 or Survey.grain(j, 4, 12) < -.67:
			Shingle.berm(near, land, cut, j, budget.y)
		if Survey.grain(j, 2, 12) < (.09 if shelter > .33 else -.44):
			beds.bank(land, cut, j, budget)
	kit.root.free()
	if not near.indices.is_empty():
		_install(near, "Swash" + str(first), false)

func _finish() -> void:
	if not outline.indices.is_empty():
		_install(outline, "Skerries", true)

func _install(data: K.Sheet, label: String, distant: bool) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = data.mesh()
	part.material_override = K.Finish.shared()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bounds := part.mesh.get_aabb()
	# Detail is additive. Even at Near (0.5) the furthest end of a long
	# stretch keeps its accents for at least 32 metres around the viewer.
	var reach := REACH if distant else bounds.size.length() + 74.
	LOD.band(part, bounds, 0., reach)
	part.visibility_range_end_margin = 4.
	group.add_child(part)
