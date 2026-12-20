# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array[String]=[]
var home
func check(ok:bool,reason:String) -> void:
 if not ok:failures.append(reason);push_error(reason)

func press(button:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=button;e.pressed=down;root.push_input(e,true)

func button(code:int,down:bool) -> void:
 var e:=InputEventJoypadButton.new();e.button_index=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()

func stand() -> void:
 button(JOY_BUTTON_A,true);await frames(40);button(JOY_BUTTON_A,false)
 await preload("helm_wait.gd").settle(home.walker)

func frames(n:int) -> void:
 for i in n:await physics_frame

func _initialize() -> void:run.call_deferred()

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.disconnect_host();home.store.directory="user://flight-"+str(Time.get_ticks_usec());home._load_profile("test")
 var w=home.walker;var f=home.flight
 f.guidance.simple=false # The manual flight suite uses HOSAS.
 var desc:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not desc.is_empty():check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(desc))),"Bind SDK pilot")
 home._pause(false);w.position=Vector3(0,0.08,0)
 press(JOY_BUTTON_B);press(JOY_BUTTON_A)
 check(not home.paused and not w.seated,"Face buttons on an empty deck never open Start")
 w.position=Vector3(0,0.08,-2.4);press(JOY_BUTTON_X)
 await preload("helm_wait.gd").settle(w)
 check(w.seated and f.mode==f.Mode.BERTH,"Board at station")
 check(f.air_zones.size()==f.Regions.ISLANDS.size() and f.find_children("Waterfalls","MeshInstance3D",true,false).size()==f.Regions.ISLANDS.size(),"Running water on each open island")
 check(f.find_children("RisingSpray","MultiMeshInstance3D",true,false).size()==f.Regions.ISLANDS.size(),"Spray at all island rims")
 check(f.local_air==0.0 and home.art.field_stars.visible,"Station opens onto the Egregore")
 check(f.find_children("AtmosphereClouds*","MultiMeshInstance3D",true,false).size()==f.Regions.ISLANDS.size(),"Each open sea has spatial cloud banks")
 for zone in f.air_zones:
  var center:=Vector3(zone.x,zone.y,zone.z)
  for heading in [Vector3.BACK,Vector3.UP*f.coast.CLOUD_HEIGHT]:
   var ray:Vector3=heading*f.shell_radius(zone.w)
   f.location=center+ray*1.03;f.sync_view()
   check(f.local_air==0 and f.cloud_cover>0,"Outer cloud precedes daylight")
   f.location=center+ray*0.93;f.sync_view()
   check(f.cloud_cover>0.95 and f.local_air>0 and f.local_air<1,"Canopy is obscured during the sky change")
   f.location=center+ray*0.72;f.sync_view()
   check(f.local_air==1.0 and f.cloud_cover==0.0 and not home.art.field_stars.visible,"Clear air inside the bank")
  var water_area:=0.0;var land_area:=0.0
  for j in f.coast.SEGMENTS:
   var a:float=TAU*j/f.coast.SEGMENTS;var seed_angle:float=f.Regions.ISLANDS[f.island_ids[f.air_zones.find(zone)]][1]
   land_area+=pow(f.coast.headland(a,seed_angle),2)
   water_area+=pow(f.coast.rim(a,seed_angle),2)-pow(f.coast.headland(a,seed_angle),2)
  check(water_area>land_area*5.0,"Surrounding water dominates each island footprint")
 f.reset(0)
 if is_instance_valid(w.skeleton):
  var rig:Skeleton3D=w.skeleton
  for axes in [Vector2.ZERO,Vector2(1,-1),Vector2(-1,1)]:
   for power in [-0.32,1.0]:
    w.steer(axes,power)
    for side in ["L","R"]:
     var wrist:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("hand."+side)).origin)
     var knuckle:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("middle.01."+side)).origin)
     var grip:Vector3=home.art.left_grip.global_position if side=="L" else home.art.right_grip.global_position
     check(wrist.lerp(knuckle,0.76).distance_to(grip)<0.016,"Palm contact throughout stick travel: "+side)
     var lever:Marker3D=home.art.left_grip if side=="L" else home.art.right_grip
     var across:=rig.global_basis*(rig.get_bone_global_pose(rig.find_bone("index.01."+side)).origin-rig.get_bone_global_pose(rig.find_bone("pinky.01."+side)).origin)
     var expected:=lever.global_basis.x if side=="L" else lever.global_basis.y
     check(across.normalized().dot(expected.normalized())>.93,"Knuckles follow handle axis: "+side)
     # The palm anchor alone cannot tell when the thumb cuts through a grip.
     var center:=ShipInterior.BAR_CENTER if side=="L" else ShipInterior.POST_CENTER
     var bar:Node3D=lever.get_parent()
     for digit in ["index","middle","ring","pinky","thumb"]:
      for segment in ["02","03"]:
       var bone:=rig.find_bone(digit+"."+segment+"."+side)
       var joint:=bar.to_local(rig.to_global(rig.get_bone_global_pose(bone).origin))-center
       var away:=joint.z if digit=="thumb" else -joint.z
       check(away>.021,"Fingers and thumb oppose across the grip: "+side+" "+digit+" "+segment)
    var hip:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("pelvis")).origin)
    check(hip.distance_to(home.art.helm_root.to_global(Vector3(0,0.615,0.38)))<0.001,"Hips stay on the seat")
  if w.visual.has_method("react_expression"):
   for cue in [[Vector2.RIGHT,false,false,"focused","angry"],[Vector2.ZERO,true,false,"delighted","happy"],[Vector2.ZERO,true,true,"worried","worried"]]:
    w.pose.watch(w.visual,cue[0],1.,cue[1],cue[2],0. if cue[2] else .7)
    var face:String=cue[3] if w.visual.supports_expression(cue[3]) else cue[4]
    check(w.pose.mood==cue[3] and w.pose.expression==face and w.visual.supports_expression(face),"Pilot reaction to flight "+cue[3])
 for leg in 2:
  if leg==1:
   check(home.dock.visible,"Island services open after landing")
   press(JOY_BUTTON_A)
  press(JOY_BUTTON_B);await stand()
  check(not w.seated and not home.paused,"Stand during powered departure")
  await frames(100)
  check(f.mode==f.Mode.FLYING,"Departure completes with the seat empty")
  check(w.pose.mood=="" and w.pose.glance_time==0.,"Standing clears helm attention")
  press(JOY_BUTTON_X);await preload("helm_wait.gd").settle(w);check(w.seated,"Retake helm in flight")
  check(home.exterior.hover_amount==0,"Hover field shortens after departure")
  press(JOY_BUTTON_START);var stopped:Vector3=f.location;var field_phase:float=home.exterior.cycle
  var water_phase:float=f.coast.clock
  Input.action_press("throttle_up");await frames(12);Input.action_release("throttle_up")
  check(f.location==stopped and f.throttle==0,"Pause freezes throttle and travel")
  check(f.coast.clock==water_phase,"Pause freezes water and rising mist together")
  check(home.exterior.cycle==field_phase,"Suspended ring animation while paused")
  press(JOY_BUTTON_A)
  # Fly toward the other berth using exactly the normal throttle and brake actions.
  Input.action_press("throttle_up");await frames(85);Input.action_release("throttle_up")
  check(home.exterior.drive_power>0.9,"Aft exhaust responds to forward throttle")
  var flight_frames:=ceili(f.BERTHS[0].distance_to(f.BERTHS[1])/22.0*60.0)+180
  for i in flight_frames:
   if f.location.distance_to(f.BERTHS[f.destination])<18:break
   await physics_frame
  if leg==0:
   f.avionics.select(1);f.attitude=f.attitude.rotated(Vector3.FORWARD,0.55)
   check(f.clearance().is_empty(),"Island accepts an off-axis moving ship at the selected pad")
   press(JOY_BUTTON_B);check(home.instruments.page=="Landing" and f.mode==f.Mode.FLYING,"Select the approach before capture")
   press(JOY_BUTTON_B);check(f.mode==f.Mode.LANDING and f.destination==1,"East button captures the local island")
   await stand();check(not w.seated and not home.paused,"Stand while the landing assist flies")
   await frames(620)
   press(JOY_BUTTON_X);await preload("helm_wait.gd").settle(w);check(w.seated,"Retake helm at island")
  else:
   f.avionics.select(0)
   press(JOY_BUTTON_B);check(f.mode==f.Mode.FLYING and f.avionics.permit==0,"First A requests the station pad")
   press(JOY_BUTTON_B);check(home.instruments.page=="Landing","A offers the cleared approach")
   press(JOY_BUTTON_B);check(f.mode==f.Mode.LANDING,"Confirm the approach")
   await frames(12);var before:Vector3=f.location
   press(JOY_BUTTON_B);check(f.mode==f.Mode.FLYING and f.location==before,"Abort without teleporting")
   press(JOY_BUTTON_B);press(JOY_BUTTON_B);await frames(620)
  check(f.mode==f.Mode.BERTH and f.berth==(1-leg),"Arrive and settle at destination")
  check(is_equal_approx(f.local_air,float(1-leg)),"Settled sky follows the actual berth on both legs")
  check(home.exterior.hover_amount==1 and home.exterior.drive_power==0,"Landing restores full hover and idle exhaust")
  var store:=ShipLayoutStore.new();store.directory=home.store.directory;store.load_home("test")
  check(store.berth==f.berth,"Restore most recently landed berth")
 await stand();check(not w.seated and w.camera.current,"Leave chair after arrival")
 f.interact();f.tick(2,Vector2.ZERO,0,0,Vector2.ZERO,false)
 for i in 20:f.tick(1.0/60,Vector2(0.7,0.4),0.6,0,Vector2(1,0.8),false)
 check(not f.attitude.is_equal_approx(Basis.IDENTITY) and f.velocity.length()>0.5,"Attitude and translations respond")
 f.reset(0);f.interact();f.tick(2,Vector2.ZERO,0,0,Vector2.ZERO,false)
 for i in 200:f.tick(1.0/60,Vector2.ZERO,0,0,Vector2.DOWN,false)
 check(f.location.y>=f.GROUND_Y+2.7-0.001,"Hull cannot pass through landing platform")
 exercise_station_approaches(f)
 exercise_island_approaches(f)
 await exercise_triggers()
 exercise_cluster_flight(f)
 exercise_field_lights(f)
 print("SHIP FLIGHT: ","PASSED" if failures.is_empty() else failures);quit(0 if failures.is_empty() else 1)

