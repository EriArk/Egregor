# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
var mix
var f
var a
var demo:=OS.get_environment("SHIP_AUDIO_REEL")=="1"

func wait_score(expected:String) -> void:
 # Fixed-fps headless runs advance hundreds of frames while the loader is
 # still decoding the first Ogg on another thread. Bound that wait in real time.
 var deadline:=Time.get_ticks_msec()+6000
 while Time.get_ticks_msec()<deadline:
  if mix.score.program==expected and mix.score.current>=0 and mix.score.pending.is_empty():break
  await process_frame
 check(mix.score.program==expected and mix.score.pending.is_empty() and mix.score.title()!="","Score "+expected+" got "+mix.score.program+" · pending "+mix.score.pending)
 print("SCORE ",expected," · ",mix.score.title())

func hold(seconds:float) -> void:
 print("CUE ",Engine.get_frames_drawn()," ",mix.place," · ",mix.score.title())
 if demo:await frames(roundi(60*seconds))
 else:await frames(5)

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-audio-"+str(Time.get_ticks_usec())
 var id:="mix-"+str(Time.get_ticks_usec())
 h._load_profile(id);h._pause(false)
 w=h.walker;r=h.echoes;mix=h.sound;f=h.flight;a=f.avionics
 # Control the clock for the simulated world. The actual audio nodes keep running.
 mix.enabled=true
 if demo:root.disable_3d=true
 h.process_mode=Node.PROCESS_MODE_DISABLED
 await frames(5)
 for bus in ["Effects","Music","Ambience"]:check(AudioServer.get_bus_index(bus)>0,bus+" bus")
 for key in mix.samples:check(mix.samples[key].get_length()>.02,key+" cue")
 for key in mix.beds:check(mix.beds[key].stream.loop,key+" loops")
 for key in mix.score.TITLE:check(ResourceLoader.exists(mix.score.ROOT+key+".ogg"),key+" music")
 await wait_score("cabin")
 await hold(6.)
 check(mix.beds.hull.playing,"Pressure hull")
 if not demo:
  h._pause(true);h.menu.build("audio");await frames(3)
  check(h.menu.setting_buttons.size()==4,"Four mixer channels")
  for key in mix.VOLUMES:
   var before:int=h.preferences.values[key]
   for i in 10:
    if h.preferences.values[key]==0:break
    h.menu.adjust(key,1)
   await frames(3)
   var idx:=AudioServer.get_bus_index(mix.VOLUMES[key])
   check(AudioServer.is_bus_mute(idx),key+" mute")
   if key=="Music":check(mix.score.current<0,"No decoder while muted")
   for i in 10:
    if h.preferences.values[key]==before:break
    h.menu.adjust(key,1)
   check(not AudioServer.is_bus_mute(idx),key+" restored")
  h.menu.adjust("Music",-1);h.preferences.load_for(h)
  check(h.preferences.values.Music==60 and h.preferences.values.Effects==90,"Separate saved levels")
  h.menu.adjust("Music",1);h.menu.back()
  check(h.menu.items[h.menu.highlighted].text=="Audio","Audio return focus")
  h._pause(false);await wait_score("cabin")
  h._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
  check(mix.silent and mix.score.decks[mix.score.current].stream_paused,"Silence under Home")
  h._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN);await frames(4)
  check(not mix.silent and not mix.score.decks[mix.score.current].stream_paused,"Resume on return")
 if not demo:
  h.kit.charging=true;h.kit.windup=.24;await frames(4)
  check(mix.charge.playing,"Audible windup")
  h.kit.cancel_cast()
  check(not mix.charge.playing,"Gear change stops windup")
  mix.last_play.clear()
  var remote:=Spell.new(0,0,50,Vector3.ZERO,Vector3.FORWARD)
  mix.cast(remote,false,w.global_position+Vector3.LEFT*32,false)
  check(not mix.distant[0].playing,"Distant casts stay silent")
  mix.cast(remote,false,w.global_position+Vector3.LEFT*6,false)
  check(mix.distant[0].playing and mix.last_play.is_empty(),"Nearby co-op cast is positional only")
 f.mode=f.Mode.DEPARTING;await hold(1.2)
 f.mode=f.Mode.FLYING;f.throttle=.34;f.local_air=0.
 await wait_score("orbit");await hold(7.)
 a.boost=1.8;await hold(1.8);a.boost=0.
 a.cruise=true;await wait_score("cruise");await hold(7.)
 a.cruise=false;a.charge=1.;await hold(2.7)
 a.charge=0.;a.transit=2.;await hold(2.)
 a.transit=0.;a.pirate_warning=true;a.retaliation=5.
 await wait_score("tension");await hold(4.)
 a.retaliation=0.;a.incoming=2.
 await wait_score("alert");await hold(2.)
 a.incoming=0.;a.shield-=10.;a.pirate_warning=false
 await hold(6.)
 check(mix.danger>0.,"Short lull keeps combat music")
 mix.danger=0.;a.permit=1;await wait_score("approach");await hold(4.)
 f.mode=f.Mode.LANDING;await hold(1.)
 f.mode=f.Mode.BERTH;a.permit=-1
 await wait_score("cabin");await hold(2.)
 f.reset(1);h.outside=true
 await wait_score("grove");await hold(3.)
 h.fishing.phase=h.fishing.Phase.WAIT;h.fishing.cue("splash",.1);await hold(1.)
 h.fishing.phase=h.fishing.Phase.BITE;h.fishing.cue("bite",.65);await hold(1.2)
 check(mix.score.duck<1.,"Bite ducks music")
 h.fishing.phase=h.fishing.Phase.AWAY
 for i in 5:
  var form:=i%3
  var spell:=Spell.new(form,i,70,Vector3.UP,Vector3.FORWARD*6)
  r.clear_wave()
  r.display_spells({"self":spell},.016)
  await hold(.5)
  spell.age=spell.arrival+Spell.ARM
  r.display_spells({"self":spell},.016)
  await hold(1.1)
  check(mix.last_play.has(mix.STEMS[i]),"Element "+str(i))
 var last:float=mix.last_play.bloom
 r.clear_wave()
 var reaction:=Spell.new(Spell.Form.RING,0,100,Vector3.UP,Vector3.FORWARD*6)
 r.display_spells({"self":reaction},.016);await frames(6)
 reaction.age=Spell.SEAL;reaction.element=Spell.Fields.blend(0,2)
 r.display_spells({"self":reaction},.016)
 check(mix.last_play.bloom>last and mix.last_play.frost==mix.last_play.fire,"Ground reaction resolves both stems")
 r.started=true;await wait_score("rift");await hold(3.)
 check(mix.score.decks.size()==2 and mix.voices.size()==10,"Bounded players")
 if not demo:
  check(mix.score.bookmarks.has("outworld"),"Unfinished cruise theme saved")
  r.started=false;h.outside=false;f.mode=f.Mode.FLYING;a.cruise=true
  await wait_score("cruise")
  check(not mix.score.bookmarks.has("outworld"),"Return consumes the bookmark")
  mix.score.decks[mix.score.current].stop()
  mix.score._ended(mix.score.current)
  check(mix.score.space>0. and mix.score.cursor.cruise==1,"Quiet interval between travel tracks")
  f.mode=f.Mode.BERTH;f.reset(0);h.outside=true
  await wait_score("port")
 print("SHIP AUDIO ","PASS" if errors.is_empty() else str(errors))
 h.queue_free()
 # AudioServer retires active Ogg decoders on its own clock, even at fixed fps.
 await process_frame
 if DisplayServer.get_name()=="headless":OS.delay_msec(120)
 await process_frame;quit(int(not errors.is_empty()))
