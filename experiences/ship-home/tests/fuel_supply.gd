# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Director:=preload("res://scripts/region_director.gd")
var faults:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:faults.append(why);push_error(why)

func press() -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=JOY_BUTTON_B;e.pressed=down;root.push_input(e,true)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://depot-"+str(Time.get_ticks_usec());home._load_profile("tanker");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var f=home.flight;var pc=home.computer;var w=f.avionics.world
 var key:="1";var buyer:Dictionary=w.ports[key];var platform:Dictionary=w.ports["0"]
 buyer.fuel=0;w.now=30;w.post_jobs()
 var job:Dictionary=w.jobs[key];var delivered:int=job.units*w.Board.CANISTER
 check(job.good==w.Board.FUEL and job.source==0 and delivered>0,"Empty island orders fuel from the regional platform")
 check(w.pump_stock(0)==platform.fuel-delivered,"Posted canisters are unavailable to the pump")
 var old:Dictionary=w.snapshot();old.schema=6;old.jobs.erase(key)
 for port in old.ports.values():port.erase("pump_price")
 var upgraded:=Director.upgrade_save(old)
 check(Director.valid_save(upgraded) and upgraded.ports[key].fuel==0,"Migration preserves empty tank and existing contracts")
 f.reset(w.R.CONTACTS[1].site);pc.open_deck_station("fuel-supply")
 check(pc.figures.text=="Carrier wanted" and pc.description.text.contains("fuel incoming"),"Controller supply board shows order")
 press();check(f.avionics.target==0,"Track the supplying platform")
 pc.open_deck_station("freight-"+key);press()
 f.reset(0);pc.open_deck_station("freight-"+key);press()
 check(w.manifest()==key and platform.fuel==w.DEPOT_CAPACITY-delivered and buyer.fuel==0,"Sealed canisters leave supplier on loading")
 home._load_profile("tanker");home._pause(false);w=f.avionics.world;buyer=w.ports[key]
 f.reset(w.R.CONTACTS[1].site);pc.open_deck_station("fuel-supply")
 check(pc.figures.text=="In transit","Saved shipment still en route")
 pc.open_deck_station("freight-"+key);press()
 check(buyer.fuel==delivered and w.captain_credits==job.fee and not w.unload_freight(key,1),"Delivered canisters enter pump and settle once")
 check(buyer.pump_price==ceili(float(w.purchase_total(job))/delivered),"Pump tariff reflects landed cost")
 # A genuinely stranded fleet cannot collect its own order. The public service vessel can.
 var sim:=Director.new()
 sim.ports[key].fuel=0
 for vessel in sim.ships.values():vessel.until=1100
 sim.advance(30,0)
 var request:Dictionary=sim.jobs[key]
 var fee:int=request.fee;var amount:int=request.units*sim.Board.CANISTER
 var invoice:=Director.purchase_total(request);var regional_tender:int=sim.RESPONDERS[0]
 sim.advance(sim.SERVICE_DISPATCH_DELAY,0)
 var tender:Dictionary=sim.vessel(regional_tender)
 check(tender.phase=="supply" and request.owner==regional_tender and sim.ports[key].fuel==0,"Service tender physically takes an unclaimed shipment")
 check(sim.ports["0"].fuel==sim.DEPOT_CAPACITY-amount-2*sim.leg_fuel(0,1),"Platform accounts for cargo and round trip")
 var saved:Dictionary=JSON.parse_string(JSON.stringify(sim.snapshot()))
 check(Director.valid_save(saved),"Tender and aboard freight validate together")
 var invalid:=saved.duplicate(true);invalid.jobs.erase(key)
 check(not Director.valid_save(invalid),"Orphaned supply trip rejected")
 var copy:=Director.new();copy.restore(saved)
 copy.advance(tender.until-sim.now,0)
 check(copy.ports[key].fuel==amount and copy.vessel(regional_tender).phase=="return","Arrival fills depot before tender returns")
 check(copy.ports["0"].credits==sim.STATION_FLOAT+invoice and copy.ports[key].credits==sim.STATION_FLOAT-invoice,"Public carrier and supplier paid once")
 var carrier:Dictionary=copy.ships["3"];carrier.site=1;carrier.to=1;carrier.fuel=0;carrier.credits=fee
 copy.ports[key].credits-=fee
 var before:int=copy.ports[key].fuel
 copy.assign_job(3,carrier)
 check(carrier.job!="" and copy.ports[key].fuel<before,"Stranded freighter buys from delivered fuel and resumes work")
 if faults.is_empty():print("PASS: platform, controller tracking, physical fuel cargo, migration, autonomous service, return flight, landed price and refuelling.")
 quit(0 if faults.is_empty() else 1)