func exercise_field_lights(f) -> void:
 var streams=home.art.field_streams
 var rim=home.exterior.field_rim
 var lamp=home.art.field_lamp
 f.reset(0)
 f.mode=f.Mode.FLYING
 var points:PackedVector3Array=streams.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 f.location=points[64*streams.ACROSS]*streams.KM+Vector3.DOWN*1350.
 f.sync_view()
 home._field_reflections()
 check(rim.visible and lamp.visible and lamp.light_color==rim.light_color,"Paired reflections at crossing")
 check(lamp.light_cull_mask==home.Exterior.CABIN_LAYER and rim.light_cull_mask==home.Exterior.OWNER_HULL_LAYER,"Reflections confined to ship")
 var pos:Vector3=rim.position
 f.attitude=f.attitude.rotated(Vector3.UP,PI)
 home._field_reflections()
 check(not rim.position.is_equal_approx(pos),"Turning moves the highlight")
 f.avionics.transit=.5
 home._field_reflections()
 check(not lamp.visible and not rim.visible,"No old crest during jump")
 f.avionics.transit=0.
 f.local_air=1.
 home._field_reflections()
 check(not lamp.visible and not rim.visible,"Atmosphere blocks the light")
 f.local_air=0.
 home._field_reflections()
 check(lamp.visible and rim.visible,"Reacquire crest")
 streams.hide()
 home._field_reflections()
 check(not lamp.visible and not rim.visible and is_equal_approx(home.exterior.hull_key.light_energy,home.Exterior.HULL_FILL),"Nearby fibres off resets both views")
 streams.show()
 f.mode=f.Mode.BERTH
 home._field_reflections()
 check(not lamp.visible and not rim.visible,"No field lamp while berthed")

