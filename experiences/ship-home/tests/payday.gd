# SPDX-License-Identifier: GPL-3.0-or-later
extends "mission_route.gd"
const Language=preload("res://scripts/game_language.gd")
var payday
var dialog
var back:int

func arrive_at(berth:int):
 if ship.outside:ship._outside(false)
 f.reset(berth);ship.store.berth=berth
 ship.studio.set_exit_height(f.GROUND_Y)
 ship._outside(true)
 w.global_position=ship.studio.exit_lift.global_position+Vector3.UP*.08
 w.velocity=Vector3.ZERO;w.reset_physics_interpolation()
 await frames(9);payday.refresh(.5)

func greet(berth:int):
 var room=f.station_rooms[berth]
 var person=payday.worker(room)
 if not person:check(false,"Station clerk on duty");return
 # Stand to the right of the actual employee, away from both warehouse keys.
 w.global_position=room.workbench.to_global(Vector3(.7,.08,2.27))
 w.velocity=Vector3.ZERO;w.yaw=PI*.5;w.pitch=-.1;w.reset_physics_interpolation()
 await frames(5)
 check(ship._station()=="stock_clerk","Speak beside the counter: "+ship._station())
 ship._interact();await frames(4)
 check(dialog.visible and dialog.talk.page!="" and room.workbench.chatting,"Worker answers in person")
 check(dialog.heading.text.contains(payday.name_for(ship.passage_site())),"Sender matches the employee on duty")

func finish():
 print("FIRST PAY: ","PASS" if failures.is_empty() else str(failures))
 ship.queue_free();await process_frame;quit(int(not failures.is_empty()))

