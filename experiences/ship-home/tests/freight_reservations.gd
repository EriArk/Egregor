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
 preload("cargo_fixture.gd").fit(home)
 var f=home.flight;var w=f.avionics.world;var pc=home.computer
 var key:String=w.jobs.keys()[0];var job:Dictionary=w.jobs[key]
 var fee:int=job.fee;var budget:int=w.ports[key].credits
 var goods:int=job.goods_value;var total:int=fee+goods;var seller:int=w.ports[str(job.source)].credits
 var lot:String=w.Board.freight_id(job)
 var target:int=job.dest;var origin:int=job.source;var good:int=job.good
 var old:Dictionary=w.snapshot();old.erase("deliveries");check(w.valid_save(old),"Prior checkpoints still load")
 var short_stock:Dictionary=old.duplicate(true)
 short_stock.ports[str(origin)].stock[good]=0
 check(not w.valid_save(short_stock),"Reject oversubscribed freight stock")
 f.reset(w.R.CONTACTS[target].site)
 pc.open_deck_station("freight-"+key)
 check(pc.description.text.contains("%d credits"%fee),"Firm offer visible before claiming")
 check(goods>0 and pc.description.text.contains("Compressed cargo") and not pc.description.text.contains("Supplier:"),"Show cargo requirement without port accounting")
 check(pc.action.text=="Accept","Receiver offers pickup contract")
 var initial:int=w.ports[str(origin)].stock[good]
 home.store.writable=false;home.store.error="Test disk unavailable";press(JOY_BUTTON_B)
 check(w.jobs[key].phase=="open" and pc.notice.text==home.store.error,"Failed save rolls back acceptance")
 home.store.writable=true;press(JOY_BUTTON_B)
 check(w.freight_held(target)==total and w.ports[key].credits==budget and w.captain_credits==0,"Reserve full fee without payment")
 check(w.cargo_contract()==key and w.manifest()=="" and w.ports[str(origin)].stock[good]==initial,"Reservation neither loads nor consumes")
 check(not w.Board.accept(w.jobs[key],3) and not w.Board.release(w.jobs[key],3),"Another ship cannot claim or cancel it")
 pc.open_deck_station("freight-"+key);press(JOY_BUTTON_B)
 check(home.paused and home.menu.page=="journal","Release through Journal")
 home.menu.journal.trigger(2);home.menu.journal.trigger(1);home.menu.back()
 check(w.freight_held(target)==0 and w.ports[key].credits==budget,"Release unlocks entire fee")
 check(w.cargo_contract()=="" and w.jobs[key].owner==-1,"Release via gamepad")
 pc.open_deck_station("freight-"+key);press(JOY_BUTTON_B)
 home._load_profile("carrier");home._pause(false);w=f.avionics.world
 check(w.cargo_contract()==key and w.manifest()=="","Pending pickup survives relaunch")
 f.reset(w.R.CONTACTS[target].site);pc.open_deck_station("freight-"+key);press(JOY_BUTTON_B)
 check(home.paused and home.menu.page=="journal","Reserved pallet opens its journal")
 var journal=home.menu.journal
 journal.trigger(1);journal.trigger(0);home.menu.back()
 check(f.avionics.target==origin,"Plot from journal leads to the loading port")
 f.reset(w.R.CONTACTS[origin].site);pc.open_deck_station("freight-"+key);press(JOY_BUTTON_B)
 check(w.manifest()==key and w.ports[str(origin)].stock[good]==initial-w.LOT and not w.release_freight(key,lot),"Load once; no release after pickup")
 check(w.ports[str(origin)].credits==seller,"No settlement at pickup")
 check(not w.unload_freight(key,origin),"Correct receiver required")
 f.reset(w.R.CONTACTS[target].site);pc.open_deck_station("freight-"+key)
 var stale:Dictionary=pc.items[pc.index].duplicate();var prior:int=w.ports[key].stock[good]
 home.store.writable=false;press(JOY_BUTTON_B)
 check(w.manifest()==key and w.freight_held(target)==total and w.captain_credits==0 and w.ports[key].stock[good]==prior,"Failed save restores cargo and credit reservation")
 check(w.ports[str(origin)].credits==seller and w.ports[key].credits==budget,"Failed save also rolls back both trading partners")
 home.store.writable=true;press(JOY_BUTTON_B)
 check(w.captain_credits==fee and w.ports[key].credits==budget-total and w.ports[str(origin)].credits==seller+goods and w.freight_held(target)==0,"Receiver paid carrier once")
 check(w.ports[key].stock[good]==prior+w.LOT and w.deliveries.size()==1 and w.deliveries[0].id==lot,"Receipt tied to the physical transfer")
 w.advance(30,0);pc.freight_action(stale)
 check(w.captain_credits==fee and w.deliveries.size()==1 and pc.notice.text.contains("no longer"),"A stale card cannot act on a later lot")
 pc.open_deck_station("delivery-log");press(JOY_BUTTON_B)
 check(pc.items.any(func(row):return row.id=="receipt-"+lot),"Controller shows receipt")
 pc.open_deck_station("receipt-"+lot)
 check(pc.description.text.contains("Supplier paid: %d cr"%goods) and pc.description.text.contains("+%d credits"%fee),"Receipt identifies amount paid")
 pc.open_deck_station("local-credits")
 check(pc.figures.text=="%d cr"%fee and pc.description.text.contains("reserved"),"Separate balance and station reserve visible")
 var damaged:Dictionary=w.snapshot();damaged.deliveries.append(damaged.deliveries[0])
 check(not w.valid_save(damaged),"Duplicate receipt rejected")
 home._load_profile("carrier");w=f.avionics.world
 check(w.deliveries.size()==1 and w.deliveries[0].paid==fee and w.deliveries[0].goods_value==goods and w.ports[str(origin)].credits==seller+goods and w.captain_credits==fee,"Ledger and paid receipt survive reopening")
 home._load_profile("visitor");check(f.avionics.world.captain_credits==0 and f.avionics.world.deliveries.is_empty(),"Separate captain's log")
 if faults.is_empty():print("PASS: controller trade, combined reserve, cancellation, cargo loading, failed-save rollback, supplier proceeds, carrier pay and receipt across reload.")
 quit(0 if faults.is_empty() else 1)
