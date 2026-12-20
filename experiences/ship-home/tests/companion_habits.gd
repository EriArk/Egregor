# SPDX-License-Identifier: GPL-3.0-or-later
extends "companion.gd"
## Stimulate a live tank and the print carriage. The companion must not
## claim control of either, or talk over a lesson or the emergency record.
func run():
 var lang:=OS.get_environment("DECK_LANG")
 if lang in L.LANGS:L.choose(L.LANGS.find(lang))
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://habits-"+str(Time.get_ticks_usec())
 home._load_profile("watch");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;pc=home.computer
 link=home.companion;ui=link.panel
 await frames(6)
 home.flight.reset(0);home.message_time=0.
 link.set_process(false);out=shots if DisplayServer.get_name()!="headless" else ""
 var story=home.training.trip.story
 check(story.capture(),"Emergency reserve recorded")
 var before:Dictionary=story.record.duplicate(true)
 var radio="radio-scanner"
 var slots=a.world.devices
 slots.fitted[radio]=""
 check(link.facts.signal_fact()==link.Facts.RECEIVED and link.facts.instruction(radio)==link.Facts.RECEIVED,"Emergency reserve still works")
 slots.fitted[radio]=slots.FACTORY[radio]
 set_foot(Vector3(1.612,.04,-.514))
 story.preview=6.
 step(5.)
 check(link.at_nest and link.intro_phase<0.,"Emergency audio has first use of the desk")
 story.preview=0.;step(4.15)
 print("WAKE ",link.intro_phase," fox ",link.fox.position," met ",link.memory.option_for("met"))
 check(not link.at_nest and link.intro_phase>1.1 and not link.memory.option_for("met"),"A quiet invitation, no forced meeting")
 step(6.)
 check(not ui.visible and w.walking and not home.paused and story.record==before,"Ignoring the greeting does not change the recording or controls")
 visit();mapped("ui_accept");action("hush")
 mapped("ui_cancel");step(.84)
 var initial:float=a.fuel
 a.fuel=0.
 step(5.)
 check(link.held_notice=="" and link.memory.option_for("hush"),"Quiet time beats a fuel hint")
 link.memory.remember_arrival(0)
 home.message_time=0.;step(3.)
 check(link.held_notice!="" and home.message==link.held_notice and link.facts.chosen==link.Facts.EMPTY,"Give the hint only after quiet time")
 link.quiet();step(6.)
 check(link.held_notice=="" and a.fuel==0,"No repetition or hidden top-up")
 a.fuel=initial;link.facts.reset()
 await attention()
 print("COMPANION_HABITS: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)

func pose_at(place:Node3D,x:float):
 var at:Vector3=place.to_global(Vector3(x,0.,1.28))
 set_foot(Vector3(at.x,.02,at.z))
 var side:Vector3=place.to_global(Vector3(x-.85,0.,1.31))
 link.at_nest=false;link.approached(false)
 link.travel.on_pad=false;link.travel.speed=Vector3.ZERO;link.travel.time_to_turn=0.;link.travel.drop=0.
 link.fox.position=Vector3(side.x,link.Travel.ABOVE,side.z)
 link.fox.rig.started=false
 link.fox.lift=1.
 step(3.6)

func attention():
 var s=home.studio
 var fish:Dictionary=preload("res://scripts/shore_catch.gd").specimen(1,7.)
 fish.place="tank"
 s.set_fish([fish])
 s.animate(.1)
 pose_at(s.aquarium,.32)
 var attention=link.attention
 print("TANK ",attention.activity," at ",link.fox.position)
 check(attention.activity=="tank" and attention.current==s.fish.front(),"Look through the glass at an actual swimmer")
 var view:Vector3=link.fox.position+Vector3.UP*.23
 await shot("fox-aquarium",true,s.aquarium.to_global(Vector3(1.035,.891,2.156)),view.lerp(s.fish.front().global_position,.35))
 var was:Vector3=s.fish.front().global_position
 for i in 18:
  s.animate(.1);step(.1)
 check(was.distance_to(s.fish.front().global_position)>.15 and attention.current==s.fish.front(),"Follow the same swimmer while it moves")
 s.set_fish([])
 step(.26)
 check(attention.current==null and attention.activity=="","Stop watching a transferred fish")
 s.scan=1.8
 pose_at(s.printer,.34)
 print("BENCH ",attention.activity," at ",link.fox.position)
 check(attention.activity=="printer" and attention.current==s.toolhead,"Inspect the moving toolhead only while in use")
 s.scan=0.;step(.4)
 check(attention.current==null,"Let the printer go quiet")
 step(14.)
 check(attention.tired and link.fox.rest>.5,"Rest after a long break")
 set_foot(w.position+Vector3(1.6,0.,.2))
 step(.9)
 check(not attention.tired and link.fox.rest<.29,"Wake and leave when the captain moves")
