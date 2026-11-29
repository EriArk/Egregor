# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var faults:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:faults.append(why);push_error(why)

func press(key:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=key;e.pressed=down;root.push_input(e,true)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://dispatch-"+str(Time.get_ticks_usec());home._load_profile("carrier");home._pause(false)
 var f=home.flight;var w=f.avionics.world;var pc=home.computer
 var key:String=w.jobs.keys()[0];var job:Dictionary=w.jobs[key]
 var lot:String=w.Board.freight_id(job)
 var target:int=job.dest;var origin:int=job.source;var good:int=job.good
 var old:Dictionary=w.snapshot();old.erase("deliveries");check(w.valid_save(old),"Prior checkpoints still load")
 var short_stock:Dictionary=old.duplicate(true)
 short_stock.ports[str(origin)].stock[good]=0
 check(not w.valid_save(short_stock),"Reject oversubscribed freight stock")
 f.reset(w.R.CONTACTS[target].site)
 pc.open_deck_station("freight-"+key)
 check(pc.action.text=="Reserve consignment","Receiver offers pickup contract")
 var initial:int=w.ports[str(origin)].stock[good]
 home.store.writable=false;home.store.error="Test disk unavailable";press(JOY_BUTTON_B)
 check(w.jobs[key].phase=="open" and pc.notice.text==home.store.error,"Failed save rolls back acceptance")
 home.store.writable=true;press(JOY_BUTTON_B)
 check(w.cargo_contract()==key and w.manifest()=="" and w.ports[str(origin)].stock[good]==initial,"Reservation neither loads nor consumes")
 check(not w.Board.accept(w.jobs[key],3) and not w.Board.release(w.jobs[key],3),"Another ship cannot claim or cancel it")
 pc.open_deck_station("release-"+key);press(JOY_BUTTON_B)
 check(w.cargo_contract()=="" and w.jobs[key].owner==-1,"Release via gamepad")
 pc.open_deck_station("freight-"+key);press(JOY_BUTTON_B)
 home._load_profile("carrier");home._pause(false);w=f.avionics.world
 check(w.cargo_contract()==key and w.manifest()=="","Pending pickup survives relaunch")
 f.reset(w.R.CONTACTS[target].site);pc.open_deck_station("freight-"+key);press(JOY_BUTTON_B)
 check(f.avionics.target==origin,"Tracking leads to the actual loading port")
 f.reset(w.R.CONTACTS[origin].site);pc.open_deck_station("freight-"+key);press(JOY_BUTTON_B)
 check(w.manifest()==key and w.ports[str(origin)].stock[good]==initial-w.LOT and not w.release_freight(key,lot),"Load once; no release after pickup")
 check(not w.unload_freight(key,origin),"Correct receiver required")
 f.reset(w.R.CONTACTS[target].site);pc.open_deck_station("freight-"+key)
 var stale:Dictionary=pc.items[pc.index].duplicate();var prior:int=w.ports[key].stock[good]
 press(JOY_BUTTON_B)
 check(w.ports[key].stock[good]==prior+w.LOT and w.deliveries.size()==1 and w.deliveries[0].id==lot,"Receipt tied to the physical transfer")
 w.advance(30,0);pc.freight_action(stale)
 check(w.deliveries.size()==1 and pc.notice.text.contains("no longer"),"A stale card cannot act on a later lot")
 pc.open_deck_station("delivery-log");press(JOY_BUTTON_B)
 check(pc.items.any(func(row):return row.id=="receipt-"+lot),"Controller shows receipt")
 var damaged:Dictionary=w.snapshot();damaged.deliveries.append(damaged.deliveries[0])
 check(not w.valid_save(damaged),"Duplicate receipt rejected")
 home._load_profile("carrier");w=f.avionics.world
 check(w.deliveries.size()==1 and w.deliveries[0].id==lot,"Log survives reopening")
 home._load_profile("visitor");check(f.avionics.world.deliveries.is_empty(),"Separate captain's log")
 if faults.is_empty():print("PASS: dispatch reservation, rollback, NPC contention, release, tracking, physical custody, receipts, stale actions and profile reload.")
 quit(0 if faults.is_empty() else 1)
