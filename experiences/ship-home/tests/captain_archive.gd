# SPDX-License-Identifier: GPL-3.0-or-later
extends "flight_modes.gd"
## Exercise both archives and the optical route in one real cabin and home file.
const Lore=preload("res://scripts/beacon_lore.gd")

func capture(label:String) -> void:
 var out:=OS.get_environment("SHIP_ARCHIVE_SHOTS")
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 for i in 4:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_jpg(out.path_join(label+".jpg"),.96)==OK,label)

func run() -> void:
 home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 home.store.directory="user://archive-"+str(Time.get_ticks_usec())
 home._load_profile("pilot")
 home._pause(false)
 home.training.dismiss_intro()
 var f=home.flight
 var a=f.avionics
 var pc=home.computer
 var helm=home.instruments
 var c=helm.chart
 var fragment:int=f.Regions.Optical.FRAGMENT
 # A returning pilot knows the hidden port and carries a spool for Seli.
 var legacy:Dictionary=JSON.parse_string(JSON.stringify(a.world.snapshot()))
 legacy.erase("beacons")
 legacy.record.erase("post")
 legacy.lumi=true
 legacy.lumi_market={"parcel":0,"to":1}
 check(a.Director.valid_save(legacy),"Existing Lumi captain")
 a.world.restore(legacy)
 check(a.world.beacons.is_empty() and a.world.record.post.is_empty(),"No retroactive discoveries")
 pc.open_terminal();pc.open_service("repair")
 check(pc.page==pc.MAINTENANCE and pc.items[1].id=="fuel","Dock services still offer fuel")
 pc.close()
 pc.open(pc.LOGBOOK,0)
 var inbox:int=pc.items.find_custom(func(r):return r.get("letter")=="inbox")
 check(inbox>=0,"Log links to letters")
 if inbox<0:quit(1);return
 pc.select(inbox);pc.activate()
 check(pc.page==pc.LETTERS and pc.items[0].key=="loaf","Local opening at Lantern")
 pc.activate()
 check(pc.page==pc.REPLY and pc.action.visible,"Reply to local sender")
 await capture("letter")
 pc.activate()
 check(a.world.record.post.get("loaf",{}).get("step")==1,"Story accepted")
 pc.leave_page();pc.leave_page()
 check(pc.page==pc.LOGBOOK and pc.index==inbox,"Return to captain’s log")
 pc.close()
 home.walker.sit()
 f.mode=f.Mode.FLYING
 a.raid.grace=3600
 var relay:Dictionary=Lore.FILES[0]
 check(f.sector_nodes[0].has_node("Beacon_"+relay.key),"Beacon on the active flight deck")
 helm.open("Chart")
 a.plot(12)
 var options:Array=c.controls()
 check(options.size()==5 and options.back()=="Beacons","Beacons remain visible alongside drive commands")
 var entry:Rect2=c.row(options.size()-1,options.size())
 check(entry.end.y<589,"Archive clear of footer")
 await capture("route")
 c.tap(entry.get_center())
 check(a.arrival_target==12,"Reading the archive preserves the plotted course")
 check(c.archive.active and c.archive.index==0,"Open nearest relay from Lantern")
 if not c.archive.active:quit(1);return
 helm.back()
 check(not c.archive.active and a.arrival_target==12,"Return to route without cancelling the jump")
 tap(JOY_BUTTON_DPAD_UP);tap(JOY_BUTTON_B)
 check(c.archive.active,"Controller can reopen the last route action")
 tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B)
 check(f.autopilot.active(),"Depart for relay")
 for i in 18000:
  if not f.autopilot.active():break
  f.autopilot.steer(f,1./30.)
 check(not f.autopilot.active() and f.location.distance_to(Lore.position_of(relay))<Lore.RANGE,"Arrive within scan range")
 helm.open("Chart")
 c.act(c.controls().find("Beacons"))
 c.tap(c.row(0).get_center())
 check(Lore.stage(a,relay)==1,"Record the transmission")
 await capture("beacon")
 c.tap(c.row(0).get_center())
 check(c.sounding!=null and c.sounding.plan.id==relay.id,"Open private sounding")
 if not c.sounding:quit(1);return
 await capture("signal")
 helm.back();helm.open("")
 var disk=home.store.get_script().new()
 disk.directory=home.store.directory
 disk.load_home("pilot")
 var saved:Dictionary=disk.region_state
 check(a.Director.valid_save(saved),"On-disk campaign validates")
 check(saved.get("beacons",{}).get(relay.key)==1 and saved.get("record",{}).get("post",{}).get("loaf",{}).get("step")==1,"Both archives on disk")
 check(saved.get("lumi",false) and saved.get("lumi_market",{}).get("to")==1,"Optical unlock and parcel on disk")
 home._load_profile("other")
 check(not a.world.lumi and a.world.beacons.is_empty() and a.world.record.post.is_empty(),"No leak to second pilot")
 home._load_profile("pilot")
 helm.show_fragment()
 check(c.is_fragment(fragment) and c.controls()[0] in ["Fly to beacon","Plot to beacon","Ride lightstream"],"Lumi retains its own route")
 check(Lore.stage(a,relay)==1 and a.world.record.post.has("loaf"),"Reopen both archives")
 print("CAPTAIN ARCHIVES: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
