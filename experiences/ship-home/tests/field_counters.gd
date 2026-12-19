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
 check(pc.items[pc.index].counts=={"Requests":2,"Samples":0,"Sites":0},"Workbench totals are open requests, sample types and known sites")
 await frame("field-research")
 click_item(pc.action)
 layout(atlas)
 check(pc.atlas_groups==["Requests"] and pc.items.size()==2 and not pc.collection.visible,"Two requests on a fresh profile")
 check(pc.items[0].progress.values()==["To catch","To catch"],"Species checklist begins empty")
 ship.store.survey_started=true
 ship.store.fish.append(ship.Catch.specimen(1,4))
 pc.refresh()
 check(pc.items[0].progress.values()==["On board","To catch"] and not pc.action.visible,"A real catch is ready at the lab without a course")
 await frame("field-requests")
 click_item(pc.close_button)
 check(pc.page==pc.RESEARCH and pc.items[pc.index].id=="field-atlas","Return to the same research card")
 ship.store.field_scans={"pearpuff":0,"sunbell":0,"tideflower":1,"magnetite":2,"duskbrush":0,"goldwing":0,"herd-trail":0,"microscope":0,"glass-ribbon":0,"rillwool":1,"cinderhorn":1,"rain-bower":0}
 ship.store.scan_ports={"sunbell":"orchard","tideflower":"orchard","pearpuff":"orchard","goldwing":"orchard","microscope":"unknown"}
 ship.store.botany={"sunbell":{"days":[1],"last":1},"starbloom":{"days":[3],"last":3}}
 ship.store.ore={"bauxite":{"days":[2],"last":2}}
 var client=ship.avatar_client
 client.profile_id=ship.profile;client.inventory_profile=ship.profile
 client.inventory={"player_id":"test","stock":[{"kind":"botanical","sku":"sunbell","units":5}]}
 ship.store.locker.held={"botanical/sunbell":2}
 var stock:Dictionary=pc.Work.collect(ship).filter(func(row):return row.id=="scan-sunbell")[0]
 check(stock.pocket==3 and stock.aboard==3,"Split account stock and local cargo without double counting")
 client.inventory_profile="different"
 ship.store.last_scan="sunbell"
 click_item(pc.action)
 layout(atlas)
 check(pc.items[pc.index].id=="scan-sunbell" and pc.action.text=="Track Echo Orchard","Open the saved discovery and matching pin")
 check(pc.items.size()==8 and pc.items[pc.index].aboard==1 and pc.items.any(func(row):return row.id=="scan-bauxite" and not row.has("pin")),"Unscanned samples on ship without invented bearings")
 check(pc.items.filter(func(row):return row.group=="Sites").size()==1,"Coalesce the scans at each real site")
 check(not pc.items.any(func(row):return row.id=="scan-pearpuff" or row.id=="scan-microscope"),"No second encyclopaedia")
 check(pc.items[pc.index].pocket==0,"No stale inventory")
 ship.store.scan_ports.erase("sunbell")
 pc.activate()
 check(a.target==before and not pc.action.visible,"Recheck a lost bearing before plotting")
 ship.store.scan_ports.sunbell="orchard"
 client.inventory_profile=ship.profile
 pc.refresh()
 await frame("field-overview")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(pc.items[pc.index].id=="scan-tideflower" and not pc.action.visible,"No stale course for a different sector")
 press(JOY_BUTTON_DPAD_DOWN)
 check(pc.index==6 and atlas.first==6,"Cross page vertically")
 click_item(atlas.arrows[0]);check(pc.index==0,"Return to the first plate")
 click_item(atlas.filters[1])
 click_item(atlas.buttons[1])
 check(pc.atlas_group=="Requests" and atlas.hero and atlas.plates[1] and pc.items[1].id=="hare-note","Illustrated open sighting")
 click_item(atlas.filters[3])
 check(pc.atlas_group=="Sites" and pc.items.size()==1 and pc.items[0].finds.size()==3 and pc.items[0].pin==1,"Three finds, one precise route")
 await frame("field-sites")
 ship.store.scan_ports["table-pier"]="table"
 ship.store.field_scans["table-pier"]=a.CATALOG[f.Regions.BERTH_CONTACT[3]].sector
 pc.refresh()
 check(pc.items.size()==2 and pc.items[1].finds==["table-pier"],"Separate islands keep independent routes")
 ship.store.scan_ports.erase("table-pier");ship.store.field_scans.erase("table-pier")
 pc.refresh()
 pc.cycle_category(-1)
 check(pc.atlas_group=="Samples" and pc.items.size()==5,"Cycle to material analysis")
 await frame("field-samples")
 click_item(atlas.buttons[0])
 check(a.target==before and pc.action.visible,"Browsing does not plot a course")
 click_item(pc.action)
 check(a.target==f.Regions.BERTH_CONTACT[1],"Explicitly follow the recorded island")
 pc.close()
 pc.open(pc.JOURNAL,0)
 check(pc.collection.visible and not pc.desk.themed and not atlas.visible,"Cabin folio")
 pc.select_page(pc.LOGBOOK)
 pc.select(pc.items.find_custom(func(row):return row.id=="field-atlas"))
 pc.activate()
 check(pc.items[pc.index].id=="survey" and pc.atlas_group=="Requests","Logbook opens the survey even after browsing material samples")
 await frame("field-cabin")
 pc.leave_page()
 check(pc.page==pc.LOGBOOK and pc.items[pc.index].id=="field-atlas","Back returns to the survey in the captain log")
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
