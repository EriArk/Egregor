# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Low, broken basalt collars on the measured ground. Steam and cinders
## share the mouths; the effect has no lights, collision or damage volume.
const Survey := preload("terrain.gd")
const FieldNoise := preload("../field_noise.gd")
var vapour := ShaderMaterial.new()
var sources := PackedVector3Array()

func _init(parent: Node3D, land: Survey, sites: PackedVector3Array) -> void:
	for i in sites.size():
		if i != 2 and i != 4: sources.append(sites[i])
	if sources.is_empty(): return
	var rng := RandomNumberGenerator.new()
	rng.seed = land.seed_id + 2653
	var collars := MultiMesh.new()
	collars.transform_format = MultiMesh.TRANSFORM_3D
	collars.mesh = load("res://assets/shorelife/vent.res")
	collars.use_colors = true
	collars.instance_count = sources.size()
	# Fit the skirt to the local grade; the column always rises vertically.
	for i in sources.size():
		var at := sources[i]
		var p := Vector2(at.x,at.z)
		var dx := land.ground(p-Vector2.RIGHT) - land.ground(p+Vector2.RIGHT)
		var dz := land.ground(p-Vector2.DOWN) - land.ground(p+Vector2.DOWN)
		# A missing edge triangle cannot define the local normal.
		var up := Vector3(dx,2.,dz).normalized() if is_finite(dx) and is_finite(dz) else Vector3.UP
		var bank := Basis(Quaternion(Vector3.UP, up))
		var size := rng.randf_range(.71,1.16)
		var pose := bank * Basis(Vector3.UP, rng.randf()*TAU)
		collars.set_instance_transform(i,Transform3D(pose.scaled(Vector3.ONE*size),at))
		collars.set_instance_color(i,Color.WHITE)
	var rock := MultiMeshInstance3D.new()
	rock.name = "Fumaroles"
	rock.multimesh = collars
	var basalt := ShaderMaterial.new()
	basalt.shader = preload("res://shaders/shorelife_crust.gdshader")
	basalt.set_shader_parameter("eddies", FieldNoise.texture())
	rock.material_override = basalt
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rock.visibility_range_end = 96.
	parent.add_child(rock)
	var tube := CylinderMesh.new()
	tube.height = 1.
	tube.top_radius = 1.
	tube.bottom_radius = 1.
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 14
	tube.rings = 14
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = tube
	group.use_custom_data = true
	group.instance_count = sources.size()
	for j in sources.size():
		group.set_instance_transform(j,Transform3D(Basis.IDENTITY,sources[j]))
		group.set_instance_custom_data(j,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	vapour.shader = preload("res://shaders/shorelife_steam.gdshader")
	vapour.set_shader_parameter("eddies",FieldNoise.texture())
	var steam := MultiMeshInstance3D.new()
	steam.name = "Updraft"
	steam.multimesh = group
	steam.material_override = vapour
	steam.extra_cull_margin = 9.
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.visibility_range_end = 99.
	parent.add_child(steam)
