# SPDX-License-Identifier: GPL-3.0-or-later
extends "payday.gd"
## One campaign across process restarts. From an imported project and one
## isolated XDG_DATA_HOME, run --headless -s tests/return_chain.gd --
## <fresh numeric run id> <phase> in order. With no arguments the same test
## reloads the main scene between phases. No account, mission or grant stubs.
## Only the walks to the flower, back from the flower and to both of Sella’s
## meetings use movement input. Other shore visits start beside the worker
## or return lift. Course selection, flights, lifts and receipts use the game.
const STOPS=["signal","island","freight","pier","crossing","canal"]
const Ticket=preload("res://scripts/orchard_passage.gd")
const Wait=preload("res://tests/helm_wait.gd")
var ok:int
var menu
var story
var world
var book

func load_pilot(key:String):
 var display=root.get_node("GameDisplay")
 ok=JOY_BUTTON_A if display.south_accept(0) else JOY_BUTTON_B
 display.set_meta(&"boarding_call",{"key":"voyager".sha256_text(),"name":"Mira"})
 ship=load("res://main.tscn").instantiate()
 root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://voyage-chain-"+key
 ship._load_profile("voyager");ship._pause(false)
 ship.set_physics_process(false)
 coach=ship.training;gps=ship.beacons;w=ship.walker;f=ship.flight;pc=ship.computer
 story=coach.trip.story;payday=coach.trip.payday;dialog=ship.survey
 world=f.avionics.world;book=ship.menu.journal;menu=ship.menu
 tick();refresh()
 check(ship.store.writable,"Readable pilot · "+ship.store.error)

func summary(phase:String):
 print("CHAIN ",phase," · ",world.now," s · berth ",f.berth," · ",story.record.get("phase","new"),
  " · ",coach.trip.progress.decision," · ",world.captain_credits," cr · ",ship.store.tracked_job," · ",world.record.memories)

func click(key:String):
 var panel=book.recording
 var i:int=panel.keys.find(key)
 check(i>=0 and panel.visible,"Recording action "+key+" in "+str(panel.keys))
 if i>=0:book.actions[i].pressed.emit()

func journal_signal():
 ship._pause(true);menu.open_journal()
 book.section(story.tab());book.select_job(story.KEY)
 check(book.recording.visible,"Open signal from Journal")

func call_station(key:String):
 ship._open_quick();ship._visit(key);tick()

func lift():
 for i in 21:ship._physics_process(.1)
 tick();refresh()

func go_out():
 if ship.dock.visible:ship.dock.choose("back")
 if w.seated:
  ship._leave_pilot()
  await Wait.settle(w)
 call_station("dock_lift");lift()
 check(ship.outside,"Exit to the pier")

func return_aboard():
 w.global_position=ship.studio.exit_lift.global_position+Vector3.UP*.08
 w.velocity=Vector3.ZERO;w.reset_physics_interpolation()
 check(ship._station()=="dock_lift","Find the dock lift")
 ship._interact();lift()
 check(not ship.outside,"Return to the ship")

func fly(goal:int):
 if not w.seated:call_station("pilot")
 if ship.dock.visible:ship.dock.choose("back")
 var a=f.avionics
 check(w.seated and (a.arrival_target==goal or (a.route<0 and a.target==goal) or a.navigate_to(goal)),"Choose "+a.CATALOG[goal].name)
 if not failures.is_empty():return
 pad(ok);advance(2)
 # A nearby harbour can clear the pad before autopilot engages.
 for i in 6:
  if ship.instruments.page=="Landing":break
  pad(ok);tick()
  if f.autopilot.active():arrive()
 check(ship.instruments.page=="Landing","Landing clearance at "+a.CATALOG[goal].name+" · "+a.reply)
 if not failures.is_empty():return
 pad(ok)
 # The home tick records a landing and lets actual passengers off.
 for i in 180:
  ship._physics_process(.1)
  if f.mode==f.Mode.BERTH:break
 tick()
 check(f.mode==f.Mode.BERTH and f.berth==a.CATALOG[goal].site and ship.store.berth==f.berth,"Land and save at "+a.CATALOG[goal].name)
 if ship.dock.visible:ship.dock.choose("back")
 tick()

func initial_signal():
 check(f.berth==0 and story.record.is_empty() and payday.facts.is_empty(),"New pilot")
 for i in 56:tick()
 check(story.preview>0. and story.record.get("call")=="Mira","Receive the call on the deck")
 call_station("radio-scanner")
 var event=InputEventAction.new();event.action="pick_item";event.pressed=true
 pc._input(event);click("listen");click("later")
 if pc.visible:pc.close()
 check(story.tab()==book.LATER and not story.record.heard and not coach.voyage,"Leave the receiver and postpone the call")
 journal_signal();click("free")
 check(not paused and story.record.get("phase")=="free" and not coach.voyage,"Choose free travel without losing the signal")

