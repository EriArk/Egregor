# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Bounded visual effects, independent of visitor count or game economy.
const SPRING = preload("res://market/plaza/shaders/spring.gdshader")
var elapsed := 0.0
var fountain_audio := AudioStreamPlayer3D.new()
var sound_enabled := true
# Both pools meet the authored stone lips. A single instanced tube follows
# the parabolic path from the brass rose to each pool ripple, entirely on GPU.
func _ready() -> void:
	var water_mat := ShaderMaterial.new()
	water_mat.shader=SPRING
	for shape in [Vector2(1.955,.70),Vector2(.795,1.28)]:
		var pool:=MeshInstance3D.new()
		var disk:=CylinderMesh.new()
		disk.top_radius=shape.x;disk.bottom_radius=shape.x;disk.height=.014
		disk.cap_bottom=false;disk.radial_segments=48
		pool.mesh=disk;pool.position.y=shape.y
		pool.material_override=water_mat
		pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pool)
	var mat:=ShaderMaterial.new()
	mat.shader=SPRING;mat.set_shader_parameter("stream",true)
	var tube:=CylinderMesh.new()
	tube.rings=21;tube.radial_segments=6;tube.cap_top=false;tube.cap_bottom=false
	tube.material=mat
	var jets:=MultiMesh.new()
	jets.transform_format=MultiMesh.TRANSFORM_3D;jets.mesh=tube;jets.instance_count=8
	for i in 8:jets.set_instance_transform(i,Transform3D(Basis(Vector3.UP,TAU*i/8),Vector3.ZERO))
	jets.custom_aabb=AABB(Vector3(-2,0,-2),Vector3(4,2.7,4))
	var arcs:=MultiMeshInstance3D.new()
	arcs.multimesh=jets;arcs.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arcs)
	var water: AudioStreamWAV=load("res://market/plaza/assets/audio/fountain.wav")
	water.loop_mode=AudioStreamWAV.LOOP_FORWARD;water.loop_end=water.data.size()/2
	fountain_audio.stream=water;fountain_audio.volume_db=-20;fountain_audio.unit_size=3;fountain_audio.max_distance=18
	add_child(fountain_audio);fountain_audio.position.y=0.8;fountain_audio.play()

func set_sound(enabled: bool, paused := false) -> void:
	sound_enabled=enabled;fountain_audio.stream_paused=not enabled or paused

func scatter_petals(at: Vector3) -> void:
	var quad:=QuadMesh.new()
	quad.size=Vector2(.11,.075)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://market/plaza/shaders/petals.gdshader")
	quad.material=mat
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(at)
	var drift:=MultiMesh.new()
	drift.transform_format=MultiMesh.TRANSFORM_3D;drift.use_custom_data=true
	drift.mesh=quad;drift.instance_count=74
	for i in drift.instance_count:
		var p:=Vector3(rng.randf_range(-5,2),.1,rng.randf_range(-4,4))
		drift.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		drift.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),0))
	drift.custom_aabb=AABB(Vector3(-6,0,-6),Vector3(14,6.2,12))
	var petals:=MultiMeshInstance3D.new()
	petals.position=at;petals.multimesh=drift;petals.visibility_range_end=38
	petals.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(petals)

func _process(delta: float) -> void:
	elapsed+=delta

func stop_sound() -> void:
	# Release the looping playback before the audio server is torn down.
	fountain_audio.stream_paused=false
	fountain_audio.stop()
	fountain_audio.stream=null

func _exit_tree() -> void:
	stop_sound()
