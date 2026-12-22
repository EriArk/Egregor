# SPDX-License-Identifier: GPL-3.0-or-later
extends "physical_devices.gd"
## A real desk, station priorities, one pilot moving between two ships.
## Isolated paths; no actual profile or network calls.
var link
var ui

func mapped(key_name:String):
 for event in InputMap.action_get_events(key_name):
  if event is InputEventJoypadButton:
   press(event.button_index)
   return
 check(false,"No pad key mapped to "+key_name)

func set_foot(p:Vector3):
 w.position=p;w.velocity=Vector3.ZERO
 w.reset_physics_interpolation()

func visit():
 set_foot(Vector3(1.588,.024,-.566))
 check(home._station()==link.Port,"Reach the charging stand from the aisle")
 home._use_nearby()
 check(ui.visible and not w.walking and not home.paused,"Talk without opening Start")
 check(root.get_camera_3d()==link.companion_camera,"Inspect the real companion")

func action(id:String,touch:=false):
 var idx:int=ui.entries.find_custom(func(row):return row.id==id)
 check(idx>=0,"Found "+id+" on "+ui.screen)
 if idx<0:return
 var at:Vector2=ui.face.button(ui,idx).get_center()+Vector2(72,0)
 var pixel:Vector2=ui.paper.get_global_transform_with_canvas()*at
 click(pixel,touch)

func step(seconds:float):
 for n in ceili(seconds*30.):link._process(1./30.)