func exercise_cluster_flight(f) -> void:
 var a=f.avionics
 f.reset(1);f.interact();f.tick(1.6,Vector2.ZERO,0,0,Vector2.ZERO,false)
 a.navigate_to(8)
 for i in 600:f.tick(1.0/30,Vector2.ZERO,0,0,Vector2.DOWN,false)
 var overhead:Vector3=f.BERTHS[3]+Vector3.UP*130
 f.attitude=Basis.looking_at(overhead-f.location)
 a.toggle_cruise()
 var elapsed:=0.0
 while f.location.distance_to(overhead)>190 and elapsed<300:
  f.tick(1.0/30,Vector2.ZERO,0,1,Vector2.ZERO,false)
  elapsed+=1.0/30
 check(elapsed>165 and elapsed<185 and f.location.distance_to(overhead)<190,"Cruise covers Echo Orchard to Table Isle in about three minutes")
 check(f.destination==3 and a.target==8 and a.fuel>65,"Cruise route keeps the destination and uses affordable fuel")
 print("Echo Orchard to Table Isle · cruise seconds ",snappedf(elapsed,.1))
 f.reset(0);f.interact();f.tick(1.6,Vector2.ZERO,0,0,Vector2.ZERO,false)
 # Start the drive beyond the station mass shadow, with full fuel.
 f.location=Vector3(0,10,165);f.sync_view();a.fuel=100
 check(a.Regions.passage(0,2)==[1,2] and a.Regions.passage(2,0)==[1,0],"Opposite clusters require a stop in Prism in both directions")
 a.route=2;a.jump()
 check(a.charge==0,"Drive rejects an out-of-range leg even if selected directly")
 a.plot(12)
 for leg in [1,2]:
  check(a.route==leg and a.arrival_target==12,"Plotted route exposes only the next reachable cluster")
  if leg==2:
   a.fuel=21;a.jump();check(a.charge==0 and a.route==2,"Insufficient fuel cannot skip the second crossing")
   a.fuel=78
  f.attitude=Basis.looking_at(a.jump_axis())
  a.jump()
  for i in ceili((3.5+a.SHIFT_TIME)*30):f.tick(1.0/30,Vector2.ZERO,0,0,Vector2.ZERO,false)
  check(a.sector==leg and absf(a.fuel-(100-22*leg))<.01,"One crossing consumes exactly one leg of fuel")
 check(a.route==-1 and a.target==12 and f.destination==5,"Second crossing selects the garden landing pad")
 f.reset(5)
 check(a.sector==2 and f.local_air>.99,"Reloading Cinder Garden restores its cluster and atmosphere")

