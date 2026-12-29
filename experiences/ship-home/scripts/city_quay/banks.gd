# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One resident assembly step. The owner appends the local flight hulls
## and passes the separate footprints to the island's vegetation survey.
const Yard = preload("yard.gd")
const Survey = Yard.Survey
const Plan = Survey.Plan
const Strand = preload("strand.gd")
const Fittings = preload("fittings.gd")
const Stone = preload("stone.gd")
const Reeds = preload("reeds.gd")
const Carpet = preload("carpet.gd")
const Planting = preload("planting.gd")
var reserved: Array[Rect2] = []


func mount(origin: Node3D, layer: int, trail: Plan, layout: Dictionary) -> Dictionary:
	var k := Yard.new(layer, Survey.new(trail, layout))
	var wall := Strand.new(k)
	wall.build()
	Fittings.new(k).build(wall)
	Stone.new(k).build(wall)
	Reeds.new(k).build(wall.pockets)
	Carpet.new(k).build()
	Planting.new(k).build()
	reserved = k.reserved
	return k.publish(origin)
