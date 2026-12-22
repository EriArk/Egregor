# SPDX-License-Identifier: GPL-3.0-or-later
extends "companion.gd"
const Pier=preload("res://scripts/companion_pier.gd")

func run():
 var lang:=OS.get_environment("DECK_LANG")
 if lang in L.LANGS:L.choose(L.LANGS.find(lang))
 for site in Pier.Catch.WATERS:
  var known:={}
  for i in 3:
   var hint:=Pier.suggestion(site,known)
   if not hint.fresh:break
   var fish=Pier.Catch.specimen(site,hint.reach)
   check(not known.has("sample/"+fish.species) and fish.site==site and Pier.Catch.valid_stock([fish]),"Name only fish that can be caught here")
   known["sample/"+fish.species]=true
  check(known.size()==(3 if site==9 else 2) and not Pier.suggestion(site,known).fresh,"All fish in this biome are already known")
 check(Pier.suggestion(888,{}).is_empty(),"No invented shore")
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://pier-chat-"+str(Time.get_ticks_usec())
 home._load_profile("fisher");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;pc=home.computer
 link=home.companion;ui=link.panel
 var f=home.flight
 f.reset(1);home.message_time=0.
 await frames(7)
 link.set_process(false);step(.8)
 var initial:int=a.target
 var tracker:String=home.store.tracked_job
 visit();mapped("ui_accept");action("ask")
 var field:Dictionary=home.store.field_memory.duplicate()
 check(ui.answers.has("pier") and ui.answers.pier.reach==6,"Ask before disembarking")
 if not ui.answers.has("pier"):quit(1);return
 action("ask/pier")
 check(link.memory.option_for("pier")==-1 and ui.notice.contains("6"),"First button answers the question")
 var path:String=home.store.directory
 home.store.directory=home.store.path()
 action("ask/pier")
 check(link.memory.option_for("pier")==-1,"Write failure leaves no pin")
 home.store.directory=path
 action("ask/pier",true)
 check(link.memory.option_for("pier")==1 and not link.pier_goal(),"Pin is local to the shore")
 check(a.target==initial and tracker==home.store.tracked_job and home.store.fish.is_empty(),"No course, catches or tracked jobs changed")
 check(home.store.field_memory==field and not home.store.field_memory.has("sample/glassfin"),"Asking does not add a sample to the library")
 mapped("ui_cancel");mapped("ui_cancel")
 home._load_profile("second")
 check(link.memory.option_for("pier")==-1,"Separate pilot")
 home._load_profile("fisher");home._pause(false);home.training.dismiss_intro()
 f.reset(1);step(.85)
 check(link.memory.option_for("pier")==1,"Saved for this pilot")
 visit();action("ask");action("ask/pier")
 check(home.keep_fish(Pier.Catch.specimen(1,6.))=="","A real keeper")
 action("ask/pier")
 check(ui.asked=="" and ui.answers.pier.reach==12 and link.memory.option_for("pier")==1,"A stale reply cannot change the pin")
 action("ask/pier")
 check(ui.notice.contains("12"),"Next try is a different cast")
 await frames(2)
 check(not home.finds.visible and not home.finds.waiting.is_empty(),"The receipt waits for the conversation to finish")
 await take("fox-reach")
 action("ask/pier")
 check(link.memory.option_for("pier")==-1,"Tapping unmarks the spot")
 action("ask/pier")
 check(link.memory.option_for("pier")==1,"Restore pier from same menu")
 mapped("ui_cancel");mapped("ui_cancel")
 check(not ui.visible,"Back from the conversation")
 # Receipts run on idle, even at several physics ticks per rendered frame.
 await process_frame
 await process_frame
 check(home.finds.visible and home.finds.current.get("id","")=="fish/glassfin","The receipt survives the discussion")
 var stock:Array=home.store.fish.duplicate(true)
 home.store.fish.clear()
 check(Pier.topic(home,link.memory).reach==12,"A used fish is still known")
 for i in Pier.Catch.BAG_LIMIT:home.store.fish.append(Pier.Catch.specimen(1,6.))
 check(Pier.topic(home,link.memory).line==Pier.FULL,"Room before advice")
 home.store.fish=stock
 f.reset(0)
 check(not ui.Questions.list(link.facts).has("pier"),"No directions at a dry station")
 f.reset(3)
 check(Pier.topic(home,link.memory).mark==Pier.MOVE,"A different pier needs an explicit move")
 check(link.memory.forget_trips() and link.memory.option_for("pier")==-1 and home.store.fish==stock,"Clear the marker without losing fish")
 await frames(3)
 home.finds.reset([]);home.message_time=0.;a.fuel=55.
 link.facts.reset();link.memory.remember_arrival(3)
 check(not Pier.timely(home,link.memory),"No unsolicited advice on the first catch")
 home.keep_fish(Pier.Catch.specimen(1,12.))
 home.finds.reset([]);home.message_time=0.
 check(Pier.timely(home,link.memory),"A familiar hobby with a new local fish")
 link.memory.save({"frequency":1})
 for i in 34:check(link.facts.poll(.25)=="","Important only suppresses fishing")
 link.memory.save({"frequency":2})
 var calls:=[]
 for i in 34:
  var call:String=link.facts.poll(.25)
  if call!="":calls.append(call)
 check(calls==[Pier.TIP] and not Pier.timely(home,link.memory),"A single suggestion after a quiet pause")
 link.facts.reset()
 check(not Pier.timely(home,link.memory),"No repeat for the same pier after reset")
 print("COMPANION PIER: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