func axis_event(axis:int,value:float) -> void:
 var event:=InputEventJoypadMotion.new()
 event.device=1;event.axis=axis;event.axis_value=value
 Input.parse_input_event(event);Input.flush_buffered_events()

func exercise_triggers() -> void:
 var f=home.flight
 f.reset(0);home.walker.position=Vector3(0,0.08,-2.4);home.walker.sit()
 f.interact();await frames(100)
 f.location+=Vector3.UP*100
 axis_event(JOY_AXIS_TRIGGER_LEFT,0.7);await frames(80)
 check(f.velocity.length()>7 and f.throttle>0.4 and f.throttle<0.8,"Analog L2 forward")
 button(JOY_BUTTON_LEFT_SHOULDER,true);await frames(35)
 check(f.throttle<0,"L1 reverses held L2")
 button(JOY_BUTTON_LEFT_SHOULDER,false);await frames(30)
 check(f.throttle>0,"Releasing L1 restores forward thrust")
 axis_event(JOY_AXIS_TRIGGER_LEFT,0);button(JOY_BUTTON_RIGHT_SHOULDER,true);await frames(100)
 check(f.velocity.is_zero_approx(),"R1 brakes")
 button(JOY_BUTTON_RIGHT_SHOULDER,false)
 axis_event(JOY_AXIS_LEFT_X,0.55);axis_event(JOY_AXIS_LEFT_Y,-0.85);await frames(62)
 check(f.velocity.x>1 and f.velocity.y>f.velocity.x and f.attitude.is_equal_approx(Basis.IDENTITY),"LS strafes and lifts proportionally without rotating")
 axis_event(JOY_AXIS_LEFT_X,0);axis_event(JOY_AXIS_LEFT_Y,0)
 axis_event(JOY_AXIS_RIGHT_X,0.7);axis_event(JOY_AXIS_RIGHT_Y,-0.4);await frames(18)
 check(f.turn_rate.z< -0.2 and f.turn_rate.x>0.1 and absf(f.turn_rate.y)<0.01,"RS rolls and pitches nose up")
 button(JOY_BUTTON_LEFT_SHOULDER,true);await frames(40)
 check(absf(f.turn_rate.z)<0.01 and f.turn_rate.y< -0.2,"L1 swaps roll for yaw")
 axis_event(JOY_AXIS_RIGHT_X,0);axis_event(JOY_AXIS_RIGHT_Y,0);button(JOY_BUTTON_LEFT_SHOULDER,false)
 press(JOY_BUTTON_A);await frames(120)
 check(home.walker.seated and f.attitude.y.dot(Vector3.UP)>0.99,"B tap levels without leaving")
 press(JOY_BUTTON_BACK);check(f.avionics.cruise,"Select engages cruise")
 press(JOY_BUTTON_BACK);check(not f.avionics.cruise,"Select leaves cruise")
 press(JOY_BUTTON_LEFT_STICK);check(f.avionics.boost>0,"L3 boosts")
 f.avionics.boost=0
 press(JOY_BUTTON_Y);check(f.avionics.deployed,"North X deploys")
 var group:int=f.avionics.group
 button(JOY_BUTTON_LEFT_SHOULDER,true);press(JOY_BUTTON_Y)
 check(f.avionics.deployed and f.avionics.group!=group,"L1 + X only switches group")
 f.avionics.select(f.avionics.Regions.JACKAL)
 button(JOY_BUTTON_LEFT_SHOULDER,false);press(JOY_BUTTON_Y)
 check(not f.avionics.deployed,"North X stows")
 f.avionics.plot();f.attitude=Basis.looking_at(f.avionics.jump_axis())
 f.location=f.BERTHS[0]+Vector3.UP*180;f.sync_view()
 button(JOY_BUTTON_LEFT_SHOULDER,true);press(JOY_BUTTON_BACK)
 check(f.avionics.charge>0 and not f.avionics.cruise,"L1 + Select starts plotted jump")
 press(JOY_BUTTON_BACK);button(JOY_BUTTON_LEFT_SHOULDER,false)
 check(f.avionics.charge==0,"Cancel jump charge")
 await stand();check(not home.walker.seated and not home.paused,"Hold B leaves an airborne helm")
 var orientation:Basis=f.attitude
 axis_event(JOY_AXIS_LEFT_X,1);axis_event(JOY_AXIS_TRIGGER_RIGHT,1);await frames(80)
 check(f.velocity.is_zero_approx() and orientation.is_equal_approx(f.attitude),"Cabin movement cannot steer or accelerate an empty helm")
 axis_event(JOY_AXIS_LEFT_X,0);axis_event(JOY_AXIS_TRIGGER_RIGHT,0)

