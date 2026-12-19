# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Director:=preload("res://scripts/region_director.gd")
var faults:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:faults.append(why);push_error(why)

func press(key:int) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=key;event.pressed=down
  root.push_input(event,true)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://services-"+str(Time.get_ticks_usec());home._load_profile("courier");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var flight=home.flight;var world=flight.avionics.world;var computer=home.computer
 for site in [15,16,17,world.R.SOUNDING]:
  var recipe:Dictionary=world.port_service(site)
  check(recipe.good==world.PORTS[site][0] and recipe.inputs.has(world.PORTS[site][1]),"Shift matches port imports and exports")
  var room=flight.station_rooms[world.R.CONTACTS[site].site]
  check(room.service_title==recipe.title,"Walkable terminal uses local service")
 var background:=Director.new();background.advance(180,0)
 for site in [15,16,17,world.R.SOUNDING]:
  check(background.ports[str(site)].batches>0,"Working shift completed at "+world.R.CONTACTS[site].name)
 check(world.port_service(1).is_empty(),"No industrial shift on a wild island")
 var port:Dictionary=world.ports["15"]
 world.Service.release_offers(world)
 world.jobs.clear();port.stock=[0,3,0];world.post_jobs()
 check(world.jobs["15"].good==0,"Order missing provisions ahead of the larger component top-up")
 world.jobs.clear();port.stock=[2,0,0];world.post_jobs()
 var budget:int=port.credits
 check(world.Service.offer(world,0).is_empty() and port.credits==budget,"A material order alone cannot fund a crew")
 computer.open_departures()
 check(computer.figures.text=="Waiting for work at destination" and computer.description.text.contains("4 components"),"Departures explains the shortage")
 computer.close()
 var order:Dictionary=world.jobs["15"];var units:int=order.units
 check(order.good==1 and units>=2,"Lab orders its missing components")
 flight.reset(world.R.CONTACTS[15].site);home._outside(true)
 var lab=flight.station_rooms[flight.berth]
 home.walker.global_position=lab.to_global(Vector3(-0.85,0.1,11.72))
 check(home._station()=="port_service","Operations terminal reachable from the arrival corridor")
 press(JOY_BUTTON_X)
 check(computer.visible and computer.title.text=="Life sciences lab" and computer.figures.text=="Waiting for supplies","Physical counter opens the local lab")
 press(JOY_BUTTON_B)
 check(computer.items[computer.index].id=="freight-15" and computer.description.text.contains("Requested by Life sciences lab"),"Counter links to the actual supply order")
 press(JOY_BUTTON_B);check(world.cargo_contract()=="15","Captain reserves from the work order")
 press(JOY_BUTTON_A);home._outside(false)
 flight.reset(world.R.CONTACTS[order.source].site);computer.open_deck_station("freight-15");press(JOY_BUTTON_B)
 flight.reset(world.R.CONTACTS[15].site);computer.open_deck_station("port-service")
 check(computer.description.text.contains("in transit"),"Staff distinguish loaded cargo from local stock")
 check(world.Service.offer(world,0).is_empty(),"Goods in transit do not release a relief flight")
 press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 check(port.stock[1]==units and world.manifest()=="","Receiving the shipment restores the actual lab inputs")
 var run:Dictionary=world.Service.offer(world,0)
 check(run.get("shift",false) and run.dest==15 and port.credits==budget-world.purchase_total(order)-run.fare,"Unloading two complete batches funds the scheduled crew")
 world.advance(30,2);computer.open_deck_station("port-service")
 check(world.Service.offer(world,0).id==run.id,"Published quote survives normal production drawing down its supplies")
 check(port.batch_due==120 and port.stock==[1,units-2,0] and computer.figures.text.contains("Culturing specimens"),"Funded lab shift starts once")
 check(home.store.save(home.rows),"Save during the shift")
 home._load_profile("courier");home._pause(false);world=flight.avionics.world;port=world.ports["15"]
 world.advance(89,2);check(port.batches==0 and port.stock[2]==0,"Offscreen lab does not finish early")
 world.advance(1,2);check(port.batches==1 and port.stock[2]==4,"Culture samples join export stock at deadline")
 var capacity:=Director.new()
 var lab_stock:Dictionary=capacity.ports["15"]
 lab_stock.stock=[8,8,24];lab_stock.batch_due=capacity.now+90
 var recipe:=Director.port_service(15)
 check(capacity.Yard.queued_batches(lab_stock,32,recipe)==1 and capacity.Service.offer(capacity,0).is_empty(),"The running batch already owns one of the last two output slots")
 lab_stock.stock[2]=20
 check(capacity.Service.offer(capacity,0).get("shift",false),"Two physically free output slots permit a new crew request")
 var legacy:=Director.new().snapshot();legacy.schema=7
 for site in [15,16,17,world.R.SOUNDING]:
  legacy.ports[str(site)].erase("batches");legacy.ports[str(site)].erase("batch_due")
 var migrated:=Director.upgrade_save(JSON.parse_string(JSON.stringify(legacy)))
 var reopened:=Director.new();reopened.restore(migrated)
 check(Director.valid_save(migrated) and reopened.ports["15"].stock==legacy.ports["15"].stock and reopened.ports["15"].batches==0,"Legacy warehouses retain stock and start with no invented shifts")
 var ferry:=Director.new()
 var id:=6;var ship:Dictionary=ferry.ships[str(id)]
 ship.site=14;ship.to=14;ship.fuel=0;ship.credits=200
 ferry.ports["14"].credits-=200;ferry.ports["14"].pump_price=3
 var hub:=Director.fuel_platform(14);var hop:=Director.leg_fuel(14,hub)
 ferry.ports["14"].fuel=hop
 var offer:Dictionary=ferry.jobs[str(19)]
 ferry.jobs.clear();ferry.jobs[str(19)]=offer
 offer.fee=200;ferry.now=24
 ferry.assign_job(id,ship)
 check(ship.phase=="fuel_stop" and ship.to==hub and ship.credits==200-hop*3 and offer.phase=="open","Carrier buys a real repositioning flight without claiming the order")
 var save:Dictionary=JSON.parse_string(JSON.stringify(ferry.snapshot()))
 check(Director.valid_save(save),"Repositioning flight survives save")
 var resumed:=Director.new();resumed.restore(save)
 resumed.advance(ship.until-ferry.now,1)
 check(resumed.ships[str(id)].site==hub and resumed.ships[str(id)].credits==ship.credits,"Arrival at the hub does not charge twice")
 if faults.is_empty():print("PASS: recipe shortages, controller freight delivery, funded relief after receipt, reserved output, saved production and four station services.")
 quit(0 if faults.is_empty() else 1)
