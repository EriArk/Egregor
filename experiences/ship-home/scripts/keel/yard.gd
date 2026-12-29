# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Child of the actual OuterPort in flight and during a landing. The bridge
## remains in place when an occupied gallery replaces its exterior shell.
const Blueprint := preload("blueprint.gd")
const Dye := preload("res://shaders/keel/foundry.gdshader")
const ART := "res://assets/frontier/keel/"
const COLOURS := {"prism":"55459d","cinder":"b54624","sounding":"146b84"}
var _shell: MeshInstance3D
var _open := false

static func layout(entry: Dictionary, family: String) -> Dictionary:
	return Blueprint.plan(entry,family)

func gallery(open: bool) -> void:
	_open = open
	if _shell: _shell.visible = not open

func build(entry: Dictionary, family: String) -> void:
	if _shell: return
	var plan := layout(entry,family)
	if plan.is_empty(): return
	name = "Keel"
	var hub := get_parent() as MeshInstance3D
	var source := hub.material_override as ShaderMaterial if hub else null
	var paint := ShaderMaterial.new()
	paint.shader = Dye
	paint.set_shader_parameter(&"enamel",Color(COLOURS[family]))
	paint.set_shader_parameter(&"signal_colour",entry.tint)
	paint.set_shader_parameter(&"coast",Color(Blueprint.Biome.PALETTES[plan.biome].leaf))
	paint.set_shader_parameter(&"phase",plan.phase)
	if source: paint.set_shader_parameter(&"grain",source.get_shader_parameter(&"grain"))
	for part in plan.sections:
		var mesh := load(ART+part.key+".res") as ArrayMesh
		var frame := MeshInstance3D.new()
		frame.name = part.key.to_pascal_case()
		frame.mesh = mesh
		frame.transform = part.pose
		frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		# Keep fine ribs at gallery distance. At a kilometre the whole
		# port is roughly 120 px high on a 960x540 flight view.
		frame.lod_bias = .41 if part.reach>4000. else .29
		frame.visibility_range_end = part.reach
		frame.visibility_range_end_margin = part.reach*.048
		frame.custom_aabb = mesh.get_meta(&"swept")
		frame.material_override = paint
		add_child(frame)
		if part.key=="lookout":
			_shell = frame
			_shell.visible = not _open
