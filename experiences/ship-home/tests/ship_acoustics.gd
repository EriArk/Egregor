# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Real cabin acoustics with a removable test partition, both lifts and a port visit.
const Art=preload("res://scripts/interior.gd")
var mix
var room
var demo:=OS.get_environment("SHIP_ACOUSTICS_REEL")=="1"

func mark(label:String) -> void:
 print("CUE ",Engine.get_frames_drawn()," ",label)

func pause_for(ticks:int) -> void:
 await frames(ticks if demo else mini(ticks,40))

func walk_sample() -> void:
 var technical:bool=room.engineering(h)
 for i in 3:
  var key:="deck"+str(i)
  # A fixed-step run can reach both decks within one real audio buffer.
  # Match this cue rather than another player still finishing the same sample.
  var prior:=[]
  for v in mix.voices:
   if v.playing and v.stream==mix.samples[key]:prior.append(v)
  mix.cue(key,-7.)
  var found:=false
  for voice in mix.voices:
   if voice.playing and voice.stream==mix.samples[key]:
    if voice in prior:continue
    found=true
    check(voice.bus==(&"Engineering" if technical else &"Effects"),"Step on the right bus")
  check(found,"Step reached a voice")
  await frames(38)
 await pause_for(36)

func ride(dock:bool,down:bool) -> void:
 var lift:AnimatableBody3D=h.studio.exit_lift if dock else h.studio.lift
 w.global_position=lift.global_position+Vector3.UP*.055
 w.velocity=Vector3.ZERO
 var stop:=0.
 if dock:stop=h.flight.GROUND_Y if down else Art.LOWER_Y
 elif down:stop=Art.LOWER_Y
 var before:float=mix.last_play.get("pressure",-1.)
 h._ride(lift,stop)
 await frames(18)
 check(mix.last_play.get("pressure",-1.)==before,"No premature pressure cycle")
 await frames(35)
 var cycle:float=mix.last_play.get("pressure",-1.)
 if dock:
  check(cycle>before,"Pressure cycle")
  check(absf(room.aperture(h)-.5)<.1,"Crossfade at hull")
  check(mix.beds.hull.playing and mix.beds.port.playing,"Both sides heard during the crossing")
 else:check(cycle==before,"Open lift has no pressure lock")
 await frames(64)
 check(not h.riding and h.outside==(dock and down),"Arrived")
 check(mix.last_play.get("pressure",-1.)==cycle,"Only one clamp per crossing")

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-acoustics-"+str(Time.get_ticks_usec())
 h._load_profile("sound-"+str(Time.get_ticks_usec()));h._pause(false)
 w=h.walker;r=h.echoes;mix=h.sound;room=mix.spatial.room
 h.flight.reset(0);mix.enabled=true
 var settings:Dictionary=h.preferences.values.duplicate()
 settings.Music=0;mix.configure(settings)
 w.position=Vector3(2.63,.04,1.86);w.yaw=0
 await frames(25)
 var tank:AudioStreamPlayer3D=mix.spatial.filter
 var level:=tank.volume_db
 print("Open filter ",level," dB cutoff ",room.filters[0].cutoff_hz)
 check(tank.playing and room.damping[0]<.05,"Clear ray to tank")
 check(AudioServer.get_bus_send(room.bus_ids[0])==&"Ambience","Filter obeys Ambience")
 var steel:=AudioServer.get_bus_index("Engineering")
 check(AudioServer.get_bus_send(steel)==&"Effects" and AudioServer.get_bus_effect(steel,0) is AudioEffectReverb,"Physical effects send")
 mark("filter unobstructed")
 await pause_for(138)
 var wall:=StaticBody3D.new()
 var block:=CollisionShape3D.new()
 var shape:=BoxShape3D.new();shape.size=Vector3(.06,2.32,1.4)
 block.shape=shape;wall.add_child(block)
 wall.position=Vector3(3.27,1.18,1.83)
 mark("partition closes");root.add_child(wall)
 await pause_for(142)
 print("Partition ",tank.volume_db," dB cutoff ",room.filters[0].cutoff_hz)
 check(room.damping[0]>.7 and tank.volume_db<level-8.,"Partition muffles filter")
 check(room.filters[0].cutoff_hz<1200. and AudioServer.is_bus_effect_enabled(room.bus_ids[0],0),"High frequencies damped")
 check(not AudioServer.is_bus_effect_enabled(room.bus_ids[1],0),"Separate fixture remains dry")
 mark("partition opens");wall.queue_free()
 await pause_for(117)
 check(absf(level-tank.volume_db)<.5 and not AudioServer.is_bus_effect_enabled(room.bus_ids[0],0),"Direct path restored")
 w.position=Vector3(-1.6,.06,3.65);await frames(24)
 mark("upper deck");await walk_sample()
 mark("lift down");await ride(false,true)
 check(room.engineering(h),"Lower deck")
 mark("lower deck");await walk_sample()
 if not demo:
  h._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
  check(AudioServer.is_bus_mute(steel),"No reverb under Home")
  h._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
  await frames(4)
  check(not AudioServer.is_bus_mute(steel),"Room returns on focus")
  mix.cue("ping")
  for voice in mix.voices:
   if voice.stream==mix.samples.ping:check(voice.bus==&"Effects","Alert bypasses engineering")
  var over:Vector3=room.sources[1].global_position
  var under:=Vector3(Art.LIFT.x,-.1,Art.LIFT.y)
  check(room.obstruction(h,under,1)<.5,"Open shaft transmits more")
  h.studio.lift.position.y=0.
  check(room.obstruction(h,under,1)==1.,"Raised platform seals shaft")
  check(room.obstruction(h,over-Vector3.UP*2.65,1)==1.,"Solid floor")
  h.studio.lift.position.y=Art.LOWER_Y
 mark("airlock out");await ride(true,true);await pause_for(102)
 check(mix.beds.port.playing and not mix.beds.hull.playing and room.damping[-1]==0.,"Port only")
 mark("airlock in");await ride(true,false);await pause_for(84)
 check(mix.beds.hull.playing and not mix.beds.port.playing and room.damping[-1]>.8,"Hull sealed")
 mark("lift up");await ride(false,false)
 check(not room.engineering(h),"Upper deck dry again")
 await pause_for(50)
 print("SHIP ACOUSTICS ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 if DisplayServer.get_name()=="headless":OS.delay_msec(140)
 await process_frame;quit(int(not errors.is_empty()))
