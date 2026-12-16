# SPDX-License-Identifier: GPL-3.0-or-later
extends "artel.gd"

func _initialize() -> void:
 var w=W.new()
 var s=Store.new()
 var shop=w.company
 check(not shop.office(w,10),"Bazaar keeps its own waterfront")
 check(shop.register_at(w,20,1),"Metal works")
 w.pay_local(11,50);shop.transfer(w,50)
 w.advance(30,2)
 check(shop.quote(w,0).is_empty() and shop.quote(w,11).is_empty(),"No cross-region or wrong-input delivery")
 check(shop.quote(w,17).get("units",0)==2,"Assay office needs two lots of metal")
 check(shop.terms(w,s,17).is_empty(),"No contract without staff")
 shop.hire(w,20,"hand");shop.hire(w,20,"pilot")
 check(shop.terms(w,s,17).is_empty(),"No imaginary spare ship")
 s.parked.bison=Fleet.build_order(s,4)
 var config:=JSON.stringify(s.parked)
 var terms:Dictionary=shop.terms(w,s,17)
 if terms.is_empty():push_error("No line to Cinder Exchange");quit(1);return
 var untouched:Dictionary=w.snapshot()
 var initial:int=w.ports["20"].stock[1]
 var supply:int=w.supply_gap(17,1)
 shop.book.limit=12
 check(not shop.sign(w,s,terms) and w.ports["20"].stock[1]==initial,"Reprice before signing")
 w.restore(untouched)
 check(shop.sign(w,s,terms) and not shop.sign(w,s,terms),"No duplicate contract")
 check(w.supply_gap(17,1)==supply-2 and w.ports["20"].stock[1]==initial-2,"Reserve exact component volume")
 check(shop.book.cash==46 and shop.reserved()=="bison" and shop.track(w,2).is_empty(),"One paid shift with no ghost flight")
 reload_state(w,"packing for Cinder")
 var packed:Dictionary=w.snapshot()
 s.region_state=packed
 check(s.valid_assignment(s.parked) and not s.valid_assignment({}),"Require parked hull during shift")
 var corrupted:Dictionary=w.snapshot()
 corrupted.company.agreement.left=0
 check(not W.valid_save(corrupted),"No empty recurring counter")
 corrupted=w.snapshot();corrupted.company.agreement.dest=12
 check(not W.valid_save(corrupted),"Do not retarget paid goods")
 shop.book.limit=0
 w.advance(39,2)
 check(shop.book.order.stage=="ready" and shop.book.cash==46 and shop.assigned()=="","Cap pauses departure")
 check(not shop.carry(w,20) and not shop.dispatch(w,s,shop.estimate(w,s)),"Cannot take a lot twice")
 check(shop.stop(w) and shop.carry(w,20) and shop.reserved()=="","Owner takes over without paying another shift")
 var food:int=w.ports["17"].stock[0]
 var parts:int=w.ports["17"].stock[1]
 check(shop.deliver(w,17) and w.ports["17"].stock[1]==parts+2 and w.ports["17"].stock[0]==food,"Industrial lot arrives as parts")
 reload_state(w,"personal delivery")
 w.restore(packed)
 shop.transfer(w,-45)
 w.advance(35,2)
 check("Deposit" in shop.next_trip(w).reason and shop.book.cash==1,"No personal auto-debit")
 shop.transfer(w,45)
 var yard:Dictionary=w.ports["11"]
 var fuel:int=yard.fuel
 yard.fuel=0
 shop.tick(w)
 check("fuel" in shop.next_trip(w).reason and shop.assigned()=="","Cannot fly dry")
 yard.fuel=fuel;yard.pump_price=2;shop.book.limit=96;shop.tick(w)
 check("agreed" in shop.next_trip(w).reason and shop.book.cash==46,"No unapproved price hike")
 yard.pump_price=1;shop.tick(w)
 check(shop.assigned()=="bison" and yard.fuel==fuel-terms.fuel,"Launch once when fuel returns")
 w.advance(shop.book.flight.duration+5,2)
 reload_state(w,"in transit")
 check(shop.recall(w) and not shop.book.has("agreement"),"Recall cancels future deliveries")
 w.advance(650,2)
 check(shop.reserved()=="" and shop.book.order.stage=="ready" and shop.book.sold==0,"Returned goods stay at the works")
 w.restore(packed)
 w.advance(36,2)
 check(shop.stop(w) and shop.reserved()=="bison","Stopping renewals cannot release a flying ship")
 w.advance(850,2)
 check(shop.book.sold==2 and shop.reserved()=="","One delivery after stop")
 w.restore(packed)
 for i in 3:
  for j in 1700:
   if shop.book.runs>i:break
   w.advance(1,2)
  check(shop.book.runs==i+1 and shop.book.shifts==i+1,"One payment per completed delivery")
  reload_state(w,"settled %d"%i)
  if i==0:
   var original:Dictionary=w.snapshot()
   w.advance(shop.book.flight.duration,2)
   w.ports["17"].stock[1]=W.MAX_STOCK
   var cash:int=shop.book.cash
   shop.tick(w)
   check("buyer" in shop.next_trip(w).reason and shop.book.cash==cash and shop.book.order.is_empty(),"Wait for demand without wages")
   w.restore(original)
 w.advance(1000,0)
 check(shop.book.cash==50+3*(terms.pay-terms.ceiling) and shop.book.sold==6,"Three net payments, no fourth run")
 check(not shop.book.has("agreement") and shop.reserved()=="" and JSON.stringify(s.parked)==config,"Ship released intact")
 check(w.ports["17"].batches>0 and w.captain_credits==0,"Working assay office and isolated captain account")
 reload_state(w,"contract complete")
 w=W.new();shop=w.company
 check(shop.register_at(w,8,0),"Sample collection")
 var sample:Dictionary=shop.quote(w,0)
 var lab:int=w.ports["0"].stock[2]
 check(shop.book_shift(w,8,sample,false) and shop.carry(w,8) and shop.deliver(w,0),"Research to shipyard")
 check(w.ports["0"].stock[2]==lab+2,"Second recipe input accepted")
 reload_state(w,"lab delivery")
 if not errors:print("PASS: industrial contracts, production inputs, crew, price ceiling, idle waits, takeover, recall, reloads and escrow")
 quit(1 if errors else 0)
