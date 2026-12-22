# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Set SHIP_SPATIAL_REEL=1 and use --write-movie at 30 fps for the stereo walk.
var demo:=OS.get_environment("SHIP_SPATIAL_REEL")=="1"
var mix
var soundscape
var f
var plant

func cue(label:String) -> void:
 print("CUE ",Engine.get_frames_drawn()," ",label)

func job(key:String) -> void:
 var jobs:={}
 if key!="":jobs[key]={}
 h.avatar_client.inventory={"queue":{"ready":{},"running":jobs}}
 plant.workshop_status(h.fabricator)

func pilot(count:int) -> void:
 var poses:={};var roster:={};var stamps:={}
 var p:Vector3=f.location-f.Regions.ORIGINS[f.avionics.sector]
 for i in count:
  var who:=str(i)
  poses[who]=[1,p.x+16+i*12,p.y,p.z-10,0.,0.,0.,1.,35.,0.,0.]
  roster[who]=who;stamps[who]=Time.get_ticks_msec()
 f.traffic.sync_pilots(poses,roster,stamps)
 f.traffic.update_models()

func cross_cockpit(body:Node3D,side:float) -> void:
 var anchor:Vector3=soundscape.ears.global_position
 for tick in 151:
  var target:=anchor+Vector3(side*lerpf(-110.,110.,tick/150.),0,-15)
  if side>0:
   var p:Vector3=f.traffic.to_local(target)-f.Regions.ORIGINS[f.avionics.sector]
   var row:=[1,p.x,p.y,p.z,0.,0.,0.,1.,44.,0.,0.]
   # Backdate samples to keep timestamps unique even when fixed-fps outruns real time.
   f.traffic.sync_pilots({"0":row},{"0":"Pilot"},{"0":Time.get_ticks_msec()-150+tick})
   f.traffic.update_models()
  else:body.global_position=target
  await frames(2)
  if tick==42 or tick==120:
   var i:int=soundscape.nearby.find(body)
   check(i>=0,"Moving hull selected")
   if i<0:continue
   var player:AudioStreamPlayer3D=soundscape.flybys[i]
   print("HULL ",tick," x ",body.global_position.x," pitch ",player.pitch_scale)
   check(player.playing and player.global_position.distance_to(body.global_position)<3.,"Follow hull")
   check(player.pitch_scale>1.04 if tick==42 else player.pitch_scale<.96,"Pitch follows range rate")

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-spatial-"+str(Time.get_ticks_usec())
 h._load_profile("mix-"+str(Time.get_ticks_usec()));h._pause(false)
 w=h.walker;r=h.echoes;mix=h.sound;f=h.flight;plant=h.studio.machines;soundscape=mix.spatial
 mix.enabled=true
 var settings:Dictionary=h.preferences.values.duplicate()
 settings.Music=0;mix.configure(settings)
 h.process_mode=Node.PROCESS_MODE_DISABLED
 w.camera.make_current();w.pivot.rotation=Vector3.ZERO
 for plume in f.avionics.traffic_plumes.values():plume.set_power(0.)
 w.position=Vector3(-1.85,.05,1.78)
 await frames(6)
 check(soundscape.ears.is_current() and soundscape.ears.global_position.is_equal_approx(w.pivot.global_position),"Listen at walker, not chase camera")
 check(not soundscape.carriage.playing and not soundscape.drum.playing,"Idle workshop")
 cue("printer left");job("material.Empty")
 for i in 150:
  if i==60:cue("turn")
  if i==90:cue("printer right")
  w.pivot.rotation.y=PI*smoothstep(60.,90.,i)
  h.studio.toolhead.position.x=.26*sin(i*.07)
  await frames(2)
  if i==30 or i==110:
   var source:AudioStreamPlayer3D=soundscape.carriage
   check(source.playing and not soundscape.drum.playing,"Print job only")
   check((soundscape.ears.to_local(source.global_position).x<0.)==(i==30),"Side changes on turn")
 job("");await frames(28)
 check(not soundscape.carriage.playing,"No print tail")
 cue("refinery left");job("pigment.rose")
 w.pivot.rotation.y=0;w.position=Vector3(-2.9,.05,1.56)
 await frames(150 if demo else 25)
 check(soundscape.drum.playing and not soundscape.carriage.playing,"Refinery only")
 job("");await frames(25)
 cue("aquarium right");w.position=Vector3(2.75,.05,1.95)
 await frames(205 if demo else 25)
 check(soundscape.filter.playing and not soundscape.drum.playing,"Aquarium filter")
 cue("lower deck")
 w.global_position=plant.rotors[0].global_position+Vector3(.85,-1.15,-.4)
 plant.rpm=180.
 await frames(160 if demo else 30)
 check(not soundscape.filter.playing and soundscape.motors[0].playing,"Deck isolation")
 plant.rpm=0.;await frames(20)
 check(not soundscape.motors[0].playing,"Stopped pump")
 w.sit();f.mode=f.Mode.FLYING;f.attitude=Basis.IDENTITY;f.sync_view()
 await frames(32)
 check(soundscape.ears.global_position.is_equal_approx(w.pilot_camera.global_position),"Listen in pilot seat")
 cue("peer left to right")
 pilot(1)
 await cross_cockpit(f.traffic.models["pilot/0"],1.)
 f.traffic.clear_pilots();await frames(30)
 check(soundscape.nearby.count(null)==3,"Disconnect removes sound")
 cue("local right to left")
 var a=f.avionics
 var id:int=a.traffic_plumes.keys()[0]
 var hull:Node3D=a.bodies[id]
 hull.show();a.traffic_plumes[id].set_power(.62)
 await cross_cockpit(hull,-1.)
 hull.global_position=soundscape.ears.global_position+Vector3.LEFT*12
 a.traffic_plumes[id].set_power(0.);await frames(36)
 check(soundscape.nearby.count(null)==3,"Berthed hull silent")
 if not demo:
  pilot(5);await frames(35)
  check(soundscape.nearby.size()==3 and soundscape.nearby.count(null)==0,"Bounded voices")
  check(not f.traffic.models["pilot/4"] in soundscape.nearby,"Farther peer skipped")
  settings.Ambience=0;mix.configure(settings);await frames(42)
  for voice in soundscape.flybys:check(not voice.playing,"Ambience mutes nearby ships")
  settings.Ambience=80;mix.configure(settings);await frames(28)
  check(soundscape.nearby.count(null)==0,"Restored volume")
  for peer in f.traffic.live_ids:f.traffic.live_ids[peer]=Time.get_ticks_msec()-2000
  await frames(35)
  check(soundscape.nearby.count(null)==3,"Expired pilot poses fall quiet")
  pilot(1);await frames(22)
  check(soundscape.nearby.count(null)==2,"Fresh pilot pose audible again")
  a.transit=1.;await frames(35)
  check(soundscape.nearby.count(null)==3,"Jump clears voices")
 print("SPATIAL AUDIO ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 if DisplayServer.get_name()=="headless":OS.delay_msec(120)
 await process_frame;quit(int(not errors.is_empty()))