func first_island():
 check(story.tab()==book.LATER and story.record.get("call")=="Mira","Deferred call after restart")
 if not failures.is_empty():return
 journal_signal();click("listen");click("text");click("summary");click("voyage");stage("walk")
 ship._pause(true);menu.open_training()
 var index:int=menu.items.find_custom(func(b):return b.text==coach.trip.text(coach.trip.SURVEY))
 check(index>=0,"Offer the island immediately")
 if index<0:return
 menu.items[index].pressed.emit();stage("chart")
 fly(1)
 if not failures.is_empty():return
 await go_out()
 if not failures.is_empty():return
 await follow("garden")
 if not failures.is_empty():return
 var kit=ship.kit
 kit.select_slot(1);await frames(20)
 var mark=kit.local_sample("sunbell")
 if not is_instance_valid(mark):check(false,"Living Sunbell beside the path");return
 var original:Transform3D=w.camera.transform
 w.camera.look_at(mark.global_position)
 w.camera.global_position-=w.camera.global_basis.x*w.camera.h_offset
 check(kit.scan_target()=="sunbell" and kit.slot==1,"Aim the field scanner at Sunbell")
 var event=InputEventAction.new();event.action="field_use";event.pressed=true
 kit.input_event(event)
 for i in 20:kit.tick(.1);tick()
 event.pressed=false;kit.input_event(event)
 w.camera.transform=original
 check(kit.known("sunbell") and ship.store.botany.is_empty(),"A scan leaves the flowers on the island")
 check(coach.trip.can_finish_scan(),"An actual scan permits a report")
 ship._pause(true);menu.open_training();menu.finish_scan();tick()
 await follow("dock_lift")
 if not failures.is_empty():return
 ship._interact();lift()
 check(not ship.outside,"Return from the survey by following the marker")
 for i in 8:tick()
 check(paused and menu.page=="voyage_end" and story.record.get("outcome")=="survey","Finish the chapter with a field report")
 check(not world.devices.online() and payday.facts.get("first")=="study" and world.captain_credits==0,"One study, no shipment")
 check(payday.brief().contains("Lantern Biostation") and payday.brief().contains("Mira"),"Report names the lab and the pilot")
 menu.back()

func freight():
 check(f.berth==1 and story.tab()==book.HISTORY and payday.facts.get("first")=="study","Resume the field route at the island")
 check(pc.freight.manifest().is_empty() and not coach.voyage,"Normal play is free after the report")
 journal_signal();click("replay");click("summary");ship._pause(false)
 check(story.tab()==book.HISTORY and not coach.voyage,"Replay the signal without restarting the voyage")
 call_station("cargo")
 check(world.devices.online() and ship.store.personal_modules.is_empty(),"Use the original board after a scan-only voyage")
 fly(0)
 if not failures.is_empty():return
 await go_out()
 if not failures.is_empty():return
 await greet(0)
 if not failures.is_empty():return
 dialog.primary.pressed.emit()
 var at:int=pc.items.find_custom(func(item):return item.get("shipment",{}).get("dest")==15)
 check(pc.page==pc.BOARD and at>=0,"Mina offers a shipment to Lantern Biostation")
 if at<0:return
 pc.select(at);pc.activate()
 var lot:Dictionary=pc.freight.manifest()
 if lot.is_empty():check(false,"Load at the counter");return
 check(lot.dest==15 and lot.stage==2,"A real freight job alongside the existing study")
 pc.close();return_aboard()
 fly(lot.dest)
 if not failures.is_empty():return
 await go_out()
 if not failures.is_empty():return
 await greet(f.lab.SITE)
 if not failures.is_empty():return
 dialog.primary.pressed.emit()
 at=pc.items.find_custom(func(row):return row.get("lot")==lot.id and row.get("operation")=="deliver")
 if at<0:check(false,"Hand over the same lot");return
 pc.select(at);pc.activate();pc.close();payday.refresh(.5)
 check(payday.facts.get("delivery",{}).get("id")==lot.id and world.captain_credits==lot.fee,"The delivery pays exactly once")
 await greet(f.lab.SITE)
 check(dialog.talk.page=="thanks","Visit Iva after signing")
 dialog.primary.pressed.emit();dialog.primary.pressed.emit()
 check(ship.store.tracked_job==Ticket.CASE and world.record.memories.has("lead"),"A pin from the person who received the shipment")
 return_aboard()

func follow_journal()->int:
 ship._pause(true);menu.open_journal()
 book.section(book.ACTIVE);book.select_job(Ticket.CASE)
 if book.pages.is_empty():check(false,"Active journal entry for the passage");return -1
 var goal:int=book.pages[book.index].get("goal",-1)
 check(book.pages[book.index].key==Ticket.CASE and goal>=0,"Destination in the active journal")
 if goal>=0:
  book.trigger(1);book.trigger(0)
  var a=f.avionics
  check(a.target==goal or a.arrival_target==goal,"The journal sets the real course · "+book.message)
 ship._pause(false)
 return goal

func visit(key:String):
 if not failures.is_empty():return
 refresh()
 if not ship.orchard.objects.has(key):check(false,"Missing "+key);return
 var point:Vector3=ship.orchard.objects[key].global_position
 check(gps.marker.is_finite(),"The pin is visible at the boarding lift")
 await follow("orchard/"+key)
 check(gps.marker.is_finite() and gps.marker.distance_to(point)<2.,"The shore pin reaches "+key)
 if failures.is_empty():ship._interact()

