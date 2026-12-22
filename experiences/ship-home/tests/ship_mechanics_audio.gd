# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Offline comparison. Use --write-movie at 30 fps and SHIP_MECHANICS_REEL=1.
var demo:=OS.get_environment("SHIP_MECHANICS_REEL")=="1"
var m
var mix
var plant
var f
var a

func mark(label:String) -> void:
 print("CUE ",Engine.get_frames_drawn()," ",label)

func hold(ticks:int) -> void:
 await frames(ticks if demo else mini(ticks,42))

func panel(page:String) -> void:
 h.instruments.page=page
 for i in 16:
  h.instruments.tick(1./30.,true)
  await frames(2)

func roll(steps:int) -> void:
 for i in steps:
  f.attitude=f.attitude.rotated(Vector3.FORWARD,.041)
  await frames(2)

func run() -> void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-mechanics-"+str(Time.get_ticks_usec())
 h._load_profile("machinery-"+str(Time.get_ticks_usec()));h._pause(false)
 w=h.walker;r=h.echoes;mix=h.sound;f=h.flight;a=f.avionics
 m=mix.mechanics;plant=h.studio.machines
 mix.enabled=true
 var settings:Dictionary=h.preferences.values.duplicate()
 settings.Music=0;mix.configure(settings)
 f.reset(0)
 h.process_mode=Node.PROCESS_MODE_DISABLED
 w.camera.make_current();w.pivot.rotation=Vector3.ZERO
 w.position=Vector3(-1.,.04,.39);plant.rpm=28.
 await frames(30)
 var air=mix.spatial.room.sources
 check(air[5].playing and air[5].global_position==plant.supply.global_position,"Overhead air supply")
 check(not m.relay.playing and not m.loose.playing,"Quiet startup")
 mark("vent idle");await frames(96)
 var idle:float=mix.spatial.fan_speed
 var quiet:float=air[5].volume_db
 plant.rpm=273.
 mark("cooling rises");await frames(150)
 check(mix.spatial.fan_speed>idle+.3,"Cooling responds to drive")
 check(air[5].volume_db>quiet+4.,"Audible cooling change near the supply")
 plant.rpm=28.
 w.global_position=plant.panels.switchboard.to_global(Vector3(.26,.06,1.55))
 w.pivot.rotation.y=PI
 mark("lower deck");await hold(66)
 check(air[6].playing and mix.spatial.fan_speed<idle+.47,"Return vent and spool-down")
 m.cycle=.999
 await frames(10)
 check(m.relay.playing and m.relay.bus==&"Ambience","Periodic contactor")
 await hold(55)
 mark("switch off");a.module_switch(2);await frames(9)
 check(m.relay.bus==&"Engineering" and m.relay.pitch_scale<.9,"Module off")
 check(m.relay.global_position.is_equal_approx(plant.switches[2].global_position),"Switch position")
 await hold(50);a.module_switch(2);await frames(9)
 check(m.relay.pitch_scale>1. and not m.loose.playing,"Restored module is not damage")
 await hold(60)
 w.sit();await hold(54)
 mark("left panel");await panel("Contacts")
 check(m.rail[0].pitch_scale>1.,"Left rail opening")
 await hold(35);mark("right panel");await panel("Power")
 check(m.rail[0].pitch_scale<1. and m.rail[1].pitch_scale>1.,"Independent drawer directions")
 check(m.rail[0].global_position.x<m.rail[1].global_position.x,"Stereo rails")
 await hold(31);a.distribute(1);await frames(12)
 check(m.relay.bus==&"Effects","Helm power control")
 await hold(32);await panel("");await hold(32)
 mark("straight flight");f.mode=f.Mode.FLYING;f.velocity=Vector3.FORWARD*22.;f.throttle=.82
 await hold(82)
 check(not m.ribs.playing and not m.loaded,"Straight travel")
 mark("bank");await roll(23)
 check(m.loaded and m.flex_wait>1.8,"Bank under load")
 await roll(76)
 check(m.flex_wait<.7,"Held turn does not retrigger")
 await hold(52)
 check(not m.loaded,"Release under steady travel")
 mark("deceleration")
 for i in 16:
  f.velocity=f.velocity.move_toward(Vector3.ZERO,1.4)
  await frames(2)
 check(m.flex_wait>1.8,"Braking stress")
 await hold(112)
 mark("shield hit");a.impact(44);await hold(80)
 check(not mix.last_play.has("collapse") and m.rattle_in==0.,"Shield absorbed impact")
 mark("shield loss");a.shield=4.;f.velocity=f.attitude*Vector3.RIGHT*12.;a.impact(120)
 await frames(13)
 check(mix.last_play.has("collapse") and a.hull<100. and m.rattle_in>0.,"Shield failure and damaged hull")
 var first:float=mix.last_play.get("collapse",-1.)
 await frames(32)
 check(m.loose.playing and m.loose.global_position.x>mix.spatial.ears.global_position.x,"Damage on impact side")
 await hold(58)
 a.impact(92);await hold(126)
 check(mix.last_play.get("collapse",-2.)==first,"No repeated shield cue")
 mark("service");f.reset(0)
 var wallet=h.computer.wallet
 var fee:int=wallet.service_price()
 var damaged:float=a.hull
 check(wallet.total()==0 and fee>0 and damaged<100.,"A damaged ship needs a paid service")
 a.service()
 check(a.reply=="Need %d more credits."%fee and wallet.total()==0 and a.hull==damaged and m.rattle_in>0.,"An unpaid repair leaves the damaged ship rattling")
 var balance:int=a.world.pay_local(0,fee)
 a.service();await hold(93)
 check(balance==fee and wallet.total()==0,"Charge the quoted local fee")
 check(a.hull==100. and not m.loose.playing and m.rattle_in==0.,"Service clears rattle")
 if not demo:
  a.module_switch(1);await frames(10)
  check(mix.last_play.get("collapse",-2.)==first,"Intentional shutdown stays distinct")
  settings.Ambience=0;mix.configure(settings);await frames(42)
  check(not air[5].playing and not air[6].playing,"Ambience control")
  h.outside=true;await frames(5)
  check(not m.synced,"No machinery events on shore")
 print("SHIP MECHANICS AUDIO ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 if DisplayServer.get_name()=="headless":OS.delay_msec(145)
 await process_frame;quit(int(not errors.is_empty()))