func exercise_island_approaches(f) -> void:
 var sites_checked:=0
 for site in f.BERTHS.size():
  var id:int=f.Regions.BERTH_CONTACT[site]
  if f.Regions.CONTACTS[id].kind!="island":continue
  var approaches:=0
  for heading in 8:
   f.reset(site);f.mode=f.Mode.FLYING;f.avionics.select(id)
   var angle:=TAU*heading/8.0
   f.location=f.BERTHS[site]+Vector3(cos(angle)*65,15,sin(angle)*65)
   if f.hits_island(f.location) or f.hits_structure(f.location,f.location):continue
   f.attitude=Basis(Vector3.FORWARD,0.5);f.velocity=Vector3(6,-2,-19)
   f.interact()
   check(f.mode==f.Mode.LANDING,"Acquire "+f.NAMES[site])
   var clear_path:=true
   for frame in 360:
    if f.mode!=f.Mode.LANDING:break
    var previous:Vector3=f.location
    f.tick(1.0/30,Vector2.ZERO,0,0,Vector2.ZERO,false)
    if f.hits_island(f.location) or f.hits_structure(previous,f.location):clear_path=false
   check(clear_path and f.mode==f.Mode.BERTH and f.berth==site,"Clear approach: "+f.NAMES[site]+" / "+str(heading))
   approaches+=1
  check(approaches>0,"Reachable pad: "+f.NAMES[site]);sites_checked+=1
 check(sites_checked==f.Regions.ISLANDS.size(),"Every open island accepts assisted landings")

