# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counters.gd"

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://public-atlas-"+str(Time.get_ticks_usec())
 ship._load_profile("naturalist");await frames(7);ship._pause(false)
 ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 f.reset(6);ship.store.berth=6
 var before:int=a.target
 var atlas=pc.public_atlas
 pc.open_terminal();pc.open_service("science")
 pc.select(pc.items.find_custom(func(row):return row.id=="field-atlas"))
 click_item(pc.action)
 layout(atlas)
 check(pc.items.size()==2 and not pc.collection.visible,"Two requests on a fresh profile")
 await frame("atlas-requests")
 click_item(pc.close_button)
 check(pc.page==pc.RESEARCH and pc.items[pc.index].id=="field-atlas","Return to the same research card")
 ship.store.field_scans={"pearpuff":0,"sunbell":0,"tideflower":1,"magnetite":2,"duskbrush":0,"goldwing":0,"herd-trail":0,"microscope":0,"glass-ribbon":0,"rillwool":1,"cinderhorn":1,"rain-bower":0}
 ship.store.scan_ports={"sunbell":"orchard","tideflower":"orchard"}
 ship.store.last_scan="sunbell"
 click_item(pc.action)
 layout(atlas)
 check(pc.items[pc.index].id=="scan-sunbell" and pc.action.text=="Track Echo Orchard","Open the saved discovery and matching pin")
 await frame("atlas-flora")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(pc.items[pc.index].id=="scan-tideflower" and not pc.action.visible,"No stale course for a different sector")
 press(JOY_BUTTON_DPAD_DOWN)
 check(pc.index==7 and atlas.first==6,"Cross page vertically")
 click_item(atlas.arrows[0]);check(pc.index==0,"Return to the first plate")
 click_item(atlas.filters[1])
 check(pc.atlas_group=="Wildlife" and atlas.hero and atlas.plates[0],"Illustrated wildlife category")
 await frame("atlas-wildlife")
 click_item(atlas.step_buttons[1])
 check(pc.atlas_group=="Flora","Mouse category control")
 click_item(atlas.buttons[0])
 check(a.target==before and pc.action.visible,"Browsing does not plot a course")
 click_item(pc.action)
 check(a.target==f.Regions.BERTH_CONTACT[1],"Explicitly follow the recorded island")
 pc.close()
 pc.open(pc.JOURNAL,0)
 check(pc.collection.visible and not pc.desk.themed and not atlas.visible,"Unchanged cabin folio")
 pc.close()
 f.reset(0);ship.store.berth=0;ship._outside(true)
 var room=f.station_rooms[0]
 ship.walker.global_position=room.to_global(Vector3(room.concourse.LIFT.x,.06,room.concourse.LIFT.y))
 await frames(3);pc.portable=true;pc.open(pc.PORT_MAP,0)
 layout(pc.wayfinder)
 pc.select(pc.items.find_custom(func(row):return row.id=="journal"))
 click_item(pc.action)
 layout(atlas)
 check(pc.services_button.visible,"Local services on foot")
 click_item(pc.close_button)
 check(pc.page==pc.PORT_MAP and pc.portable and room.concourse.destination=="","Return to walking map without a route")
 print("FIELD COUNTERS: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
