# SPDX-License-Identifier: GPL-3.0-or-later
extends "pilot_training.gd"
## No chapter setters or completion callbacks. The regular deck, board, controls,
## flight physics, scanner, flower picker and cargo actions drive the guide.
var out:=OS.get_environment("VOYAGE_SHOTS")

# Goods are translated when the report is built, and row headings are
# translated later, by the board. Test these two stages independently.
func expected_voyage_text(source:String,domain:String)->String:
 if not ship.desktop_input:return source
 var locale=preload("res://scripts/game_language.gd")
 var translated:String=locale.t(source,domain)
 check(locale.current()=="en" or translated!=source,"Missing "+locale.current()+" text for "+source)
 return translated

func capture(label:String) -> void:
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 for i in 4:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(out.path_join(label+".jpg"),.95)==OK,label)

func stage(label:String) -> void:
 tick();tick()
 check(coach.lesson==label,"Expected %s, got %s %s"%[label,coach.lesson,str(coach.cue.slice(0,3))])

func run() -> void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var host=ship.avatar_client
 host.appearance_changed.disconnect(ship._appearance)
 host.unavailable.disconnect(ship._identity_lost);host.disconnect_host()
 ship.store.directory="user://first-flight-"+str(Time.get_ticks_usec())
 ship._load_profile("pilot");ship._pause(false);ship.set_physics_process(false)
 var avatar:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not avatar.is_empty():
  var descriptor:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(avatar))
  descriptor.profile=ship.profile;ship._appearance(descriptor)
 coach=ship.training
 var ok:=JOY_BUTTON_A if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_B
 var w=ship.walker
 var f=ship.flight
 var a=f.avionics
 var pc=ship.computer
 var menu=ship.menu
 tick()
 check(not paused and not coach.voyage,"Offline profile does not auto-start")
 var from_story:=OS.get_environment("VOYAGE_ECHO")=="1"
 if from_story:
  check(coach.trip.story.capture() and coach.trip.story.heard(),"A saved recording before the voyage")
  ship._pause(true);menu.open_journal();menu.journal.select_job(coach.trip.story.KEY)
 else:
  ship._pause(true);menu.open_training()
  await capture("training")
 if not from_story and not out.is_empty() and DisplayServer.get_name()!="headless":
  for tab in coach.TABS.size():
   menu.switch_training(tab)
   for i in coach.section(tab).size():
    var slot:int=i+int(tab==0)
    menu.items[slot].grab_focus()
    await process_frame
    await RenderingServer.frame_post_draw
    check(menu.highlighted==slot and menu.training_tab==tab,"Each lesson can be selected")
    var id:String=coach.section(tab)[i]
    if id in ["meal","scanner","dash"]:await capture(id)
  menu.switch_training(1);await capture("work")
  menu.items[4].grab_focus();await capture("refinery")
  menu.switch_training(5);await capture("academy")
  menu.items[2].grab_focus();await capture("docking")
  menu.switch_training(0)
 pad(ok);stage("walk")
 w.yaw+=.6;tick();w.is_moving=true;w.position.x+=1.3;tick()
 w.is_moving=false;w.velocity.y=2.0;tick();w.velocity=Vector3.ZERO
 stage("deck")
 var survey:=OS.get_environment("VOYAGE_SURVEY")
 if survey=="scan":
  # The first choice is on the deck. No computer, helm visit or booking
  # is needed before choosing an island instead of a freight contract.
  ship._pause(true);menu.open_training()
  var option:int=menu.items.find_custom(func(item):return item.text==coach.trip.text(coach.trip.SURVEY))
  check(option>=0,"Choose an island directly from the deck")
  if option<0:quit(2);return
  menu.items[option].pressed.emit();stage("chart")
  check(not w.seated and pc.freight.manifest().is_empty(),"No helm transfer or hidden order")
  ship._open_quick();ship._visit("pilot");tick()
 else:
  ship._open_quick();ship._visit("computer");tick();pc.close()
  ship._open_quick();ship._visit("pilot");stage("booking")
 if survey!="":
  if survey!="scan":ship._pause(true);menu.open_training();menu.survey();stage("chart")
  check(coach.trip.target==1 and not a.world.devices.online(),"Survey needs no module")
 else:
  ship._leave_pilot();await preload("res://tests/helm_wait.gd").settle(ship.walker);tick()
  ship._open_quick()
  ship._visit("cargo");tick()
  check(a.world.devices.online() and not pc.visible and ship.store.personal_modules.is_empty(),"Install manually at shelf once")
  ship._open_quick();ship._visit("pilot");tick()
  ship._show_dock();ship.dock.choose("services");pc.portal.choose("jobs");tick();tick()
  check(pc.items[0].id=="freight-15","First delivery")
  await capture("board")
  pc.activate();tick()
  check(pc.freight.manifest().get("stage")==2 and a.target!=15,"Accept without stealing the helm")
  coach.trip.survey_only()
  check(not coach.trip.survey_allowed() and not coach.trip.progress.field_only,"A real order takes precedence over a survey")
  if not failures.is_empty():quit(2);return
  pc.activate()
  var book=menu.journal
  check(book.actions[0].text=="Untrack" and ship.store.tracked_job.begins_with("cargo/"),"First load has a pin before choosing Route")
  book.trigger(1);book.trigger(0)
  if ship.paused:menu.back()
  if pc.visible:pc.close()
  if ship.dock.visible:ship.dock.choose("back")
  stage("chart")
  check(a.target==15 and ship.store.tracked_job.begins_with("cargo/"),"Track and plot from journal")
  if not out.is_empty():
   ship._pause(true);menu.open_training();await capture("manifest");ship._pause(false)
  a.navigate_to(8)
  coach._switch_pilot();coach.begin_voyage();stage("chart")
  check(a.target==8 and pc.freight.manifest().dest==15,"Resume preserves a diversion and shipment")
  pad(JOY_BUTTON_DPAD_UP);pad(ok)
  ship.instruments.chart.focus=15;tick()
  pad(ok);tick()
  check(a.target==15,"Pilot explicitly replots the destination")
  if coach.lesson=="chart":
   pad(JOY_BUTTON_DPAD_UP);pad(ok);ship.instruments.chart.focus=15;tick()
  ship.instruments.clear();stage("flight")
  pad(ok);advance(2)
  for i in 20:f.tick(.05,Vector2(.9,0),0,0,Vector2.ZERO,false)
  tick();f.throttle=.25;advance(.45)
  Input.action_press("pilot_brake")
  for i in 35:f.tick(.05,Vector2.ZERO,0,0,Vector2.ZERO,true)
  tick();Input.action_release("pilot_brake")
  stage("approach")
  pad(ok);advance(2)
  check(f.autopilot.active() and coach.step==1,"Guide explains how to take over")
  pad(ok);tick()
  check(not f.autopilot.active() and coach.step==2 and a.target==15,"Manual takeover preserves destination")
  pad(ok);arrive()
  pad(ok);tick();pad(ok);tick()
  check(ship.instruments.page=="Landing","Confirm a landing method after clearance")
  pad(ok);advance(12)
  check(f.mode==f.Mode.BERTH and f.berth==6,"Docked with clearance")
  stage("receipt")
  ship._show_dock()
  var balance:int=a.world.captain_credits
  ship.store.writable=false;ship.dock.choose("freight");tick()
  check(coach.lesson=="receipt" and coach.trip.paid=="" and a.world.captain_credits==balance,"Failed save gives no receipt")
  ship.store.writable=true;pc.activate();stage("shore")
  check(a.world.captain_credits>balance and not coach.trip.paid.is_empty(),"Only a real delivery advances the guide")
  await capture("paid")
  pc.close();ship.dock.hide();tick()
  var receipt:String=coach.trip.paid
  coach._switch_pilot();coach.begin_voyage();stage("shore")
  check(coach.trip.paid==receipt and a.world.captain_credits>balance,"Restore the display receipt without issuing credits")
  check(coach.trip.target==1 and a.target!=1,"Suggest a nearby island without taking the helm")
 a.navigate_to(1);pad(ok);advance(2);pad(ok);arrive()
 pad(ok);tick()
 check(ship.instruments.page=="Landing","Open landing methods on the island")
 pad(ok);advance(12)
 check(f.berth==1,"Island arrival without pad request")
 stage("scanner")
 ship._leave_pilot();await preload("res://tests/helm_wait.gd").settle(ship.walker);ship._open_quick();ship._visit("dock_lift");tick()
 for i in 20:ship._physics_process(.1)
 tick()
 check(ship.outside and ship.garden.visible,"Take the real lift")
 if avatar!="":
  ship.kit.select_slot(1);tick();w.field_aiming=true;tick()
  ship.kit.locked="sunbell";ship.kit.held=true;tick()
 ship.kit.record("sunbell");ship.kit.held=false;stage("sample")
 check(ship.store.field_scans.has("sunbell") and ship.store.botany.is_empty(),"Reading cannot award materials")
 if survey=="scan":
  check(coach.trip.can_finish_scan(),"Offline gear allows the recorded discovery")
  ship._pause(true);menu.open_training();menu.finish_scan()
  tick();check(ship.outside and not paused,"Report waits for return aboard")
 else:
  ship.garden.open()
  var e:=InputEventKey.new();e.pressed=true;e.physical_keycode=KEY_ENTER
  for i in ship.garden.ripe.duplicate():
   if ship.garden.active:ship.garden.selected=i;ship.garden.control(e)
  stage("hold")
 ship._interact()
 for i in 20:ship._physics_process(.1)
 check(not ship.outside,"Board through the same lift")
 if survey!="":
  for i in 8:tick()
  check(paused and menu.page=="voyage_end","Report without opening Cargo or Refinery")
  if from_story:check(coach.trip.story.record.get("outcome")=="survey" and coach.trip.story.tab()==menu.journal.HISTORY,"A real scan closes the chapter")
  var report=coach.trip.results()
  var row:=["scan","DISCOVERY"] if survey=="scan" else ["sample","COLLECTED"]
  check(report==[[row[0],row[1],expected_voyage_text("Sunbell","goods")]],"Only the actual island discovery or sample, in the chosen language")
  check(not a.world.devices.online() and pc.wallet.total()==0,"No silent fit or payment")
  print("VOYAGE ",survey,": ","PASS" if failures.is_empty() else str(failures))
  ship.queue_free();await process_frame;quit(int(not failures.is_empty()));return
 ship._open_quick();ship._visit("cargo");tick()
 check(pc.visible and pc.page==1 and coach.step==2,"Sample in cargo")
 check(pc.access.device=="cargo" and coach.cue[0]==coach._back(),"The physical rack cannot open a remote refinery")
 pc.close();tick()
 check(coach.cue[0]==coach._stations() and coach.step==2,"Remember the sample en route to the upper deck")
 ship._open_quick();ship._visit("refinery");tick()
 check(ship.fabricator.visible and ship.fabricator.processor and coach.cue[0]==ship.prompts.glyph("tab_pair"),"Select the matching sample category")
 pad(JOY_BUTTON_RIGHT_SHOULDER);stage("finish")
 check(ship.fabricator.visible and ship.store.botany.get("sunbell",{}).get("days",[]).size()==1,"Preview costs nothing")
 ship.fabricator.close();pc.close()
 for i in 5:tick()
 check(paused and menu.page=="voyage_end" and not coach.voyage,"Guide offers next activities")
 check(coach.trip.results().size()==3 and coach.trip.results()[1]==["sample","COLLECTED",expected_voyage_text("Sunbell","goods")],"Show only real delivery, inspected sample and matching recipe")
 await capture("next")
 menu.back()
 coach._switch_pilot()
 check(coach.trip.progress.decision=="complete" and coach.trip.caption().begins_with(expected_voyage_text("Replay voyage","voyage")),"Replay is optional")
 if from_story:check(coach.trip.story.record.get("outcome")=="voyage" and coach.trip.story.tab()==menu.journal.HISTORY,"The actual trip reaches History")
 var after:int=a.world.captain_credits
 coach.begin_voyage();coach.stop()
 check(a.world.captain_credits==after and ship.store.botany.get("sunbell",{}).get("days",[]).size()==1,"Replay does not mint or spend")
 print("VOYAGE ROUTE: ","PASS" if failures.is_empty() else str(failures))
 ship.queue_free();await process_frame;quit(int(not failures.is_empty()))