func exercise_station_approaches(f) -> void:
 for site in f.BERTHS.size():
  var id:int=f.Regions.BERTH_CONTACT[site]
  if f.Regions.CONTACTS[id].kind!="station":continue
  f.reset(site);f.mode=f.Mode.FLYING;f.avionics.select(id)
  f.location=f.BERTHS[site]+Vector3.UP*851
  f.interact();check(f.avionics.permit==-1,"Permission denied beyond 850 m")
  f.location.y-=1;f.interact();check(f.avionics.permit==id and f.mode==f.Mode.FLYING,"Permission at 850 m")
  f.location=f.BERTHS[site]+Vector3(22,25,20)
  f.assisted=false;f.interact();check(f.mode==f.Mode.FLYING,"Manual docking needs a precise approach")
  f.assisted=true;f.interact();check(f.mode==f.Mode.LANDING,"Station assist captures "+f.NAMES[site])
  for frame in 410:
   if f.mode!=f.Mode.LANDING:break
   var before:Vector3=f.location;f.tick(1.0/30,Vector2.ZERO,0,0,Vector2.ZERO,false)
   check(not f.hits_structure(before,f.location),"Station glide clears structures")
  check(f.mode==f.Mode.BERTH and f.berth==site,"Touch down at selected station")
  f.mode=f.Mode.FLYING;f.avionics.select(id);f.avionics.hail()
  f.location=f.BERTHS[site]+Vector3.UP*4;f.assisted=false;f.interact()
  check(f.mode==f.Mode.LANDING and not f.assisted_approach,"Manual final settle")
  f.tick(2,Vector2.ZERO,0,0,Vector2.ZERO,false)
  check(f.mode==f.Mode.LANDING and absf(f.location.y-f.BERTHS[site].y-4.)<.015,"Manual stays under pilot control")
  for i in 180:
   if f.mode!=f.Mode.LANDING:break
   f.tick(1./30.,Vector2.ZERO,0,0,Vector2(0,-1),false)
  check(f.mode==f.Mode.BERTH and f.berth==site,"Pilot descends to the four landing contacts")
  f.assisted=true
