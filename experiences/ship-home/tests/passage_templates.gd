# SPDX-License-Identifier: GPL-3.0-or-later
extends "passage_card.gd"
const Plan=preload("res://scripts/passage_plan.gd")
const Order=preload("res://scripts/passage_order.gd")

func type_word(value:String):
 for ch in value:
  var event:=InputEventKey.new()
  event.keycode=KEY_E
  event.physical_keycode=KEY_E
  event.unicode=ch.unicode_at(0)
  event.pressed=true
  Input.parse_input_event(event);Input.flush_buffered_events()
  var released:=event.duplicate() as InputEventKey
  released.pressed=false;Input.parse_input_event(released);Input.flush_buffered_events()

func choose(id:int,before:=false):
 var editor=book.editor
 await pointer("insert" if before else "add",true)
 check(editor.mode=="places" and id in editor.places,"Offer the chosen place")
 if id not in editor.places:return
 var at:int=editor.places.find(id)
 for i in floori(float(at)/editor.PAGE_SIZE):await pointer("next")
 await pointer("site/"+str(at%editor.PAGE_SIZE),true)

func examples(f):
 var trip=nav.itinerary
 var dry:=Plan.forecast(f,[8,10,11],5.)
 var first:Dictionary=dry.legs[0]
 check(first.minimum>first.need and first.added>0. and not dry.dry,"Buy once for several stops without a pump")
 for i in range(1,dry.legs.size()):check(dry.legs[i].price==0,"No made-up pump on an island")
 var path:=Plan.rows_for([11,1,8,2,12,0])
 path[3].pin=true;path[4].intent="Pick up"
 var optimizer:=Order.new()
 var order:=optimizer.suggest(f,path)
 check(not order.is_empty(),"Save an unnecessary return through the third sector")
 var beyond:=Plan.rows_for([11,1,8,14,20,10])
 beyond[3].pin=true;beyond[4].pin=true
 check(optimizer.suggest(f,beyond).is_empty(),"Avoid suggesting an impossible service")
 if not order.is_empty():
  print("COMPARE ",Plan.ids(path)," to ",Plan.ids(order.rows)," cost=",order.before.total," -> ",order.after.total," seconds=",order.before.seconds," -> ",order.after.seconds)
  check(order.rows[3]==path[3] and order.rows[4]==path[4] and order.rows.back().id==0,"Pin, job and endpoint are fixed")
  check(Plan.ids(path)==[11,1,8,2,12,0],"Order only a suggestion")
  for candidate in [[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]:
   var offer:=Plan.forecast(f,[path[candidate[0]].id,path[candidate[1]].id,path[candidate[2]].id,2,12,0])
   if offer.beyond==order.after.beyond and offer.dry==order.after.dry:
    check(offer.total>=order.after.total,"Exhaustive small graph")
 var many:=Plan.rows_for([1,2,11,10,12,8,14,2,11,10,20,8])
 optimizer.suggest(f,many)
 check(optimizer.candidates<=221,"Bound the long-route search")
 check(not trip.store_template(f,"",path) and not trip.store_template(f,"bad",[path[0],path[0]]),"Reject malformed templates")
 ship.rows.append({})
 check(not trip.store_template(f,"bad",path) and trip.saved.is_empty(),"No template after failed write")
 ship.rows.pop_back()
 check(not trip.active(),"No side effects in the planner")

func run()->void:
 var language:=OS.get_environment("DECK_LANG")
 if language in L.LANGS:L.choose(L.LANGS.find(language))
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://personal-trip-"+str(Time.get_ticks_usec())
 ship._load_profile("navigator");ship._pause(false);ship.training.dismiss_intro()
 var f=ship.flight
 var helm=ship.instruments
 nav=f.avionics;chart=helm.chart;book=chart.ticket
 nav.world.pay_local(0,50);nav.fuel=60.;nav.raid.grace=3600.
 ship._open_quick();ship._visit("pilot");await frames(5)
 if ship.dock.visible:ship.dock.choose("back")
 var trip=nav.itinerary
 var editor=book.editor
 examples(f)
 nav.navigate_to(1)
 helm.open("Local");chart.browse(nav,0);chart.focus=8
 chart.act(chart.controls().find("Flight plan"));await frames(2)
 check(book.active and book.choices.size()==1,"Direct route to Table Isle")
 press(JOY_BUTTON_DPAD_DOWN);await frames(2)
 check(book.action=="stops","Reach personal stops by gamepad")
 press(JOY_BUTTON_B);await frames(3)
 check(editor.active and editor.rows.size()==1,"Enter without mapping conflict")
 if not editor.active:quit(1);return
 await choose(11)
 await choose(1,true)
 check(Plan.ids(editor.rows)==[8,1,11],"Insert before selected stop")
 await pointer("landing",true)
 await pointer("purpose")
 await pointer("pin")
 await pointer("later")
 check(editor.rows[1].pin and editor.rows[1].land and editor.rows[1].intent=="Explore" and editor.cursor==1,"Pinned and dry stop")
 await pointer("pin")
 await pointer("earlier")
 check(Plan.ids(editor.rows)==[1,8,11],"Move one stop")
 await pointer("return")
 check(Plan.ids(editor.rows)==[1,8,11,8,1,0],"Out and back by the actual departure point")
 await pointer("save")
 if editor.mode!="name":check(false,"Name entry");quit(1);return
 type_word("Weekend");await frames(2)
 check(editor.title=="Weekend","Typing E does not plot or launch")
 await photo("weekend")
 tap_key(KEY_ENTER);await frames(3)
 check(editor.mode=="edit" and trip.saved.size()==1 and trip.saved[0].name=="Weekend" and not trip.active(),"Save but do not set course")
 if trip.saved.is_empty():quit(1);return
 await pointer("remove")
 await pointer("saved");await pointer("delete");tap_key(KEY_ESCAPE);await frames(2)
 check(trip.saved.size()==1 and editor.mode=="saved","Cancel deletion")
 await pointer("load")
 check(editor.rows==trip.saved[0].stops and not trip.active(),"Reopen saved route in draft")
 await pointer("next")
 await photo("stops")
 await pointer("improve")
 check(editor.mode=="compare","Compare before taking a shortcut")
 if editor.mode=="compare":
  await photo("compare")
  var old:Array=editor.rows.duplicate(true)
  await pointer("cancel")
  check(editor.rows==old and not trip.active(),"Decline the new order")
  await pointer("improve");await pointer("apply")
  check(old!=editor.rows and not trip.active() and old==trip.saved[0].stops,"Optimisation changes draft only")
 tap_key(KEY_ESCAPE);await frames(2)
 check(book.active and not editor.active and nav.target==1 and not trip.active(),"Leave preview intact")
 await pointer("stops")
 await pointer("saved")
 await pointer("load")
 await pointer("plot")
 check(trip.pending==[1,8,11,8,1,0] and trip.wants_landing(1),"Named repeated stops with arrival preferences")
 check(not book.active and helm.page=="" and ship.computer.wallet.total()==50 and nav.fuel==60.,"Save without fuel purchase")
 helm.open("Chart");chart.act(chart.controls().find("Resume trip"));await frames(2)
 check(book.selected().stops==trip.pending,"Resume long list")
 await photo("resume")
 tap_key(KEY_ESCAPE);helm.open("")
 ship._load_profile("other");ship._pause(false)
 check(trip.saved.is_empty() and not trip.active(),"Captain isolation")
 ship._load_profile("navigator");ship._pause(false)
 check(trip.saved.size()==1 and trip.pending==[1,8,11,8,1,0] and trip.wants_landing(1) and trip.details[0].intent=="Explore","Restore all preferences")
 trip.docked(nav,8)
 check(trip.next()==1,"An unrelated arrival does not skip a call")
 nav.clear_course()
 check(not trip.active() and trip.saved.size()==1,"Clear a trip and keep its template")
 check(trip.store_template(f,"",[],0) and trip.saved.is_empty(),"Delete a bookmark")
 print("PASSAGE TEMPLATES: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
