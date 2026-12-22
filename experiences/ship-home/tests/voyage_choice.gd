# SPDX-License-Identifier: GPL-3.0-or-later
extends "voyage_route.gd"
## The coach follows the real module, inventory, freight and discovery state.
## Use an isolated profile and the same Training actions as the player.

func option(label:String) -> Button:
 var index:int=ship.menu.items.find_custom(func(b):return b.text==coach.trip.text(label))
 return ship.menu.items[index] if index>=0 else null

func run() -> void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var host=ship.avatar_client
 host.appearance_changed.disconnect(ship._appearance)
 host.unavailable.disconnect(ship._identity_lost);host.disconnect_host()
 ship.store.directory="user://voyage-choice-"+str(Time.get_ticks_usec())
 ship._load_profile("pilot");ship._pause(false);ship.set_physics_process(false)
 var avatar:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not avatar.is_empty() and not out.is_empty():
  var descriptor:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(avatar))
  descriptor.profile=ship.profile;ship._appearance(descriptor)
 coach=ship.training
 var trip=coach.trip
 var w=ship.walker
 var a=ship.flight.avionics
 var slots=a.world.devices
 var pc=ship.computer
 var menu=ship.menu
 tick()
 ship._pause(true);menu.open_training();menu.begin_voyage()
 stage("walk")
 check(trip.survey_allowed() and not slots.online() and ship.store.personal_modules.get(slots.MATRIX)==1,"Only the starter board, survey available from the first step")
 w.yaw+=.6;tick();w.is_moving=true;w.position.x+=1.3;tick()
 w.is_moving=false;w.velocity.y=2.0;tick();w.velocity=Vector3.ZERO
 stage("deck")
 ship._open_quick();ship._visit("computer");tick();pc.close();tick()
 check(coach.step==1 and coach.cue.back()==trip.text(trip.SURVEY),"Present the two routes before taking the helm")
 await capture("choice")
 ship._pause(true);menu.open_training()
 check(option(trip.SURVEY)!=null and option(trip.READING)==null,"Offer a survey without an order or an invented reading")
 await capture("training-choice")
 ship._pause(false)
 w.position=ship.studio.lift.position+Vector3.UP*.08
 w.reset_physics_interpolation();tick()
 check(ship._station()=="lift" and coach.cue[0]==ship.prompts.action_symbol() and coach.cue[1]==trip.text("Ride down to Cargo Hold"),"Guide to the shelf at the deck lift")
 await capture("lift")
 ship._interact()
 for frame in 20:ship._physics_process(.1)
 tick()
 check(not ship.riding and w.position.y<ship.Art.LOWER_Y+.6 and coach.cue[1].contains(trip.text("Find Cargo Hold")),"Guide from the lower lift to Cargo")
 check(ship.approach_station("cargo"),"Reach Cargo Hold")
 tick()
 check(coach.cue[0]==ship.prompts.action_symbol() and coach.cue[1]==trip.text("Fit compression module"),"Use the active binding")
 await capture("shelf")
 ship._interact();tick()
 check(slots.online() and ship.store.personal_modules.is_empty() and coach.cue[1]==trip.text("Stations → Cockpit"),"Fitting once replaces the hint with a useful next step")
 check(coach.step==1 and trip.survey_allowed(),"The module does not commit the pilot to a delivery")
 await capture("ready")
 ship.galley.life.meals.greens=1
 check(ship.store.locker.move(ship,"meal","greens",1)=="","Move a personal item to the hold")
 tick();ship._interact();tick()
 check(pc.visible and pc.page==1 and pc.items.any(func(row):return row.get("locker")==["meal","greens"]),"The same shelf opens personal items")
 pc.close();ship._open_quick();ship._visit("computer");tick()
 pc.open(1);tick()
 check(pc.items.any(func(row):return row.get("locker")==["meal","greens"]),"The computer sees the same item")
 pc.close()
 coach._switch_pilot();coach.begin_voyage();stage("deck")
 check(coach.step==1 and slots.online() and ship.store.personal_modules.is_empty(),"No second grant or repeated install on resume")
 # A second ship has its own factory equipment. Neither ship can mint a
 # starter board by loading the checkpoint or switching back and forth.
 var fleet=ship.store.Fleet
 ship.store.parked[fleet.INDUSTRIAL]=fleet.build_order(ship.store,ship.flight.berth)
 for model in [fleet.INDUSTRIAL,fleet.HOME]:
  var result:String=fleet.change(pc,model)
  slots=a.world.devices;tick()
  check(ship.store.model==model and slots.online() and ship.store.personal_modules.is_empty(),"Respect fitted modules on "+model+" · "+result)
  check(trip.survey_allowed() and coach.cue[1]!=trip.text("Fit compression module"),"An equipped hull can take either route")
 ship._open_quick();ship._visit("pilot");stage("booking")
 check(coach.cue[1]==trip.text("Open port services"),"A fitted ship can go straight to port services")
 pc.captain_freight.writing=true
 tick();trip.survey_only()
 check(not trip.survey_allowed() and coach.cue.back()=="" and not trip.progress.field_only,"A pending write cannot switch to survey")
 pc.captain_freight.writing=false
 ship._leave_pilot();await preload("res://tests/helm_wait.gd").settle(ship.walker);tick()
 check(slots.exchange(ship,slots.CARGO,"")=="","Remove a loose board without losing personal items")
 ship.store.personal_modules.erase(slots.MATRIX)
 tick()
 check(coach.cue[2]==trip.text(slots.blocked(ship)) and trip.survey_allowed(),"A board on another hull must not be assumed or granted")
 await capture("missing")
 # A previous scan survives even when no more islands are within fuel range.
 ship.store.field_scans.sunbell=0;ship.store.last_scan=""
 var course:int=a.target
 var balance:int=a.world.captain_credits
 ship._pause(true);menu.open_training()
 var survey:=option(trip.SURVEY)
 if survey:survey.pressed.emit()
 tick()
 check(coach.lesson=="chart" and trip.target>=0,"A local island is suggested with fuel available")
 a.fuel=0
 tick();tick()
 check(trip.progress.field_only and trip.can_finish_scan() and a.target==course,"A reachable finish despite no available patch, without routing")
 coach._switch_pilot();coach.begin_voyage();tick()
 check(trip.progress.field_only and trip.can_finish_scan(),"The option survives a restart")
 ship._pause(true);menu.open_training()
 var reading:=option(trip.READING)
 check(reading!=null and option(trip.SURVEY)==null,"The promised scan action is present")
 if reading:reading.pressed.emit()
 for frame in 8:tick()
 var report:Array=trip.results()
 check(paused and menu.page=="voyage_end" and report==[["scan","DISCOVERY",expected_voyage_text("Sunbell","goods")]],"Report contains only the saved reading · "+str(report))
 check(menu.page=="voyage_end" and menu.courses.t("DISCOVERY")==expected_voyage_text("DISCOVERY","voyage"),"The board translates the discovery heading")
 check(ship.store.botany.is_empty() and a.world.captain_credits==balance and not slots.online() and ship.store.personal_modules.is_empty() and ship.store.locker.count("meal","greens")==1,"No invented sample, board, charge or loss of personal cargo")
 menu.back();a.fuel=100
 coach.begin_voyage();trip.survey_only();tick()
 check(trip.target>=0 and trip.target!=ship.flight.Regions.BERTH_CONTACT[3],"Initial survey recommendation")
 ship.flight.reset(3);tick()
 check(coach.lesson=="shore" and trip.target==ship.flight.Regions.BERTH_CONTACT[3],"Survey the island the pilot actually chose")
 print("VOYAGE CHOICE: ","PASS" if failures.is_empty() else str(failures))
 ship.queue_free();await process_frame;quit(int(not failures.is_empty()))
