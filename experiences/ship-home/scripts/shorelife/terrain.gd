# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short-lived survey, in landing-pad metres. Use the actual collision lattice
## and the trees and rock transforms already selected for this particular echo.
const Coast := preload("../atlas_coast.gd")
const Trees := preload("../biome_botany.gd")
const Rocks := preload("../biome_geology.gd")
const SEA := Coast.SEA_Y - Coast.GAP
const DISTRICT := Rect2(5., -13.5, 38., 22.5)
var coast := Coast.new(true)
var land: Dictionary
var biome: String
var seed_id: int
var marks: Dictionary
# Horizontal centre, radius and crown above the datum. Only compare
# objects in the current cell, including the largest clearance envelope.
const CELL := 20.
const MARGIN := 4.5
var crowns: Dictionary[Vector2i, Array] = {}

func _init(shore) -> void:
	land = shore.entry.land
	biome = shore.entry.habitat.biome
	seed_id = shore.entry.habitat.seed
	marks = shore.marks
	var trees: Array = shore.terrain.get_meta(&"biome_trees", [])
	if not trees.is_empty():
		var height := Trees.model(biome, "tree").get_aabb().end.y
		_record(trees, Trees.width(biome, "tree"), height)
	var stones: Dictionary = shore.terrain.get_meta(&"biome_stones", {})
	for kind: String in stones:
		_record(stones[kind], Rocks.width(kind), Rocks.model(kind).get_aabb().end.y)

func _record(frames: Array, span: float, top: float) -> void:
	for frame: Transform3D in frames:
		var p := Vector2(frame.origin.x, frame.origin.z) - Coast.PAD_FROM_CENTER
		var size := frame.basis.y.length()
		var radius := span * size
		if p.length() - radius > 90. or frame.origin.y + size * top < SEA:
			continue
		var crown := Vector4(p.x, p.y, radius, frame.origin.y + top * size - Coast.GAP)
		var span2 := Vector2.ONE * (radius + MARGIN)
		var lo := Vector2i(((p-span2)/CELL).floor())
		var hi := Vector2i(((p+span2)/CELL).floor())
		for x in range(lo.x, hi.x+1):
			for z in range(lo.y, hi.y+1):
				var cell := Vector2i(x,z)
				if not crowns.has(cell): crowns[cell] = []
				crowns[cell].append(crown)

func ground(p: Vector2) -> float:
	return coast.shore_height(p + Coast.PAD_FROM_CENTER, land.radius, land.angle, land.form) - Coast.GAP

func canopy(p: Vector2, radius: float) -> float:
	assert(radius <= MARGIN)
	var y := -INF
	var cell := Vector2i((p/CELL).floor())
	if not crowns.has(cell): return y
	for c: Vector4 in crowns[cell]:
		if p.distance_squared_to(Vector2(c.x, c.y)) < (c.z + radius) * (c.z + radius):
			y = maxf(y, c.w)
	return y

func clear(p: Vector2, radius: float) -> bool:
	if DISTRICT.grow(radius).has_point(p) or p.length() < 10. + radius:
		return false
	# Leave space for the visiting launch as well as the stakes and pad.
	if p.distance_to(Vector2(-9., 3.)) < 4.6 + radius:
		return false
	for stake: Vector3 in marks.values():
		if p.distance_to(Vector2(stake.x, stake.z)) < 1. + radius:
			return false
	return canopy(p, radius) == -INF

# Follow the channels near the landing, not an assumed circular beach.
# Missing lattice queries (-INF) on the last mesh band are not pools.
func shallows() -> PackedVector3Array:
	var result := PackedVector3Array()
	for a: float in [-1.1, -1.84, 2.98, 2.16, 1.22, .56, -.66]:
		for d in range(19, 85, 4):
			var p := Vector2.from_angle(a) * d
			var bed := ground(p)
			if not is_finite(bed) or bed > SEA - .42 or not clear(p, 3.): continue
			var wet := true
			for j in 6:
				var h := ground(p + Vector2.from_angle(j * TAU/6.) * 2.1)
				if not is_finite(h) or h > SEA - .14: wet = false
			if wet:
				result.append(Vector3(p.x, SEA, p.y))
				if result.size() == 3: return result
				break
	return result

# Keep the low drifts local to a handful of openings. The central patch
# sits between the two sight lines and even its outer edge misses the gear.
func openings() -> PackedVector3Array:
	var result := PackedVector3Array()
	var phase := seed_id % 349 / 349.
	var clearance := 3.18 if biome == "ember" else 2.45
	var tolerance := .09 if biome == "ember" else .48
	for base: Vector2 in [Vector2(1.32,-13.95), Vector2(11.4,-17.4),
			Vector2(-9.7,-15.4), Vector2(-14.66,-3.7), Vector2(5.4,14.83),
			Vector2(-6.8,18.9), Vector2(21.4,16.2), Vector2(-20.4,-23.7)]:
		for attempt in 5:
			var a := phase * TAU + attempt * 2.4
			var p := base + Vector2.from_angle(a) * (.29 + .86 * attempt)
			if not clear(p, clearance): continue
			var h := ground(p)
			if not is_finite(h) or h < SEA + .23: continue
			var flat := true
			for j in 4:
				var slope := ground(p + Vector2.from_angle(j * PI*.5) * 1.9)
				if absf(h - slope) > tolerance: flat = false
			if flat:
				result.append(Vector3(p.x,h,p.y))
				break
	return result