func choose(key:String):
 var idx:int=pc.items.find_custom(func(item):return item.get("orchard")==key)
 if idx<0:check(false,"Missing conversation action "+key);return
 pc.select(idx);pc.activate()

func pier():
 check(payday.facts.has_all(["study","delivery"]) and ship.store.tracked_job==Ticket.CASE,"Keep both contributions and the new destination")
 var note:String=payday.brief()
 check(note.contains("Mira") and note.contains(payday.name_for(15)) and note.contains("Lantern Biostation"),"Both results in the original journal entry")
 var goal:=follow_journal()
 check(goal==Ticket.ORCHARD,"Return to Echo Orchard")
 if not failures.is_empty():return
 fly(goal)
 if not failures.is_empty():return
 await go_out()
 await visit("met")
 if not failures.is_empty():return
 check(world.record.memories.has("met") and world.passengers()==0,"The gardener is still waiting")
 choose("later")
 check(world.record.memories.has("later") and ship.store.tracked_job=="","Return later without a hidden booking")
 pc.close();return_aboard()

func crossing():
 ship._pause(true);menu.open_journal()
 book.section(book.LATER);book.select_job(Ticket.CASE)
 check(not book.pages.is_empty() and book.pages[book.index].key==Ticket.CASE,"Resume the deferred request")
 if not failures.is_empty():return
 book.trigger(0);ship._pause(false)
 check(ship.store.tracked_job==Ticket.CASE,"Resume from the journal")
 await go_out();await visit("met")
 if not failures.is_empty():return
 choose("boarded")
 check(world.passengers()==1 and world.record.memories.has("boarded"),"The gardener boards")
 pc.close();return_aboard()
 var goal:=follow_journal()
 check(goal==Ticket.ATOLL,"Through to Glass Atoll")
 if not failures.is_empty():return
 fly(goal)
 check(world.passengers()==0 and world.record.memories.has("arrived"),"She disembarks at the canal town")

func canal():
 check(f.berth==f.atoll_berth and ship.store.tracked_job==Ticket.CASE and payday.facts.has("delivery"),"The walk survives a restart")
 if not failures.is_empty():return
 await go_out();await visit("thanks")
 if not failures.is_empty():return
 check(world.record.memories.has("thanks") and ship.store.tracked_job=="","Talk at the two apple trees")
 if not pc.visible or pc.page!=pc.THROUGH or pc.items.is_empty():check(false,"Sella answers by the canal");return
 check(pc.items[0].body==Ticket.t(ship,"“Thank you! Now Nila has a little piece of our orchard.”"),"A reply here, not a second invitation to the canal")
 for key in Ticket.CLUES:
  var option:int=pc.items.find_custom(func(row):return row.get("orchard")=="hint-"+key)
  if option<0:check(false,"Clue available without a handbook · "+key);return
  pc.select(option)
  check(pc.items[option].goal==Ticket.STOPS[key] and pc.action.visible and not pc.action.disabled,"Course available from the answer · "+key)
 choose("hint-recorder")
 var a=f.avionics
 check(a.target==Ticket.ORCHARD or a.arrival_target==Ticket.ORCHARD,"The recorder hint sets a real course")
 var payment:int=payday.facts.delivery.fee
 check(world.captain_credits==payment and world.record.count("passengers")==1,"One paid lot, one unpaid favour")
 pc.close();return_aboard()
 ship._pause(true);menu.open_training();menu.begin_voyage();tick()
 ship._pause(true);menu.open_training();menu.stop_training();ship._pause(false);tick()
 check(world.devices.online() and ship.store.personal_modules.is_empty() and world.captain_credits==payment,"No second board or pay on replay")
 check(not coach.voyage and story.tab()==book.HISTORY and world.record.memories.has("thanks"),"Stopping an optional lesson keeps the original ending")

func run():
 var args:=OS.get_cmdline_user_args()
 var key:=str(Time.get_ticks_usec())
 var phases:=STOPS.duplicate()
 if not args.is_empty():
  if args.size()!=2 or not args[0].is_valid_int() or args[1] not in STOPS:
   push_error("Expected a numeric run id and one of "+str(STOPS));quit(2);return
  key=args[0];phases=[args[1]]
 for part:String in phases:
  load_pilot(key)
  # Synchronize the shore colliders before checking the lift path.
  await frames(3)
  if not failures.is_empty():break
  summary("load "+part)
  if part!="signal" and story.record.is_empty():
   check(false,"Missing earlier checkpoint · "+part);ship.queue_free();await process_frame;break
  match part:
   "signal":initial_signal()
   "island":await first_island()
   "freight":await freight()
   "pier":await pier()
   "crossing":await crossing()
   "canal":await canal()
  if failures.is_empty():
   check(ship.store.save(ship.rows),"Save progress at "+part)
   summary("exit "+part)
  ship.queue_free();await process_frame
  if not failures.is_empty():break
 print("RETURN CHAIN: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