func run():
 var lang:=OS.get_environment("DECK_LANG")
 if lang in L.LANGS:L.choose(L.LANGS.find(lang))
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://little-fox-"+str(Time.get_ticks_usec())
 home._load_profile("captain");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;pc=home.computer
 link=home.companion;ui=link.panel
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="" and shots!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Installed SDK pilot")
 await frames(6)
 home.flight.reset(0);home.message_time=0.
 var story=home.training.trip.story
 link.set_process(false)
 var start:int=a.world.captain_credits;var route:int=a.target
 check(home.store.companion.is_empty() and link.memory.option_for("met")==false,"No preset memories")
 check(link.memory.nickname("  A [B]   \u202e🚀 ")=="A B 🚀","Control characters removed without losing the name")
 set_foot(Vector3(.423,.02,-.653))
 check(home._station()=="radio-scanner","Instrument stays first")
 step(.8)
 check(link.fox!=null and link.at_nest,"The two quiet lights")
 story.preview=7.;step(3.);check(link.intro_phase<0. and link.at_nest,"Do not interrupt the rescue signal")
 story.preview=0.;home.message_time=0.
 set_foot(Vector3(1.678,.024,-.46))
 visit()
 await take("fox-hello")
 mapped("ui_accept")
 check(ui.screen=="main" and home.store.companion.get("met",false),"Greet on controller")
 action("pat",true)
 check(link.purr>0.,"Pet via touch")
 step(.57);await take("fox-purr")
 step(2.)
 await questions()
 action("preferences")
 check(ui.screen=="preferences","Settings")
 await take("fox-options")
 await preferences()
 action("name")
 ui.input.text="Luna";key(KEY_ENTER)
 check(link.memory.name_for()=="Luna" and ui.screen=="preferences","Confirm custom name")
 action("character")
 var character:int=link.memory.option_for("character")
 check(character==1,"Distinct greeting choice")
 action("pulse",true)
 check(not link.fox.pulse,"Light motion is optional")
 var path:String=home.store.directory
 home.store.directory=home.store.path()
 action("character")
 check(link.memory.option_for("character")==character and ui.notice.begins_with("Could not save"),"Keep memory on failed save")
 home.store.directory=path
 mapped("ui_cancel")
 check(ui.screen=="main","Back to the same card")
 action("find")
 await take("fox-find")
 action("find/cargo")
 check(link.guide=="cargo" and link.facts.goal("cargo")=="lift" and not ui.visible,"No hard-wired travel shortcut")
 check(w.visible and w.walking and root.get_camera_3d()==w.camera,"Walk camera and controls restored")
 step(5.5)
 print("GUIDE: ",link.fox.position," station ",link.guide," blocked=",link.travel.blocked)
 check(link.fox.position.distance_to(link.travel.HATCH+Vector3(.649,link.travel.ABOVE,-.394))<.21,"Guide to upper lift")
 check(a.world.captain_credits==start and a.target==route and not a.world.devices.online(),"Advice changes no ship state")
 set_foot(Vector3(-1.6,.0,3.65))
 check(home._station()=="lift","Lift prompt wins")
 if DisplayServer.get_name()=="headless":
  await lift_trip()
 var key_before:String=link.memory.name_for()
 home._load_profile("second")
 check(not ui.visible and not link.memory.option_for("met") and link.memory.name_for()!=key_before,"Private greeting per pilot")
 home._load_profile("captain")
 check(link.memory.name_for()=="Luna" and not link.memory.option_for("pulse"),"Personal memory survives load")
 home.show_hull("bison");home.message_time=0.;step(.79)
 visit();action("nest")
 check(link.memory.option_for("order")=="nest" and not ui.visible,"A quiet ride")
 step(1.3)
 check(link.at_nest and link.facts.poll(3.)=="","Do not nag when put to bed")
 check(link.memory.name_for()=="Luna" and link.memory.option_for("character")==character,"Same friend on Bison")
 visit();action("preferences");ui.act("presence",-1)
 check(not link.memory.visible() and not link.fox.visible,"Fully hidden")
 ui.back()
 visit()
 check(ui.screen=="preferences","Reach the controls with no visible actor")
 ui.act("presence",1)
 check(link.memory.visible() and link.fox.visible,"Re-enable locally")
 home._load_profile("other")
 check(not ui.visible and w.visible and not link.fox.visible and root.get_camera_3d()==w.camera,"Switching while open restores camera")
 print("COMPANION: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)

func preferences():
 var title:String=link.memory.name_for()
 var original:Dictionary=a.world.record.memories.duplicate(true)
 var story:Dictionary=home.training.trip.story.record.duplicate(true)
 var course:int=a.target
 action("notes")
 action("radio_note")
 check(link.memory.option_for("radio_note")==1,"Reschedule receiver advice")
 action("fuel_note");action("fuel_note")
 check(link.memory.option_for("fuel_note")==2,"Mute fuel chatter only")
 await take("fox-notes")
 link.memory.remember_arrival(1)
 check(link.memory.option_for("radio_note")==0 and link.memory.option_for("fuel_note")==2,"Landing clears one pending reminder only")
 ui.rebuild()
 var prior:Dictionary=ui.Questions.list(link.facts)
 check(prior.has("landing"),"A recorded landing gives a personal topic")
 var lines:={}
 for style in link.memory.NATURES.size():
  var choices=ui.Questions.LANDINGS
  for code in L.LANGS:
   var line:String=link.facts.text(choices[style],code)
   check(line.contains("%s") and (line%home.flight.NAMES[1]).contains(home.flight.NAMES[1]),"No unsourced port in the reply")
   lines[code+line]=1
 check(lines.size()==link.memory.NATURES.size()*L.LANGS.size(),"Six distinct voices in every language")
 action("forget");mapped("ui_cancel")
 check(ui.screen=="notes" and home.store.companion.last_port==1,"Cancel keeps the last landing")
 action("forget");action("clear")
 check(not ui.Questions.list(link.facts).has("landing") and link.memory.name_for()==title,"Clear personal memories only")
 check(home.training.trip.story.record==story and a.world.record.memories==original and a.target==course,"Journal, promises and progress unchanged")
 action("restore_tips")
 check(link.memory.option_for("radio_note")==0 and link.memory.option_for("fuel_note")==0,"Restore only advice settings")
 mapped("ui_cancel")
 check(ui.screen=="preferences","Return to settings")

func questions():
 action("ask")
 check(ui.screen=="ask" and not ui.answers.has("guest") and not ui.answers.has("receipt"),"No future witnesses or unseen receipts")
 action("ask/cargo")
 check(ui.notice==ui.t("Fit the module downstairs for freight. You can survey without it."),"Freight vs survey explained")
 await take("fox-ask")
 var funds:int=a.world.captain_credits
 var initial:int=a.target
 action("ask/health")
 check(ui.notice.contains("100") and not ui.notice.contains("%d"),"Real readings, no format placeholders")
 var d=a.world.devices
 var saved:String=d.fitted["port-drive"]
 d.fitted["port-drive"]="";step(.5)
 check(ui.answers.has("repair"),"Detect a missing controller")
 action("ask/repair")
 check(ui.answers.repair.target=="port-drive","Point out the actual drive")
 d.fitted["port-drive"]=saved
 ui.act("ask/repair")
 check(ui.visible and not ui.answers.has("repair") and link.guide=="","Maintenance between presses cancels a stale pointer")
 var m:Dictionary=a.world.record.memories
 m.met=41
 step(.43);action("ask/guest")
 check(ui.notice.contains("Echo Orchard") and not ui.notice.contains("Glass Atoll"),"Personal promises, no spoilers")
 m.erase("met");step(.48)
 check(not ui.answers.has("guest") and not ui.notice.contains("Echo Orchard"),"Drop invalid advice")
 check(funds==a.world.captain_credits and initial==a.target,"Answers never fly or spend")
 ui.back()
 check(ui.screen=="main","Leave the questions")

func ride():
 set_foot(home.studio.lift.position+Vector3.UP*.041)
 await frames(4)
 home._interact()
 check(home.riding,"The lift can leave with the fox at the rail")
 var last:Vector3=link.fox.position
 var ticks:=0
 while home.riding and ticks<152:
  await physics_frame
  link._process(1./60.)
  check(link.fox.position.distance_to(last)<.247,"No jump in the lift")
  check(not home.riding or w.stationary,"No premature player release")
  last=link.fox.position;ticks+=1
 check(ticks<152 and not w.stationary and w.walking,"The lift releases the player")

func lift_trip():
 await ride()
 check(w.position.y< -2. and link.fox.position.y<0.,"Both arrive below")
 step(5.)
 var socket:Vector3=home.studio.service.targets["cargo-slot"]
 print("SOCKET: ",socket," / ",link.fox.position," ",link.travel.blocked," ",link.guide)
 check(link.guide=="cargo" and link.fox.position.distance_to(socket)<1.2 and link.fox.reach>.6,"One free tentacle shows the cargo slot")
 var foot:Vector3=home.studio.service.cargo.to_global(Vector3(.64,0,.94))
 set_foot(Vector3(foot.x,home.Art.LOWER_Y+.09,foot.z))
 await frames(10)
 check(home._station()=="cargo-slot" and w.is_on_floor(),"Module prompt outranks the fox")
 var slots=a.world.devices
 home._use_nearby()
 step(.5)
 check(slots.online() and link.guide=="","Fitting the actual module clears the pointer")
 set_foot(home.studio.lift.position+Vector3.UP*.04)
 step(5.)
 await ride()
 step(.5)
 check(link.fox.position.y>.2 and w.position.y>-.38,"Return to living deck")
