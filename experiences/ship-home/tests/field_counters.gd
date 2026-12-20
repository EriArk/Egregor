# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counters.gd"

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://research-"+str(Time.get_ticks_usec())
 ship._load_profile("naturalist");await frames(7);ship._pause(false)
 ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 f.reset(6);ship.store.berth=6
 var before:int=a.target
 pc.open_terminal();pc.open_service("science")
 layout(pc.science)
 var fish:int=pc.items.find_custom(func(row):return row.id=="fish/neri")
 var hare:int=pc.items.find_custom(func(row):return row.id=="hare/neri")
 check(fish>=0 and hare>=0 and not pc.items.any(func(row):return row.id=="field-atlas"),"Actual research offers in place of the second directory")
 click_item(pc.science.buttons[hare]);await frame("research-hare")
 click_item(pc.science.buttons[fish]);await frame("research-fish")
 check(pc.action.text=="Accept" and not ship.store.survey_started,"Browsing does not accept")
 click_item(pc.action);await frames(2)
 check(pc.action.text=="Open journal" and ship.store.survey_started and ship.store.tracked_job=="fish/neri" and a.target==before,"Only accept the chosen research")
 click_item(pc.action);await frames(2)
 var j=ship.menu.journal
 check(paused and j.pages[j.index].key=="fish/neri","Exact journal entry")
 click_item(j.actions[0]);check(ship.store.tracked_job=="","Explicitly hide the first pin")
 click_item(j.actions[0]);await frame("research-journal")
 check(ship.store.tracked_job=="fish/neri","Track from the journal")
 if paused:press(JOY_BUTTON_B if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_A)
 check(pc.visible and pc.page==pc.RESEARCH and pc.items[pc.index].id=="fish/neri","Return to the same research")
 pc.leave_page();pc.open_service("jobs");pc.desk.filter(2)
 pc.select(pc.items.find_custom(func(row):return row.id=="fish/neri"))
 check(pc.action.text=="Open journal","Same job at both desks")
 pc.select(pc.items.find_custom(func(row):return row.id=="hare/neri"))
 await frame("research-board")
 click_item(pc.action)
 check(ship.store.hare_started and pc.action.text=="Open journal" and ship.store.tracked_job=="fish/neri","Second acceptance preserves tracked job")
 pc.close();pc.open(pc.REPORTS,0)
 check(not pc.items.any(func(row):return row.id=="field-atlas"),"Reports does not duplicate the library")
 pc.select_page(pc.LOGBOOK)
 check(not pc.items.any(func(row):return row.get("biology",false)),"Active research stays in Journal")
 pc.close();pc.open_terminal();pc.open_service("science")
 pc.select(pc.items.find_custom(func(row):return row.id=="hare/neri"))
 pc.activate();await frames(2)
 check(j.pages[j.index].key=="hare/neri","Research desk rejoins the same entry")
 click_item(j.actions[2])
 check(j.mode=="leave" and ship.store.hare_started,"Abandonment asks first")
 click_item(j.actions[0])
 check(ship.store.hare_started,"Keep job")
 click_item(j.actions[2]);click_item(j.actions[1])
 check(not ship.store.hare_started and ship.store.tracked_job=="fish/neri","Dropping another mission keeps the tracker")
 ship._pause(false);pc.close()
 ship.store.field_scans={"sunbell":0,"tideflower":1};ship.store.scan_ports={"sunbell":"orchard","tideflower":"orchard"}
 ship.store.last_scan="sunbell"
 ship._pause(true);ship.menu.open_wiki();ship.menu.wiki.illustrated()
 var lib=ship.menu.wiki.library
 click_item(lib.buttons[1]);await frame("research-library")
 check(lib.rows[lib.cursor].id=="sunbell" and lib.practice.visible and lib.practice.text=="Track Echo Orchard","Return to the recorded island from the herbarium")
 check(lib.book.destination(ship,lib.book.facts.tideflower)==-1,"No pin for a contradictory region")
 ship.store.scan_ports.erase("sunbell")
 click_item(lib.practice)
 check(not lib.practice.visible and a.target==before,"Revalidate the destination without changing course")
 ship.store.scan_ports.sunbell="orchard";lib.refresh()
 click_item(lib.practice)
 check(a.target==1 and ship.store.tracked_job=="fish/neri","Manual course does not change mission tracking")
 ship._pause(false)
 f.reset(0);ship.store.berth=0;ship._outside(true)
 var room=f.station_rooms[0]
 ship.walker.global_position=room.to_global(Vector3(room.concourse.LIFT.x,.06,room.concourse.LIFT.y))
 await frames(3);pc.portable=true;pc.open(pc.PORT_MAP,0)
 layout(pc.wayfinder)
 check(not pc.items.any(func(row):return row.id=="journal") and room.concourse.destination=="","Local map only contains local destinations")
 print("FIELD COUNTERS: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
