# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The old transfer truss and the new winter garden are in OuterPort
## coordinates. The view is borrowed intact on landing. Hide this node
## alone while the corresponding walkable interior occupies its place.
const Seed := preload("res://scripts/region_generator.gd")
const METAL := preload("res://shaders/glasshouse/trellis.gdshader")
const GLASS := preload("res://shaders/glasshouse/panes.gdshader")
const ART := "res://assets/frontier/glasshouse/"
const FLOOR := Vector3(-66., 41., 32.5)
const TINT := {
	"prism": [Color("9178e5"), Color("e0a4fa"), Color("7fc3f6")],
	"cinder": [Color("e57038"), Color("ffc661"), Color("dc504a")],
	"sounding": [Color("58e1ce"), Color("6bb5ed"), Color("9bd997")],
}


static func layout(key: String, family: String) -> Dictionary:
	var k := key + "/glasshouse/"
	var variant := int(Seed.sample(k + "vault") >= .5)
	var season := Seed.sample(k + "bloom") * 3.
	var colours: Array = TINT[family]
	var tint: Color = colours[int(season)]
	return {"asset": family + str(variant), "phase": TAU * Seed.sample(k + "clock"),
			"bloom": tint.lerp(colours[(int(season) + 1) % 3], fmod(season, 1.))}


func build(entry: Dictionary, family: String) -> void:
	if not TINT.has(family) or entry.get("kind") != "station" or get_child_count() != 0:
		return
	name = "SkyGarden"
	var design := layout(entry.key, family)
	for clear: bool in [false, true]:
		var part := MeshInstance3D.new()
		part.name = "Glass" if clear else "Conservatory"
		part.mesh = load(ART + design.asset + ("_glass.res" if clear else ".res"))
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = .18
		part.visibility_range_end = 1180. if clear else 3400.
		part.visibility_range_end_margin = 34. if clear else 110.
		var ink := ShaderMaterial.new()
		ink.shader = GLASS if clear else METAL
		ink.set_shader_parameter("bloom", design.bloom)
		ink.set_shader_parameter("phase", design.phase)
		part.material_override = ink
		add_child(part)
