# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Visual fittings for Atlas stations only. Mount once on the actual signal
## root so borrowing it for a landing moves the whole silhouette together.
const Island = preload("res://scripts/island_plan.gd")
const Finish = preload("res://shaders/crown/lantern.gdshader")
const ROOT := "res://assets/anchorages/crown/"
const WORKS := {
	"prism": ["transit","heliograph","harmonic","duplex"],
	"cinder": ["slip","blower","derricks","return_line"],
	"sounding": ["dewar","nautilus","manifold","collector"]
}
# Island.WORKS order. The original survey radius selects a covered veranda
# or a smaller weather post, independently of later terracing.
const GALLERIES := [["orchard","gardens"],["freight","parcels"],["timetable","watch"]]


static func layout(entry: Dictionary, family: String) -> Dictionary:
	# A is always accompanied by island B. Its export survives coast changes,
	# including the terracing and duplicate landform passes in AtlasRegionPlan.
	# No need to regenerate an Atlas or copy districts into the campaign.
	var key: String = entry.key
	var shore := Island.candidate(key.get_base_dir()+"/B")
	var yard: Array = WORKS[family]
	var machinery: String = yard[floori(Island.Generator.sample(key+"/crown/works")*yard.size())]
	var gallery: String = GALLERIES[shore.export][int(shore.radius < 152.5)]
	var bearing := Island.Generator.sample(key+"/crown/bearing")
	# Cinder stands on four actual flues. The other two shoulders are round.
	# Keep the optical arms out of the oblique meridian's plane.
	var angle := bearing*TAU
	if family=="cinder":
		angle = floorf(bearing*4.)*PI*.5
	elif family=="prism":
		angle = floorf(bearing*2.)*PI + (fposmod(bearing*2.,1.)-.5)*.48
	return {"works":family+"_"+machinery, "gallery":"gallery_"+gallery, "angle":angle,
			"hand":-1. if shore.angle < PI else 1.}


static func _section(parent: Node3D, section: String, key: String, paint: ShaderMaterial,
		frame: Basis, reach: float) -> void:
	var part := MeshInstance3D.new()
	part.name = section
	part.mesh = load(ROOT+key+".res") as ArrayMesh
	part.basis = frame
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Seven moving fins reach 53.57 m on each side. The rest mesh only
	# reaches 50.23 m along +X. The fixed casings enclose all other rotors.
	if key == "sounding_dewar":
		part.extra_cull_margin = 3.6
	part.visibility_range_end = reach
	part.visibility_range_end_margin = reach*.054
	parent.add_child(part)


static func mount(hub: MeshInstance3D, entry: Dictionary, family: String) -> void:
	if entry.get("kind")!="station" or not WORKS.has(family) or hub.has_node("Crown"):
		return
	var plan := layout(entry,family)
	var original := hub.material_override as ShaderMaterial
	var paint := ShaderMaterial.new()
	paint.shader = Finish
	for channel in [&"grain",&"enamel",&"signal_colour"]:
		paint.set_shader_parameter(channel,original.get_shader_parameter(channel))
	paint.set_shader_parameter("phase",Island.Generator.sample(entry.key+"/atrium/drive")*TAU)
	var frame := Node3D.new()
	frame.name = "Crown"
	hub.add_child(frame)
	_section(frame,"Works",plan.works,paint,Basis(Vector3.UP,plan.angle),7800.)
	_section(frame,"Gallery",plan.gallery,paint,Basis.from_scale(Vector3(1.,1.,plan.hand)),2850.)
