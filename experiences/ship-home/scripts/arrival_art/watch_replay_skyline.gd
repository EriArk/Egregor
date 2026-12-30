# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## South-facing elevations in island metres. Only draw the static runs the
## lens sees. No production line, dispatch, tram, visitors or power grid.
const Foundry = preload("../city_works/works.gd")
const Terrace = preload("../city_power/terrace.gd")
const Wind = preload("../city_power/renewables.gd")
const Water = preload("../city_power/waterworks.gd")
const North = preload("../city_north/residence.gd")
const K = North.K
const Plan = preload("../nearshore/plan.gd")
const Paving = preload("../nearshore/paving.gd")
const Footing = preload("../city_verge/footing.gd")
const Grove = preload("../shore_orchard/grove.gd")
const Scrub = preload("../city_gardens/garrigue.gd")

# Only the returns facing the inlet need their retaining courses. Share the
# paving survey so the bottom of each panel follows the same triangles.
static func returns(street: Paving) -> void:
	var wall := Footing.new()
	var beds := Footing.plots()
	for id: String in ["forge", "utility", "residence"]:
		var row: Array = Plan.District.LOTS[id]
		var turn := Footing.corners(row[0])
		street._sector(Plan.Site.at(id))
		for side: int in [1, 2]:
			wall._course(street.k, street.survey, beds, row[1], turn[side], turn[side + 1])

static func runout(batch: Node3D) -> void:
	# The road from locks meets the public apron at (-62, 0, 40).
	var west := Foundry.new()
	west._root = batch
	west._apron(0)
	west._inspection(0)
	west.mill.mount(batch, 0)

static func shed(batch: Node3D) -> void:
	# Through the open gate the rear wall, deep ribs and sloping gallery
	# are visible all the way to the back of the loft.
	Foundry.Hall.new().mount(batch, 0)

static func ridge(batch: Node3D) -> void:
	var deck := Terrace.new()
	deck.begin(batch, 0, "walk")
	deck._promenade()
	for i: int in [0, 3]:
		var bed: Array = Terrace.ISLANDS[i]
		deck._bed(i, bed[0], bed[1])
	deck.finish()
	var water := Water.new()
	water.begin(batch, 0, "osmosis")
	water._exchanger()
	water._membranes()
	water.finish()
	Wind.new().mount(batch, 0)

# Keep the original floor counts, stagger, glowing windows and crowns. At
# 100+ m neither interior furniture nor the individual curtains resolve.
static func _outline(batch: Node3D, kit: K) -> void:
	var elevation := MeshInstance3D.new()
	elevation.name = kit.root.name
	elevation.transform = kit.root.transform
	elevation.mesh = kit.sheets[K.FRAME].mesh()
	elevation.material_override = K.Finish.shared()
	batch.add_child(elevation)
	kit.root.free()

static func terraces(batch: Node3D) -> void:
	var ground := North._section("courts", Vector2.ZERO, 0., 0, North.STONE)
	var court := North.Court.new()
	court.start(ground)
	court._bed(North.LOT)
	_outline(batch, ground)
	for id: String in ["shell", "kite", "rain"]:
		_outline(batch, North._build(id, 0))

static func pinnacles(batch: Node3D) -> void:
	for id: String in ["reef", "lantern"]:
		_outline(batch, North._build(id, 0))

# Sparse low clusters on the cut banks. The canopy survey leaves the actual
# ramps, paving, existing orchard beds and the whole landing circle clear.
static func banks(batch: Node3D, plan: Plan, land: Grove.Survey, bounds: Rect2) -> void:
	var keep := plan.gardens()
	keep.append_array(land.reserved)
	var survey := Scrub.Survey.new(plan.lanes, {"waterfront": keep}, Rect2())
	var scrub := Scrub.new()
	var stones := Scrub.Banks.new()
	if scrub.margins(survey, land.surface, land.terrain, stones, bounds) > 0:
		stones.rng.seed = 53117
		stones.flush(batch)
	for kind: int in [Scrub.SHADE, Scrub.SUN]:
		scrub.mount(batch, kind)
