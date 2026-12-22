# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Fleet=preload("res://scripts/fleet.gd")
const Parts=preload("res://scripts/yard_catalog.gd")
var pc
var f
var a
var s
func change_ship(id:String):
 pc.select(pc.items.find_custom(func(row):return row.id==id))
 tap(JOY_BUTTON_B)
 check(pc.confirmation.has("vessel") and s.model!=id,"Review before boarding")
 tap(JOY_BUTTON_B)
 check(s.model==id and f.hull_type==id and a.world.seat_limit==Fleet.MODELS[id].seats,"Now flying "+id+": "+pc.notice.text)
func depart() -> Vector2:
 f.interact()
 f.tick(1.65,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(f.mode==f.Mode.FLYING,"Clear pad")
 f.throttle=1.
 for i in 8:f.tick(.04,Vector2(.5,0),0,1,Vector2.ZERO,false)
 var output:=Vector2(f.velocity.length(),absf(f.turn_rate.y))
 f.velocity=Vector3.ZERO;f.throttle=0;a.select(0)
 f.interact();f.interact()
 for i in 200:
  if f.mode==f.Mode.BERTH:break
  f.tick(.1,Vector2.ZERO,0,0,Vector2.ZERO,false)
 check(f.mode==f.Mode.BERTH,"Return to shipyard")
 return output
func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://fleet-"+str(Time.get_ticks_usec());h._load_profile("captain");h._pause(false)
 await frames(5)
 h.training.dismiss_intro()
 s=h.store;pc=h.computer;f=h.flight;a=f.avionics
 f.reset(0)
 var cruise:=depart()
 var world=a.world
 var traffic=f.traffic
 var pos:Vector3=f.location-traffic.Regions.ORIGINS[a.sector]
 var poses={"guest":[1,pos.x,pos.y,pos.z,0,0,0,1,0,0,0]}
 var stamps={"guest":Time.get_ticks_msec()}
 for heavy in [false,true,false]:
  traffic.sync_pilots(poses,{"guest":"Guest"},stamps,{"guest":{"vessel":"bison"}} if heavy else {})
  traffic.update_models()
  check(traffic.models.has("pilot/guest") and traffic.models["pilot/guest"].get_meta("industrial")==heavy,"Remote pilot changes vessel")
 traffic.clear_pilots()
 check(s.model==Fleet.HOME and world.seat_limit==8 and s.parked.is_empty(),"Default cruiser")
 check(not world.devices.online() and s.personal_modules=={"compression_matrix":1},"Loose board starts in the pilot's inventory")
 s.drift.stock={"copper":4}
 s.drift.deadlines={"ore/hold":world.now+400}
 a.hull=67.;a.plant.health["port-drive"]=41.;a.fuel=28.;a.shield=34.
 a.fittings=["radiator"];a.installed=["scanner","radiator"]
 h.rows.append({"item":"books","x":2.12,"z":1.88,"angle":.45})
 var old_items:Array=h.rows.duplicate(true)
 s.systems=a.snapshot()
 check(s.save(h.rows) and not JSON.parse_string(FileAccess.get_file_as_string(s.path())).has("fleet"),"Original one-hull format")
 pc.open_terminal();pc.open_service("fleet")
 check(pc.page==pc.FLEET and pc.action.disabled,"Shipyard requires funds")
 check(world.pay_local(0,610)==610,"Fund pilot")
 pc.refresh()
 tap(JOY_BUTTON_B);tap(JOY_BUTTON_A)
 check(world.captain_credits==610 and s.parked.is_empty(),"Cancel purchase")
 var file:String=s.path()
 var dir:String=s.directory
 s.directory=file
 check("failed" in pc.wallet.pay("bison",0) and s.parked.is_empty() and world.captain_credits==610,"Failed write rolls back debit")
 s.directory=dir
 tap(JOY_BUTTON_B);tap(JOY_BUTTON_B)
 check(s.parked.has("bison") and s.model==Fleet.HOME and world.captain_credits==150,"Paid once, still at home")
 if not s.parked.has("bison"):print(pc.notice.text);quit(1);return
 check("Already" in pc.wallet.pay("bison",0) and world.captain_credits==150,"Duplicate purchase rejected")
 s.directory=file
 check("failed" in Fleet.change(pc,"bison") and s.model==Fleet.HOME and h.rows==old_items and a.hull==67.,"Failed swap leaves current ship intact")
 s.directory=dir
 check(world.embark_party("tour","Group",5),"Home fits five passengers")
 check("passengers" in Fleet.change(pc,"bison") and world.passengers()==5,"No stranded passengers")
 world.disembark_party("tour")
 h.crew.group="group";check("Crew" in Fleet.change(pc,"bison"),"Do not split crew");h.crew.group=""
 a.plant.deployed=true;check("fighter" in Fleet.change(pc,"bison"),"Fighter aboard first");a.plant.deployed=false
 change_ship("bison")
 var sorter=world.devices
 check(h.studio.readers.has("sorter") and sorter.online("sorter"),"Bison has an ore board")
 check(sorter.exchange(h,"sorter","")=="" and s.drift.amount(h,{"sku":"copper"})==1,"No bonus without the ore sorter")
 check(sorter.exchange(h,"sorter",sorter.FACTORY.sorter)=="" and s.drift.amount(h,{"sku":"copper"})==2,"Restore ore bonus")
 check(h.exterior.industrial and h.sorter.visible and not h.studio.mission_deck.saloons[1].visible and h.exterior.hauler_body.collision_layer==16,"Exterior and sorter")
 check(h.rows.is_empty() and s.drift.stock.is_empty() and a.installed==["scanner"] and a.fittings.is_empty(),"Separate interior, hold and local modules")
 check(s.drift.wait_for({"key":"ore/hold"},world.now)==400,"Deposit timers shared")
 check(not world.embark_party("tour","Group",5) and world.embark_party("tour","Group",4),"Only four passengers")
 world.disembark_party("tour");pc.close()
 var heavy:=depart()
 check(heavy.x>0. and heavy.x<cruise.x and heavy.y>0. and heavy.y<cruise.y,"Heavy turn and acceleration")
 for i in 3:
  check(s.drift.collect(h,{"sku":"copper","key":"rock"+str(i)})=="","Sort ore")
 check(s.drift.stock.copper==6 and h.ore_rack.lamps[0].visible,"Ore yield and bin activity")
 check(s.drift.collect(h,{"sku":"relay","key":"relay"})=="" and s.drift.stock.relay==1,"Normal salvage yield")
 var rack:Vector3=h.sorter.to_global(Vector3(-1.1,0.08,0))
 h.walker.position=rack
 pc.open_sorter()
 check(pc.access.device=="sorter" and pc.engineering.visible and not pc.sheet.visible,"Dedicated Bison sorter")
 var report:Dictionary=pc.engineering.local.snapshot(pc.engineering)
 check(report.bins[0][1]==6 and report.bins.size()==Fleet.MINERALS.size(),"Show only the actual sorted ore")
 pc.close();pc.open(1,0)
 pc.select(pc.items.find_custom(func(row):return row.get("salvage","")=="copper"))
 var bid:=Parts.lot(pc,"copper")
 var reserve:int=world.ports["0"].stock[2]
 check(bid.units>1 and bid.units<=6 and pc.parts_offer==bid,"Bulk order capped by warehouse demand")
 tap(JOY_BUTTON_BACK);tap(JOY_BUTTON_B)
 check(s.drift.stock.copper==6-bid.units and world.ports["0"].stock[2]==reserve+bid.units and world.captain_credits==150+bid.cr,"Unload at shipyard")
 var remaining:int=world.captain_credits
 pc.close();a.fuel=43.;s.systems=a.snapshot()
 check(s.save(h.rows),"Save Bison")
 h._load_profile("captain")
 check(a.world.devices.online() and s.personal_modules=={"compression_matrix":1},"The Bison has its own module")
 check(s.writable and s.model=="bison" and f.avionics.fuel==43. and a.world.seat_limit==4,"Reload Bison")
 f.reset(2);pc.open_terminal();pc.open_service("fleet")
 check("Lantern" in Fleet.change(pc,Fleet.HOME),"No remote teleport")
 pc.close();f.reset(0);pc.open_terminal();pc.open_service("fleet")
 change_ship(Fleet.HOME)
 check(not a.world.devices.online() and s.personal_modules=={"compression_matrix":1},"Return to the same empty socket with one loose module")
 check(h.rows==old_items and s.drift.stock=={"copper":4} and s.parked.bison.stock.relay==1,"Personal layout and separate cargo")
 check(a.fuel==28. and a.hull==67. and a.plant.health["port-drive"]==41. and a.shield==34. and "radiator" in a.installed,"No free service or lost equipment")
 check(not h.exterior.industrial and not h.sorter.visible and h.studio.mission_deck.saloons[1].visible and a.world.captain_credits==remaining,"Old cabin, one wallet")
 pc.close();h._load_profile("captain")
 check(s.writable and s.model==Fleet.HOME and s.parked.bison.flight.fuel==43. and a.world.valid_save(a.world.snapshot()),"Round trip survives reload")
 var good:=FileAccess.get_file_as_string(s.path())
 var broken:Dictionary=JSON.parse_string(good)
 broken.fleet.parked.bison.stock.copper=-5
 var corrupt:=JSON.stringify(broken)
 var write:=FileAccess.open(s.path(),FileAccess.WRITE);write.store_string(corrupt);write.close()
 var store=h.Store.new();store.directory=s.directory;store.load_home("captain")
 check(not store.writable and not store.save([]) and FileAccess.get_file_as_string(s.path())==corrupt,"Preserve unreadable records")
 if errors.is_empty():print("PASS: original home, shipyard, cancellation, failed writes, passengers, crew, two flights, sorter, sale, reload, return, corrupt records")
 quit(int(not errors.is_empty()))
