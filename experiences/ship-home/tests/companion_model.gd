# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Model=preload("res://scripts/companion_model.gd")
var fox
var eye:Camera3D
var stage:MeshInstance3D
var errors:=0
var path:=OS.get_environment("DECK_DEVICE_SHOTS")
var render:=DisplayServer.get_name()!="headless" and not path.is_empty()

func check(was:bool,why:String):
 if not was:
  printerr("FAILED ",why);errors+=1

func _init():call_deferred("session")

func _light(where:Vector3,shade:Color,power:float,drop:=false):
 var source:=DirectionalLight3D.new()
 root.add_child(source)
 source.position=where;source.look_at(Vector3.ZERO)
 source.light_color=shade;source.light_energy=power;source.shadow_enabled=drop
 source.directional_shadow_max_distance=14.

func studio():
 var world:=WorldEnvironment.new()
 root.add_child(world)
 var e:=Environment.new();world.environment=e
 e.background_mode=Environment.BG_COLOR;e.background_color=Color("102435")
 e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 e.ambient_light_color=Color("bfdefa");e.ambient_light_energy=.46
 _light(Vector3(-3,6,5),Color("fff2df"),.89,true)
 _light(Vector3(5,3,-6),Color("81e8ff"),.86)
 _light(Vector3(3,2,3),Color("ffe4bd"),.24)
 stage=MeshInstance3D.new();root.add_child(stage)
 var mesh:=CylinderMesh.new()
 mesh.top_radius=21.;mesh.bottom_radius=21.;mesh.height=.22;stage.position.y=-.11
 stage.mesh=mesh;var mat:=StandardMaterial3D.new()
 mat.albedo_color=Color("284155");mat.roughness=.89;stage.material_override=mat
 eye=Camera3D.new();eye.fov=30.;root.add_child(eye);eye.make_current()
 if render:DirAccess.make_dir_recursive_absolute(path.path_join("coils"))

func shot(tag:String,direction:Vector3,range_m:=7.95,target:=Vector3(0.,1.31,0.)):
 if not render:return
 eye.position=direction.normalized()*range_m+target
 eye.look_at(target)
 for n in 2:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(path.path_join("companion-%s.png"%tag))==OK,tag)

func session():
 var branch:=Node3D.new()
 root.add_child(branch)
 if render:
  studio()
  await process_frame
  await process_frame
  root.world_3d.environment.glow_enabled=false
 fox=Model.new();branch.add_child(fox);fox.build()
 check(fox.rig.get_bone_count()==4*19,"4 flexible arms")
 check(fox.face.roots.size()==4 and fox.face.normals.size()==4 and fox.face.ears.size()==2,"collars and ears")
 for n in 36:fox.animate(1./60.)
 await shot("front",Vector3(.0,.041,1.))
 await shot("profile",Vector3(1.,.034,.017))
 await shot("back",Vector3(.0,.06,-1.))
 await shot("angle",Vector3(.65,.276,1.))
 await shot("top",Vector3(.0,1.,.034),8.1,Vector3(0,1.,-.17))
 if render:stage.hide()
 await shot("below",Vector3(.01,-1.,-.041),8.4,Vector3(0,1.,-.17))
 if render:stage.show()
 for i in 200:
  var old=fox.rig.planted.duplicate()
  var phase=fox.rig.swings.duplicate()
  fox.position.z+=.027
  fox.animate(1./60.)
  var planted:=0
  for a in 4:
   if phase[a]==1. and fox.rig.swings[a]==1.:
    planted+=1
    check(old[a].distance_to(fox.support_frame()*fox.rig.tips[a])<.0001,"stance anchor")
  check(planted>=2,"two contacts in a stride")
 check(fox.rig.presses>=16,"independent steps")
 fox.position=Vector3.ZERO
 fox.focus=Vector2(.64,.4);fox.tilt=-.157;fox.awake=.96
 fox.rig.contact=Vector3(1.968,1.78,.76)
 for i in 70:
  fox.lift=smoothstep(.0,39.,i);fox.reach=smoothstep(29.,66.,i)
  fox.animate(1./60.)
 await shot("point",Vector3(-.69,.233,1.),9.18,Vector3(.375,1.77,0))
 check(fox.face.piston.position.y<-.15 and fox.face.downlight.visible and fox.face.drive.emission_energy_multiplier>0.,"active gravity ring")
 fox.lit=false
 fox.animate(1./60.)
 check(not fox.face.downlight.visible and is_zero_approx(fox.face.drive.emission_energy_multiplier),"lights disabled")
 fox.lit=true
 check(fox.rig.tips[1].distance_to(fox.rig.contact)<.01,"free tip")
 for i in 110:
  fox.reach=1.-smoothstep(.0,24.,i);fox.lift=1.-smoothstep(25.,67.,i)
  fox.rest=smoothstep(65.,100.,i);fox.tilt=0.;fox.focus=Vector2.ZERO;fox.awake=0.
  fox.animate(1./60.)
 await shot("asleep",Vector3(-.72,.371,1.),7.3,Vector3(.0,1.,.0))
 check(is_zero_approx(fox.face.piston.position.y) and not fox.face.downlight.visible and is_zero_approx(fox.face.drive.emission_energy_multiplier),"parked ring")
 for a in 4:check(is_equal_approx(fox.rig.tips[a].y,fox.rig.DIA),"settle")
 if render and OS.get_environment("DECK_COILS")=="1":await sequence()
 print("COMPANION MODEL: ", "PASS" if errors==0 else "FAIL"," · ",fox.rig.presses," support transfers")
 quit(0 if errors==0 else 1)

func sequence():
 # Fixed time, one rendered frame per published frame. Stay in the
 # support plane even while the camera tracks across and behind it.
 fox.position=Vector3(-1.4,0.,-1.)
 fox.rotation.y=.75
 var level:=Vector3(-1.4,0.,-1.)
 for n in 312:
  var t:=n/30.
  fox.rest=1.-smoothstep(.28,1.275,t)
  fox.focus=Vector2(.48*sin(t*1.85),.22+.24*sin(4.1*t))
  fox.awake=smoothstep(.17,.68,t)*(1.-smoothstep(1.52,1.84,t))
  fox.tilt=-.18*fox.awake+.094*sin(1.86*t)
  fox.lift=smoothstep(3.57,4.705,t)*(1.-smoothstep(7.1,8.389,t))
  var walk:=smoothstep(1.34,3.81,t)
  var fly:=smoothstep(4.31,7.52,t)
  var return_to_heel:=smoothstep(8.344,10.231,t)
  fox.rotation.y=.75-fly*1.44
  fox.position=level+Vector3(2.34,0,2.5)*walk+Vector3(-.19,0,1.115)*fly+Vector3(-1.82,0,1.99)*return_to_heel
  fox.reach=smoothstep(5.35,5.96,t)*(1.-smoothstep(6.6,7.027,t))
  fox.look_at_tip=fox.reach>.14
  fox.rig.contact=Vector3(1.968,1.78,.76)
  fox.animate(1./30.)
  var target:Vector3=fox.position+Vector3(.291*fox.reach,1.29+fox.lift*.805,0)
  var angle:=.16+2.97*smoothstep(1.041,4.31,t)+2.675*smoothstep(4.294,6.,t)+.642*smoothstep(7.06,10.399,t)
  eye.position=target+Vector3(sin(angle)*8.62,1.52-.71*fox.lift,cos(angle)*8.62)
  eye.look_at(target)
  await process_frame
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_jpg(path.path_join("coils/%04d.jpg"%n),.973)==OK,"frame")
