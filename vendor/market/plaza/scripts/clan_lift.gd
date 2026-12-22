# SPDX-License-Identifier: GPL-3.0-or-later
extends AnimatableBody3D
## Each visitor operates their own carriage. No construction writes per trip.
const Loft=preload("ground_loft.gd")
var riding:=false
var upper:=false
var motion:Tween
var light:StandardMaterial3D

func mount(model:Node3D,island:bool) -> void:
	model.add_child(self)
	sync_to_physics=false
	position=Loft.PAD
	var hit:=CollisionShape3D.new()
	var floor_shape:=CylinderShape3D.new()
	floor_shape.radius=.99;floor_shape.height=.14
	hit.shape=floor_shape;hit.position.y=-.063;add_child(hit)
	light=StandardMaterial3D.new()
	light.albedo_color=Color("ffd680" if island else "7efaff")
	light.emission_enabled=true;light.emission=light.albedo_color
	var deck:=StandardMaterial3D.new();deck.albedo_color=Color("733d2a" if island else "263b53")
	for i in 3:
		var part:=MeshInstance3D.new()
		if i==0:
			var drum:=CylinderMesh.new()
			drum.top_radius=1.;drum.bottom_radius=.94;drum.height=.15
			part.mesh=drum;part.position.y=-.075;part.material_override=deck
		else:
			var band:=TorusMesh.new()
			band.ring_segments=6;band.rings=32
			band.outer_radius=.94 if i==1 else .52
			band.inner_radius=band.outer_radius-.048
			part.mesh=band;part.material_override=light
		add_child(part)

func available(feet:Vector3) -> bool:
	var p:=get_parent_node_3d().to_local(feet)-Loft.PAD
	if absf(p.z)>1.03 or p.x< -1.67 or p.x>.82:return false
	if minf(absf(p.y),absf(p.y-Loft.H))>.32:return false
	upper=p.y>1.
	position.y=Loft.H if upper else 0.
	return true

func travel(pilot,finish:Callable) -> void:
	if riding or not available(pilot.global_position):return
	riding=true
	pilot.set_controls(false)
	pilot.set_physics_process(false)
	var from:=global_position
	var to:=from+Vector3.UP*(-Loft.H if upper else Loft.H)
	var start:Vector3=pilot.global_position
	var offset:Vector3=pilot.rig.global_position-start
	motion=create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	motion.tween_method(func(t:float):
		var f:=smoothstep(.2,1.,t)
		global_position=from.lerp(to,f)
		pilot.global_position=start.lerp(global_position+Vector3.UP*.03,smoothstep(0.,.2,t))
		pilot.rig.global_position=pilot.global_position+offset
		light.emission_energy_multiplier=1.+sin(PI*f)*2.
	,0.,1.,1.75)
	motion.tween_callback(func():
		riding=false
		finish.call()
	)
