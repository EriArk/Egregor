# SPDX-License-Identifier: GPL-3.0-or-later
extends "field_atlas.gd"
## Run in a clean user directory. Real terminal nodes, disconnected stock fixture.

func click_item(control:Control)->void:
 var pos:=control.get_global_rect().get_center()
 for down in [true,false]:
  var e:=InputEventMouseButton.new()
  e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
  root.push_input(e,true)

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 ship.store.directory="user://bench-"+str(Time.get_ticks_usec())
 ship._load_profile("operator");await frames(7);ship._pause(false)
 var pc=ship.computer
 pc.open(2,0);await frames(2)
 check(pc.fittings.visible and not pc.scroll.visible and pc.fittings.slots.size()==pc.items.size(),"Module layout replaces generic list")
 press(JOY_BUTTON_DPAD_RIGHT);check(pc.index==3,"Choose opposite module with pad")
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_LEFT)
 check(pc.index==1,"Keep row when switching columns")
 pc.select_page(0)
 check(not pc.fittings.visible and pc.bridge.visible and not pc.scroll.visible and pc.action.position.y==608,"Restore bridge controls outside fitting")
 pc.close()
 var fab=ship.fabricator
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 fab.open()
 client.profile_id=ship.profile;client.inventory_profile=ship.profile;client.timed_prints=true
 var data={"player_id":"73987842-2263-4ccc-a980-41f4b6ecfaaa","stock":[],"revision":"1","prints":{},"recipes":{"captain":{"top":{"Cotton":6,"Steel":2}}},"print_hours":{"captain":{"top":6}},"refining_hours":2,"case_hours":1}
 client.inventory=data;client.stock_received_ms=Time.get_ticks_msec()
 client.stock={"blueprint/captain":1,"material/Cotton":6,"material/Steel":1,"ore/magnetite":2,"material/Empty":1}
 fab.refresh();await frames(3)
 # HUD visibility changes in _process. Multiple physics ticks can share one rendered frame.
 await process_frame;await process_frame
 check(not ship._free_look(),"Never capture the mouse on a machine panel")
 check(not ship.suit_hud.visible and fab.surface.visible,"HUD leaves machine tabs unobstructed")
 check(fab.surface.levels==[1.,.5] and fab.sources[1].visible,"Use held amounts and show missing ore source")
 check(fab.shortcut_button.visible and fab.print_button.disabled,"Missing steel offers refining")
 press(JOY_BUTTON_Y)
 check(fab.refining() and fab.sample_sku()=="magnetite" and fab.print_quote.is_empty(),"Open the right ore without spending")
 press(JOY_BUTTON_B)
 check(fab.print_quote.get("args",{}).get("ore")=="magnetite" and not fab.print_quote.get("args",{}).has("extra_case"),"First batch uses ore only")
 press(JOY_BUTTON_A)
 data.prints["material.Steel"]={"id":"running","quantity":1,"remaining_seconds":2200}
 fab.refresh();press(JOY_BUTTON_B)
 check(fab.print_quote.get("args",{}).get("extra_case",false) and not fab.shortcut_button.visible,"Extra batch requests one shell")
 press(JOY_BUTTON_A);press(JOY_BUTTON_A)
 check(not fab.processor and fab.blueprint==3 and fab.part==0 and fab.print_quote.is_empty(),"Return to same garment without stale confirmation")
 click_item(fab.tabs[1]);await frames(2)
 check(fab.page==1 and fab.list[3].visible,"Pointer can browse cartridge types")
 click_item(fab.list[3]);click_item(fab.shortcut_button)
 check(fab.page==0 and fab.material_filter=="Steel" and fab.available_parts==[0],"Cartridge opens matching owned recipes")
 var jobs:Dictionary={}
 for style in ["captain","mage","traveller"]:
  for piece in ["boots","top","hat","bottom"]:
   jobs[style+"."+piece]={"id":style+piece,"quantity":1,"remaining_seconds":0}
 data.queue={"running":data.prints,"ready":jobs,"through":{"fabricator":"safe-boundary"}}
 fab.select_page(3);await frames(2)
 var q=fab.queue
 check(q.keys.size()==12 and q.previous.visible and fab.collect_all_button.visible,"Page only this machine's ready products")
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_DOWN)
 check(q.start==8 and q.selected==q.keys[8] and not q.slots[4].visible,"Pad enters the last partial page")
 click_item(q.slots[3]);check(q.selected==q.keys[11],"Pointer selects the last card")
 click_item(q.previous);check(q.start==0 and q.selected==q.keys[0],"Pointer pages back")
 fab.select_page(2)
 check(q.keys.is_empty() and not fab.collect_all_button.visible and not fab.print_button.visible,"No collection for refinery job at garment printer")
 fab.open(true);fab.select_page(2)
 check(q.selected=="material.Steel" and q.duration(q.selected)==7200 and not fab.print_button.visible,"Refinery uses recipe duration and blocks early collection")
 check(client.stock["material/Empty"]==1 and client.stock["ore/magnetite"]==2,"No spending on navigation")
 print("WORKBENCH: ","PASSED" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
