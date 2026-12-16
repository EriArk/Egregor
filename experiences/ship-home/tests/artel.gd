# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const W=preload("res://scripts/region_director.gd")
const Fleet=preload("res://scripts/fleet.gd")
const Store=preload("res://scripts/layout_store.gd")
var errors:=0

func check(ok:bool,why:String)->void:
 if not ok:errors+=1;push_error(why)

func reload_state(w,stage:String) -> void:
 var v:Dictionary=JSON.parse_string(JSON.stringify(w.snapshot()))
 check(W.valid_save(v),stage+" ledger invalid")
 w.restore(v)
 check(W.valid_save(w.snapshot()),stage+" restore invalid")

func _initialize() -> void:
 var w=W.new()
 var s=Store.new()
 var old:Dictionary=w.snapshot()
 old.erase("company")
 check(W.valid_save(old),"Daily 49 save")
 var shop=w.company
 check(not shop.register_at(w,0,0) and shop.register_at(w,18,1),"Register only at a producing island")
 check(not shop.register_at(w,1,1),"No second registration")
 var before:int=w.ports["18"].stock[0]
 var quote:Dictionary=shop.quote(w,10)
 check(quote.get("units",0)==2,"Bazaar demand")
 if quote.is_empty():quit(1);return
 check(not shop.book_shift(w,1,quote,false) and not shop.book_shift(w,18,quote,true),"No remote hands or unpaid hire")
 var gap:int=w.supply_gap(10,0)
 check(shop.book_shift(w,18,quote,false) and not shop.book_shift(w,18,quote,false),"Exactly one production order")
 check(w.ports["18"].stock[0]==before-2 and w.supply_gap(10,0)==gap-2,"Real inventory, no double booking")
 check(shop.carry(w,18) and not shop.deliver(w,1),"Hold locks to origin and buyer")
 reload_state(w,"loaded")
 var inventory:int=w.ports["10"].stock[0]
 check(shop.deliver(w,10) and not shop.deliver(w,10),"Delivery once")
 check(shop.book.cash==quote.pay and w.captain_credits==0 and w.ports["10"].stock[0]==inventory+2,"Delivery funded by client")
 check(shop.transfer(w,-8) and not shop.transfer(w,10) and shop.transfer(w,8),"Explicit transfers only")
 reload_state(w,"first delivery")
 for role in shop.ROLES:
  check(not shop.hire(w,1,role) and shop.hire(w,18,role) and not shop.hire(w,18,role),"Hire locally once")
 shop.book.limit=0
 quote=shop.quote(w,10)
 check(not shop.book_shift(w,1,quote,true),"Lay up")
 shop.limit_next(w)
 check(shop.book_shift(w,1,quote,true),"Paid packing")
 reload_state(w,"packing")
 w.advance(35,0)
 check(shop.book.order.stage=="ready" and shop.book.shifts==1,"First shift")
 check(shop.estimate(w,s).is_empty(),"No invented ship")
 s.parked.bison=Fleet.build_order(s,0)
 var config:=JSON.stringify(s.parked)
 var original:Dictionary=w.snapshot()
 var invalid:Dictionary=original.duplicate(true)
 invalid.company.order.pay+=1;invalid.ports["10"].credits-=1
 check(not W.valid_save(invalid),"Changed price even if balances add up")
 var p:Dictionary=shop.estimate(w,s)
 check(p.reason!="" and not shop.dispatch(w,s,p),"Cap includes paid hand")
 shop.book.limit=96
 w.pay_local(0,80);shop.transfer(w,80)
 p=shop.estimate(w,s)
 var fuel:int=w.pump_stock(0)
 check(shop.dispatch(w,s,p) and not shop.dispatch(w,s,p) and w.pump_stock(0)==fuel-p.fuel,"Lock and pay once")
 w.advance(4,0)
 var pos:Vector3=shop.track(w,0).from
 check(shop.recall(w) and not shop.recall(w) and shop.track(w,0).from.distance_to(pos)<.01,"Reverse in place")
 reload_state(w,"recall empty")
 w.advance(4,0)
 check(shop.assigned()=="" and shop.book.order.stage=="ready","Pickup cancelled")
 check(shop.estimate(w,s).reason.begins_with("Wait for fuel") and not shop.dispatch(w,s,p),"Cannot reuse tank")
 w.advance(120,0)
 check(shop.dispatch(w,s,shop.estimate(w,s)),"Redispatch")
 w.advance(shop.book.flight.duration+3,0)
 var balance:int=shop.book.cash
 check(not shop.carry(w,18) and shop.recall(w),"Cargo recalled once")
 reload_state(w,"recall loaded")
 w.advance(3,0)
 check(shop.book.order.stage=="ready" and shop.book.cash==balance,"Return without payout")
 w.advance(shop.book.flight.duration,0)
 check(shop.dispatch(w,s,shop.estimate(w,s)),"Pilot goes again")
 reload_state(w,"outgoing")
 w.advance(shop.book.flight.duration,0)
 reload_state(w,"to market")
 balance=shop.book.cash
 w.advance(shop.book.flight.duration,0)
 check(shop.book.cash==balance+quote.pay and shop.book.runs==1 and not shop.recall(w),"One settlement at arrival")
 reload_state(w,"return")
 w.advance(1000,0)
 check(shop.assigned()=="" and shop.book.order.is_empty() and shop.book.cash==balance+quote.pay,"No unattended recurring wages")
 check(JSON.stringify(s.parked)==config,"Home berth, loadout, fuel and hold untouched")
 reload_state(w,"idle")
 var v:Dictionary=w.snapshot()
 v.company.cash+=1
 check(not W.valid_save(v),"Unbacked credit")
 v=w.snapshot();v.company.flight={"hull":"bison"}
 check(not W.valid_save(v),"Truncated flight")
 # Reverse the roles of the two real hulls, without creating a third.
 w.restore(original);s.model=Fleet.INDUSTRIAL;s.parked={"saucer":Fleet.build_order(s,0)}
 shop.book.limit=96;w.pay_local(0,80);shop.transfer(w,80)
 var light:Dictionary=shop.estimate(w,s)
 check(shop.dispatch(w,s,light) and shop.assigned()==Fleet.HOME and not shop.track(w,0).industrial,"Wayfarer is available while flying Bison")
 reload_state(w,"Wayfarer travel")
 check(shop.track(w,1).is_empty(),"Never leaks across regions")
 w.restore(old)
 check(shop.book.is_empty(),"Legacy profile clears active business")
 if not errors:print("PASS: fresh start, paid packing, escrow, recall on both legs, hull and account isolation")
 quit(1 if errors else 0)
