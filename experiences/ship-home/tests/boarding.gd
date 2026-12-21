# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var home
var errors:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why);push_error(why)
func frames(n:int) -> void:
 for i in n:await physics_frame
func press(button:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=button;event.pressed=down
  root.push_input(event,true)
func xy() -> Vector2:return Vector2(home.walker.position.x,home.walker.position.z)
func walk_to(place:Vector2) -> void:
 var keys=["walk_left","walk_right","walk_forward","walk_back"]
 for i in 480:
  var gap:=place-xy()
  if gap.length()<0.085:break
  var step:=gap.normalized()
  for k in 4:
   var strength:float=[-step.x,step.x,-step.y,step.y][k]
   if strength>0:Input.action_press(keys[k],strength)
   else:Input.action_release(keys[k])
  await physics_frame
 for k in keys:Input.action_release(k)
 await frames(12)
 check(xy().distance_to(place)<0.40,"Walk to "+str(place)+"; reached "+str(home.walker.position))
func sees(camera:Camera3D,meshes:Array,expected:bool) -> bool:
 if meshes.is_empty():return false
 for mesh:GeometryInstance3D in meshes:
  if bool(camera.cull_mask & mesh.layers)!=expected:return false
 return true

func capture(label:String) -> void:
 var dir:=OS.get_environment("SHIP_CAPTURE_DIR")
 if dir.is_empty():return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(dir+"/"+label+".png")==OK,"Save screenshot")
