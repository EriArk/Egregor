# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## Real game scenes. Inventory replies stay local, no account or print commits.
func touch_board(panel:Control,p:Vector2):
 var pos:=panel.get_global_transform()*p
 for down in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=pos;event.global_position=pos;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
  root.push_input(event,true)

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 ship.store.directory="user://machines-"+str(Time.get_ticks_usec())
 ship._load_profile("operator");await frames(7);ship._pause(false)
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 var pc=ship.computer
 var fab=ship.fabricator
 ship.training.dismiss_intro()
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():ship.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 fab.open()
 client.profile_id=ship.profile;client.inventory_profile=ship.profile;client.timed_prints=true
 var data={"player_id":"73987842-2263-4ccc-a980-41f4b6ecfaaa","stock":[],"revision":"1","prints":{},"recipes":{},"print_hours":{},"refining_hours":2,"extraction_hours":1,"case_hours":1}
 client.inventory=data;client.stock_received_ms=Time.get_ticks_msec()
 client.stock={"blueprint/empty":1,"material/Cotton":15,"material/Plastic":3,"material/Steel":1,"material/Aluminium":3,"ore/bauxite":4,"ore/magnetite":2,"botanical/starbloom":3,"material/Empty":1}
 for style in fab.Garment.STYLES:
  client.stock["blueprint/"+style]=1
  data.recipes[style]={};data.print_hours[style]={}
  for i in 4:
   var slot:String=fab.Garment.SLOTS[i].to_lower()
   data.recipes[style][slot]=fab.REQUIREMENTS[style][i]
   data.print_hours[style][slot]=6
 data.sets={"traveller":{"hours":6,"costs":{"Cotton":12,"Aluminium":2,"Plastic":3,"Steel":1}}}
 fab.select_entry(0);fab.select_part(fab.SET_PART);await frame("printer")
 var panel=fab.surface
 click_item(panel.turns[1])
 check(fab.part==0 and fab.print_quote.is_empty(),"Physical keys wrap from set to first part")
 data.prints["traveller.top"]={"id":"shirt","quantity":1,"remaining_seconds":9400}
 fab.refresh();await frame("printing")
 check(panel.running and panel.completion()>.56 and panel.completion()<.6,"Working head follows the next garment timer")
 press(JOY_BUTTON_B)
 check(not fab.print_quote.is_empty(),"Preview another without printing")
 click_item(panel.turns[0])
 check(fab.part==fab.SET_PART and fab.print_quote.is_empty() and not panel.running,"No stale quote or running tool on set")
 fab.select_entry(3);fab.select_part(0);await frame("steel")
 click_item(panel.ore_buttons[1])
 check(fab.sample_sku()=="magnetite" and not panel.shell_key.visible,"First batch has no casing detour")
 data.prints["material.Steel"]={"id":"running","quantity":1,"remaining_seconds":2500}
 fab.refresh();await frame("refinery")
 check(panel.running and not panel.shell_key.visible,"Existing shell is included in second batch")
 client.stock["material/Empty"]=0;fab.refresh();await frame("missing")
 check(panel.shell_key.visible and fab.print_button.disabled,"No extra batch without a shell")
 click_item(panel.shell_key)
 check(fab.case_recipe() and not panel.shell_key.visible,"Open the utility blueprint from the empty socket")
 await frame("shell")
 press(JOY_BUTTON_B);press(JOY_BUTTON_A)
 check(fab.case_recipe() and fab.print_quote.is_empty(),"Cancel shell quote in place")
 press(JOY_BUTTON_A)
 check(fab.processor and fab.sample_sku()=="magnetite" and panel.shell_key.visible,"Back to ore")
 press(JOY_BUTTON_A)
 check(not fab.processor and fab.blueprint==3 and fab.part==0,"Back again to coat")
 fab.open(true);fab.select_page(1);fab.select_entry(2);await frame("pigment")
 data.prints[fab.job_key()]={"id":"dye","quantity":1,"remaining_seconds":900}
 fab.refresh();press(JOY_BUTTON_Y)
 check(fab.case_recipe(),"Pad reaches casing blueprint from pigment")
 press(JOY_BUTTON_A)
 check(fab.processor and fab.page==1 and fab.pigment_index==2,"Restore the exact plant")
 data.prints[fab.job_key()].remaining_seconds=0;fab.refresh();await frame("ready")
 check(not panel.running and not panel.shell_key.visible and fab.print_button.text=="Collect cartridge","Ready product overrides casing shortage")
 check(client.stock["material/Plastic"]==3 and client.stock["ore/magnetite"]==2,"Preview never spends")
 fab.close()
 var console=pc.engineering
 var a=ship.flight.avionics
 var plant=a.plant
 check(ship.approach_station("switchboard"),"Approach the switchboard")
 await frames(5);pc.open_engineering("switchboard");await frame("distribution")
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_RIGHT)
 check(a.pips[1]==3,"Pad allocation")
 touch_board(console,Vector2(1110,276))
 check(a.pips[1]==4 and a.pips[0]+a.pips[1]+a.pips[2]==6,"Set allocation on the segmented strip")
 touch_board(console,Vector2(965,276))
 check(a.pips[1]==1,"Lower allocation in one tap")
 touch_board(console,Vector2(193,532))
 check(console.armed and a.enabled[0],"Guard before isolation")
 await frame("guard")
 press(JOY_BUTTON_A);check(not console.armed and a.enabled[0],"Close the guard")
 touch_board(console,Vector2(193,532));touch_board(console,Vector2(193,532))
 check(not a.enabled[0],"Flip breaker")
 await frame("isolated")
 press(JOY_BUTTON_B);press(JOY_BUTTON_A)
 check(a.enabled[0] and not pc.visible,"Restore the circuit")
 pc.open_engineering("switchboard");ship.flight.remote_helm=true
 touch_board(console,Vector2(1110,276))
 check(a.pips[1]==1,"Direct power input respects remote helm")
 ship.flight.remote_helm=false;pc.close()
 for id in [plant.SHIELD,plant.SHIFT,plant.BUS,plant.PORT]:
  plant.health[id]=38.
  check(ship.approach_station(id),"Approach "+id)
  await frames(6);pc.open_engineering(id);await frame(id)
  check(console.can_patch(),"Repair from physical unit "+id)
  if id!=plant.PORT:
   press(JOY_BUTTON_A);plant.health[id]=100.
 press(JOY_BUTTON_RIGHT_SHOULDER);await frames(6)
 var eva=ship.eva
 check(eva.active and eva.work_id==plant.PORT,"Draw tool at the affected drive")
 Input.action_press("field_use");await frames(36);await frame("mender")
 check(eva.progress>0 and eva.beam.visible,"Beam active")
 Input.action_release("field_use");await frames(3)
 check(eva.progress==0 and plant.health[plant.PORT]==38.,"Releasing early stops the weld")
 Input.action_press("field_use");await frames(130);Input.action_release("field_use")
 check(not eva.active and plant.health[plant.PORT]==plant.FIELD_LIMIT,"Inside patch is capped")
 pc.open_engineering(plant.PORT);await frame("patched")
 check(not console.can_patch(),"No repeated field repair at limit")
 print("INSTRUMENTS: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