func run():
 var display=root.get_node("GameDisplay")
 back=JOY_BUTTON_B if display.south_accept(0) else JOY_BUTTON_A
 if out!="":
  display.bindings=load("res://title/bindings.gd").new()
  Language.choose(Language.LANGS.find(OS.get_environment("VOYAGE_LANGS")))
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var host=ship.avatar_client
 host.appearance_changed.disconnect(ship._appearance)
 host.unavailable.disconnect(ship._identity_lost);host.disconnect_host()
 ship.store.directory="user://payday-"+str(Time.get_ticks_usec())
 display.set_meta(&"boarding_call",{"key":"pilot".sha256_text(),"name":"Nika"})
 ship._load_profile("pilot");ship._pause(false)
 coach=ship.training;w=ship.walker;f=ship.flight;pc=ship.computer;gps=ship.beacons
 var avatar:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if avatar!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(avatar))),"Clothed pilot")
 await frames(9);tick();coach.dismiss_intro()
 payday=coach.trip.payday;dialog=ship.survey
 preload("cargo_fixture.gd").fit(ship)
 await arrive_at(0);await greet(0)
 if not failures.is_empty():await finish();return
 await capture("payday-01-hello")
 pad(JOY_BUTTON_RIGHT_SHOULDER)
 check(dialog.talk.page=="why","Ask how the next shift works")
 pad(back)
 check(not dialog.visible and w.walking and pc.freight.manifest().is_empty() and payday.facts.is_empty(),"Cancel without taking the job")
 await greet(0);dialog.other.pressed.emit();dialog.other.pressed.emit()
 check(dialog.talk.page=="later" and pc.freight.manifest().is_empty(),"Defer without buying a contract")
 dialog.close();await greet(0)
 dialog.primary.pressed.emit()
 check(pc.visible and not dialog.visible and pc.page==pc.BOARD,"Open the ordinary jobs board")
 if not failures.is_empty():await finish();return
 var lot:Dictionary=pc.items[pc.index].shipment
 var worker:String=payday.name_for(lot.dest)
 check(lot.dest==15 and worker!="" and not payday.facts.has("delivery"),"A real customer at the other end")
 await capture("payday-02-offer")
 pc.activate();pc.close()
 check(ship.store.tracked_job!="" and not payday.facts.has("delivery"),"Loading is not a delivery")
 await arrive_at(f.lab.SITE);await greet(f.lab.SITE)
 check(dialog.heading.text.contains(worker) and payday.display.parts.is_empty(),"Meet the receiver before handing over the load")
 await capture("payday-03-before")
 dialog.primary.pressed.emit()
 var at:int=pc.items.find_custom(func(row):return row.get("lot")==lot.id and row.get("operation")=="deliver")
 if at<0:check(false,"Delivery on the warehouse page");await finish();return
 pc.select(at)
 var world=f.avionics.world
 var cash:int=world.captain_credits
 ship.store.writable=false;pc.activate();ship.store.writable=true
 check(not payday.facts.has("delivery") and world.captain_credits==cash,"No case or payment before the receipt")
 pc.activate();payday.refresh(.5)
 check(payday.facts.get("delivery",{}).get("id")==lot.id and world.captain_credits==cash+lot.fee,"First signed shipment pays once")
 if not failures.is_empty():await finish();return
 await capture("payday-04-signed")
 pc.close();await greet(f.lab.SITE)
 check(dialog.talk.page=="thanks" and payday.display.parts.size()==1,"The same employee and one visible case")
 await capture("payday-05-after")
 dialog.primary.pressed.emit()
 check(dialog.talk.page=="pier","Conversation at the pier")
 dialog.other.pressed.emit()
 check(dialog.talk.page=="field","Field request from Dr. Neri")
 await capture("payday-06-field")
 dialog.other.pressed.emit()
 ship.store.writable=false;dialog.primary.pressed.emit();ship.store.writable=true
 check(dialog.visible and not world.record.memories.has("lead") and ship.store.tracked_job=="","A failed introduction leaves no mission")
 dialog.primary.pressed.emit()
 check(not dialog.visible and world.record.memories.has("lead") and not world.record.memories.has("met"),"A destination, not a signed encounter")
 check(ship.store.tracked_job==world.Ticket.CASE and world.captain_credits==cash+lot.fee,"One pin, no additional credit")
 var receipt:Dictionary=payday.facts.delivery.duplicate()
 ship._load_profile("other");ship._pause(false);tick()
 check(payday.facts.is_empty() and payday.display.parts.is_empty(),"No other pilot’s case")
 ship._load_profile("pilot");ship._pause(false);tick()
 await arrive_at(f.lab.SITE)
 check(payday.facts.get("delivery")==receipt and payday.display.parts.size()==1 and f.avionics.world.captain_credits==cash+lot.fee,"Restore the case, not a second payment")
 check(f.avionics.world.record.memories.has("lead") and ship.store.tracked_job==world.Ticket.CASE,"The lead survives a profile switch")
 # An already known introduction only closes the visit, even with a new lesson.
 coach.begin_voyage();await greet(f.lab.SITE)
 dialog.primary.pressed.emit();dialog.primary.pressed.emit()
 check(not dialog.visible and coach.voyage and not f.avionics.world.record.memories.has("met"),"Farewell cannot pause an active guide")
 coach.stop()
 # Independent branch, no cargo board or dispatch work.
 display.set_meta(&"boarding_call",{"key":"field".sha256_text(),"name":"Ari"})
 ship._load_profile("field");ship._pause(false);tick();coach.begin_voyage()
 coach.trip.survey_only();await arrive_at(1);tick()
 ship.store.writable=false;ship.kit.record("sunbell");ship.store.writable=true
 check(not payday.facts.has("study"),"A failed scan cannot put a fake result on the desk")
 ship.kit.record("sunbell");tick()
 check(payday.facts.get("study",{}).get("id")=="sunbell","Recorded field report")
 if not failures.is_empty():await finish();return
 var sender:String=payday.facts.study.call
 check(sender=="Ari" and receipt.call=="Nika","Each case bears its own authenticated sender")
 coach.stop();ship._load_profile("field");ship._pause(false);tick()
 await arrive_at(f.lab.SITE)
 check(sender!="" and payday.facts.study.call==sender and payday.display.parts.size()==1,"Research label and original sender survive reload")
 check(not f.avionics.world.devices.online() and f.avionics.world.captain_credits==0 and not payday.facts.has("delivery"),"Scan-only has no false cargo or fee")
 w.global_position=f.lab.keeper.global_position+Vector3.FORWARD*1.55
 w.yaw=PI;w.pitch=-.10;w.velocity=Vector3.ZERO;w.reset_physics_interpolation()
 await frames(5);ship._interact()
 check(dialog.visible and dialog.talk.page=="" and dialog.primary.visible and dialog.body.text.contains(sender),"Neri acknowledges the author and keeps both established choices")
 await capture("payday-07-neri")
 dialog.close()
 await finish()