func _initialize() -> void:run.call_deferred()
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.disconnect_host()
 home.store.directory="user://boarding-"+str(Time.get_ticks_usec());home._load_profile("test");home._pause(false)
 if not OS.get_environment("SHIP_TEST_DESCRIPTOR").is_empty():
  home.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR"))))
 var w=home.walker;var f=home.flight
 var spectator_view:=SubViewport.new();root.add_child(spectator_view)
 spectator_view.world_3d=root.world_3d if root.world_3d else home.get_world_3d()
 var spectator:=Camera3D.new();spectator_view.add_child(spectator)
 var hull=home.exterior.find_children("*","MeshInstance3D",true,false)
 var cabin=home.cabin.find_children("*","MeshInstance3D",true,false)
 for camera in [w.camera,w.pilot_camera,home.fitting.camera]:
  check(sees(camera,cabin,true) and sees(camera,hull,false),"Owner's aboard camera sees private cabin")
 check(sees(spectator,hull,true) and sees(spectator,cabin,false),"Independent outside camera sees the owner ship")
 var other=home.ExteriorScene.instantiate();home.add_child(other)
 var other_meshes=other.find_children("*","MeshInstance3D",true,false)
 check(other_meshes.size()==1 and sees(w.pilot_camera,other_meshes,true),"Other ship loads the shared hull")
 check(other.gravity.multimesh.instance_count==16 and other.exhaust.multimesh.instance_count==2,"Four ring streams and two drives")
 for body in home.exterior.find_children("*","PhysicsBody3D",true,false):
  check((body.collision_layer & f.WALK_LAYER)==0,"No landing feet block the pad")
 var mounts:Array[Vector3]=[]
 for i in 4:
  var mount:Vector3=other.to_local(other.get_node("Hull").find_child(other.EMITTERS[i],true,false).global_position)
  check(Vector2(mount.x,mount.z-0.26).length()>5.4,"Emitter at the rim")
  for previous in mounts:check(previous.distance_to(mount)>7,"Independent corner mounts")
  mounts.append(mount)
 check(sees(spectator,[home.exterior.gravity,home.exterior.exhaust],true) and sees(w.camera,[home.exterior.gravity,home.exterior.exhaust],false),"Exterior effects follow the hull visibility")
 other.set_propulsion(0,1)
 check(other.ring_material.get_shader_parameter("travel")<1.1 and other.plume_material.get_shader_parameter("power")==1.0,"Cruise field and full thrust")
 check(home.exterior.ring_material.get_shader_parameter("travel")>3.7 and home.exterior.drive_power==0,"Independent berth effects")
 check(other.find_children("*","PhysicsBody3D",true,false).is_empty(),"Observer representation requires no cabin physics")
 other.queue_free()
 for site in 2:
  f.reset(site);home.message_time=0
  w.position=Vector3(ShipInterior.LIFT.x,0.09,ShipInterior.LIFT.y);w.yaw=0
  await frames(8);press(JOY_BUTTON_X);await frames(120)
  check(home._station()=="lift" and not home.outside,"Original lift still serves the service deck")
  if site==0 and not OS.get_environment("SHIP_CAPTURE_DIR").is_empty():
   w.yaw=-0.68;w.pitch=-0.24;await frames(12);await capture("two-lifts");w.yaw=0
  if site==0:
   for id in ["cargo","economiser","capacitor"]:
    var deck=home.studio.service
    var rack:Node3D=deck.cargo if id=="cargo" else deck.sockets
    var at:Vector3=deck.targets[id]+rack.basis.z*0.54
    await walk_to(Vector2(at.x,at.z))
    check(home._station()==id,"Walk from lift to "+id)
  await walk_to(home.studio.EXIT_CENTER)
  check(home._station()=="dock_lift","Separate physical exit lift")
  if site==0:await capture("service-lift")
  press(JOY_BUTTON_X);await frames(25)
  press(JOY_BUTTON_START);var height:float=home.studio.exit_lift.position.y;await frames(8)
  check(home.riding and home.studio.exit_lift.position.y==height,"Pause during disembarkation")
  press(JOY_BUTTON_START);await frames(36)
  check(home.riding and home.viewing_exterior and sees(w.camera,hull,true) and sees(w.camera,cabin,false),"Owner switches while descending")
  check(sees(spectator,hull,true) and sees(spectator,cabin,false),"Observer stays outside during a transfer")
  await frames(84)
  check(is_equal_approx(f.local_air,float(site)),"Disembarkation retains the local sky")
  check(home.outside and w.is_on_floor() and absf(w.position.y-f.GROUND_Y)<0.12,"Lands on "+f.NAMES[site])
  check(home._station()=="dock_lift" and not home.riding,"Exterior reboarding prompt")
  # The current Lantern gangway continues east on z=.05 beyond the pad.
  var away:=Vector2(9.75,.05) if site==0 else Vector2(-10.5,0)
  await walk_to(away)
  check(w.is_on_floor() and absf(w.position.y-f.GROUND_Y)<0.12 and home._station()=="","Walk beyond landing circle at "+f.NAMES[site])
  w.yaw=PI*0.5 if site==0 else -PI*0.5;w.pitch=0.19
  Input.action_press("walk_forward");await frames(8);Input.action_release("walk_forward")
  await frames(20);await capture("station" if site==0 else "orchard")
  w.yaw=0;w.pitch=-0.18
  await walk_to(home.studio.EXIT_CENTER)
  press(JOY_BUTTON_X);await frames(59)
  check(home.riding and not home.viewing_exterior and sees(w.camera,hull,false) and sees(w.camera,cabin,true),"Cabin restores during ascent")
  await frames(61)
  check(not home.outside and home._station()=="dock_lift" and absf(w.position.y-ShipInterior.LOWER_Y)<0.12,"Reboard service room")
  await walk_to(ShipInterior.LIFT);press(JOY_BUTTON_X);await frames(120)
  check(absf(w.position.y)<0.12 and home._station()=="lift","Return to cabin")
 w.position=home.studio.exit_lift.position+Vector3.UP*0.05
 for mode in [f.Mode.FLYING,f.Mode.DEPARTING,f.Mode.LANDING]:
  f.mode=mode;press(JOY_BUTTON_B);check(not home.riding and home._station()=="","Exterior interlock")
 f.reset(0);press(JOY_BUTTON_X);await frames(60);home._load_profile("other");await frames(8)
 check(not home.riding and not home.outside and not w.stationary and absf(w.position.y)<0.15,"Profile switch interrupts ride and restores cabin")
 cabin=home.cabin.find_children("*","MeshInstance3D",true,false)
 check(not home.viewing_exterior and not home.lift_shutter.visible and sees(w.camera,cabin,true),"Profile change clears the transition")
 spectator_view.queue_free()
 print("SHIP BOARDING: ","PASSED" if errors.is_empty() else errors);quit(0 if errors.is_empty() else 1)
