# SPDX-License-Identifier: GPL-3.0-or-later
extends "pilot_training.gd"
## Only the authenticated transport is simulated. The coach, file, menu and
## interruptions are real. No network or account credentials are required.
class Link extends RefCounted:
 signal dispatch_reply(id:String,method:String,data:Dictionary,issue:String)
 var profile_id:="old"
 var dispatch_player:="account"
 var voyage_capable:=true
 var boarding_authorized:=false
 var calls:Array=[]
 func send_dispatch(method:String,args:Dictionary) -> String:
  calls.append([method,args])
  return str(calls.size())
 func answer(body:Dictionary,issue:="") -> void:
  dispatch_reply.emit(str(calls.size()),"voyage",{"player_id":dispatch_player,"course":2}.merged(body),issue)

func click(at:Vector2) -> void:
 for down in [true,false]:
  var e:=InputEventMouseButton.new()
  e.position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
  root.push_input(e,true)

func run() -> void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://voyage-account-"+str(Time.get_ticks_usec())
 ship._load_profile("old");ship._pause(false)
 coach=ship.training
 var trip=coach.trip
 var sync=trip.progress
 var link:=Link.new()
 sync.host=link;link.dispatch_reply.connect(sync._reply)
 var f=ship.flight
 var menu=ship.menu
 tick()
 for id in ["walk","deck","flight","local"]:coach.certify(id)
 check(link.calls.is_empty() and not paused,"No invitation from local medals")
 link.boarding_authorized=true
 f.mode=f.Mode.FLYING;tick()
 check(link.calls.size()==1 and link.calls[0]==["voyage",{"expected_player_id":"account"}],"Read only on verified account")
 link.answer({"version":0,"welcome":"returning"})
 tick();check(not paused and not coach.voyage,"No interruption during a flight")
 f.reset(0);ship._open_quick();tick();check(not paused,"Station selector stays open")
 ship._close_quick();f.remote_helm=true;tick();check(not paused,"No other captain's invitation")
 f.remote_helm=false;tick()
 check(paused and menu.page=="voyage_invite","Prompt old pilot once on a quiet deck")
 pad(JOY_BUTTON_A);tick()
 check(not paused and sync.decision=="later" and link.calls.back()[1].decision=="later","Back means later")
 link.answer({"version":1,"decision":"later"})
 tick();check(not paused and not sync.dirty and sync.version==1,"Acknowledge only the posted version")
 ship._pause(true);menu.open_training()
 var board=menu.courses
 click(board.get_global_transform()*board.tab_rect(1).get_center())
 check(menu.training_tab==1,"Click the actual work tab")
 board=menu.courses
 click(board.get_global_transform()*board.tab_rect(0).get_center())
 board=menu.courses
 click(board.header.get_global_transform()*(board.header.size*.5));tick()
 check(coach.voyage and not paused,"Poster starts the highlighted voyage with one click")
 ship.walker.yaw+=.6;tick()
 check(link.calls.back()[1].step==0 and coach.step==1,"A step changed while a save was pending")
 link.answer({"version":2});tick()
 check(link.calls.back()[1].version==2 and link.calls.back()[1].step==1,"Acknowledge then send the newer step")
 link.answer({"version":3})
 var previous:=str(link.calls.size())
 ship._load_profile("portable");link.profile_id=ship.profile;tick()
 link.dispatch_reply.emit(previous,"voyage",{"player_id":"account","version":5,"course":2,"decision":"skip","chapter":"walk"},"")
 check(sync.decision=="unset","Ignore a delayed reply for another local profile")
 link.answer({"version":3,"welcome":"manual","chapter":"walk","step":1,"decision":"started","field_only":false})
 check(sync.decision=="started" and not paused,"Clean device reads the account choice")
 coach.begin_voyage();tick()
 check(coach.lesson=="walk" and coach.step==1,"Resume exact movement step on a clean device")
 ship.walker.is_moving=true;ship.walker.position.x+=1.5;tick();tick()
 ship.walker.is_moving=false
 link.answer({},"voyage_changed");sync.retry=0;tick()
 link.answer({"version":4,"decision":"started","chapter":"shore","step":0})
 check(not coach.voyage and sync.chapter=="shore" and not sync.dirty,"Concurrent device cannot rewind a checkpoint")
 ship._load_profile("skip");link.profile_id=ship.profile;link.dispatch_player="skip";tick()
 link.answer({"version":0,"welcome":"returning"});tick()
 menu.decline_voyage("skip");tick()
 check(not paused and link.calls.back()[1].decision=="skip","Already familiar dismisses this course")
 link.answer({"version":1})
 coach._switch_pilot();tick()
 link.answer({"version":1,"decision":"skip","chapter":"walk","step":0})
 tick();check(not paused and not coach.voyage and sync.decision=="skip","No second invitation")
 for welcome in ["new","returning"]:
  ship._load_profile("delay-"+welcome);link.profile_id=ship.profile;link.dispatch_player=ship.profile;tick()
  check(trip.story.capture() and trip.story.defer(welcome=="new"),"A conscious choice before dispatch replies")
  link.answer({"version":0,"welcome":welcome});tick()
  check(not paused and not coach.voyage and sync.decision=="unset" and sync.welcome=="manual","No late second invitation")
  ship._pause(true);menu.open_journal();menu.journal.section(menu.journal.LATER)
  check(menu.journal.pages.any(func(row):return row.key==trip.story.KEY),"The deferred recording remains accessible")
  ship._pause(false)
 ship._load_profile("new");link.profile_id=ship.profile;link.dispatch_player="fresh";tick()
 link.answer({"version":0,"welcome":"new"});tick()
 check(coach.voyage and coach.lesson=="walk" and not paused,"Fresh verified pilot starts when playable")
 ship._load_profile("survey");link.boarding_authorized=false;tick()
 ship.walker.sit();f.mode=f.Mode.FLYING
 coach.begin_voyage();tick()
 check(coach.lesson=="booking" and coach.cue[1]=="Keep your current trip","Do not replace a busy route")
 f.reset(0);var before:int=f.avionics.target
 ship._pause(true);menu.open_training()
 check(menu.items.any(func(b):return b.text=="Survey without cargo"),"Allow fieldwork when no suitable job is available")
 var option=menu.items.filter(func(b):return b.text=="Survey without cargo")[0]
 click(option.get_global_transform()*(option.size*.5));tick()
 check(coach.lesson=="chart" and sync.field_only and before==f.avionics.target and ship.computer.freight.manifest().is_empty(),"No phantom freight or course change")
 print("VOYAGE ACCOUNT: ","PASS" if failures.is_empty() else str(failures))
 ship.queue_free();await process_frame;quit(int(not failures.is_empty()))
