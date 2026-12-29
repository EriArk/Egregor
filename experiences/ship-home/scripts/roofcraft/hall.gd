# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Static envelope of the mill. Furniture, worker, drive, market and all
## clocks remain with Workshop. Recesses open behind the two fixed benches.
const Survey = preload("res://scripts/districts/survey.gd")
const ROOT := "res://assets/frontier/roofcraft/"
const FLOORS := {
	"fishery":"slipway", "coolant":"drain",
	"nursery":"rosette", "lodge":"pine",
	"mine":"quarry", "exchange":"track",
	"homes":"hearth", "range":"pine", "loom":"warp",
	"council":"meridian", "research":"drain", "glass":"rosette"
}


static func parts(plan: Survey) -> PackedStringArray:
	return PackedStringArray(["fixtures/mill", "floor/"+FLOORS[plan.craft],
			"hall/"+plan.craft, "shoulder/"+plan.style])


static func fit(hull: StaticBody3D, plan: Survey, paint: ShaderMaterial) -> void:
	for key in parts(plan):
		var node := MeshInstance3D.new()
		node.name = key.replace("/","_").to_pascal_case()
		node.mesh = load(ROOT+key+".res") as ArrayMesh
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hull.add_child(node)
