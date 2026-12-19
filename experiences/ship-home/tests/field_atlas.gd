# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

var ship
var failures:Array[String]=[]
var shots:=OS.get_environment("FIELD_ATLAS_SHOTS")

func check(ok:bool,reason:String) -> void:
 if not ok:
  failures.append(reason)
  push_error(reason)

func press(button:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=button;event.pressed=down
  root.push_input(event,true)

func frames(n:int) -> void:
 for i in n:await physics_frame

func capture(name:String) -> void:
 if shots.is_empty():return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(shots.path_join(name+".jpg"),0.92)==OK,"Capture "+name)

func open_computer() -> void:
 ship.walker.position=ship.studio.terminal.to_global(Vector3(0.0,0.1,1.05))
 press(JOY_BUTTON_X)
 check(ship.computer.visible and not ship.walker.walking,"Use the ship computer")
 press(JOY_BUTTON_LEFT_SHOULDER)
 check(ship.computer.page==ship.computer.REPORTS,"Open Reports from Systems")
 for i in ship.computer.items.size():
  if ship.computer.items[ship.computer.index].id=="field-atlas":return
  press(JOY_BUTTON_DPAD_DOWN)
 check(false,"Journal reachable from the computer")

func _initialize() -> void:run.call_deferred()

func run() -> void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://journal-"+str(Time.get_ticks_usec());ship._load_profile("reader")
 await frames(52);ship._pause(false)
 var pc=ship.computer
 var nav=ship.flight.avionics
 open_computer()
 check(pc.action.text=="Open field work","Field atlas is a readable journal")
 var original:int=nav.target
 press(JOY_BUTTON_B);await frames(3)
 check(nav.target==original and pc.page==pc.JOURNAL,"Reading preserves the active course")
 check(pc.items.size()==2 and pc.atlas_count.text=="2 cards" and pc.description.text.contains("Dr. Neri"),"Empty journal shows where to begin")
 check(pc.action.text=="Track Lantern Biostation" and not pc.reference_slide.visible,"Survey has its own navigation action")
 await capture("empty")
 press(JOY_BUTTON_B)
 check(nav.target==ship.flight.Regions.BERTH_CONTACT[ship.flight.lab.SITE],"Explicitly track the biostation")
 press(JOY_BUTTON_A)
 check(pc.visible and pc.title.text=="Field work" and not ship.walker.walking,"Back restores the journal entry on the computer")
 press(JOY_BUTTON_A);check(ship.walker.walking,"Second Back returns to the cabin")

 # Isolate the journal walkthrough from travel and fishing. Record, keep and read
 # each specimen through the real survey and save paths.
 ship.flight.reset(ship.flight.lab.SITE);ship._outside(true)
 ship.walker.position=ship.flight.lab.keeper.global_position+Vector3.FORWARD*1.55
 press(JOY_BUTTON_X);check(ship.survey.visible,"Reach the field biologist")
 press(JOY_BUTTON_B);press(JOY_BUTTON_A)
 check(ship.store.survey_started,"Accept the field survey")
 ship.kit.record("loach")
 check(ship.store.field_scans.has("loach") and ship.store.observations.is_empty(),"Scanner species entry is independent of the survey")
 var loach:Dictionary=ship.Catch.specimen(1,16)
 for fish:Dictionary in [ship.Catch.specimen(1,4),loach]:
  check(ship.keep_fish(fish)=="","Keep the catch")
  press(JOY_BUTTON_X);press(JOY_BUTTON_B);press(JOY_BUTTON_A)
  check(ship.store.observations[fish.species].id==fish.id,"Journal records the individual specimen")
 ship._outside(false);ship._load_profile("reader")
 open_computer();press(JOY_BUTTON_B)
 check(pc.title.text=="Copper loach" and pc.items.filter(func(r):return r.id=="loach").size()==1,"Survey enriches an existing scan and keeps one species card")
 check(pc.page==pc.JOURNAL and not pc.items.any(func(r):return r.id=="survey") and pc.items.filter(func(r):return r.has("site")).size()==2,"Filed survey leaves exactly its two slides")
 check(pc.title.text=="Copper loach" and pc.figures.text.contains(str(ship.Catch.length_cm(loach))+" cm") and pc.figures.text.contains("Echo Orchard"),"Read saved catch length and location")
 check(pc.reference_slide.visible and pc.reference_slide.material.get_shader_parameter("loach") and pc.description.text.contains("scales") and pc.description.text!=ship.survey.NOTES.loach,"Correct species reference and research note")
 await frames(4);await capture("specimen")
 press(JOY_BUTTON_B);check(nav.target==1,"Track the recorded catch site")
 press(JOY_BUTTON_A);press(JOY_BUTTON_B)
 check(pc.title.text=="Copper loach","Reopening restores the selected record")
 ship._load_profile("visitor");open_computer();press(JOY_BUTTON_B)
 check(pc.items.size()==2 and pc.index==0 and not pc.reference_slide.visible,"Switching profile clears records and remembered selection")
 print("FIELD ATLAS: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
