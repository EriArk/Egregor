# SPDX-License-Identifier: GPL-3.0-or-later
extends "pier03_ferry.gd"
## Enter through the real field action on a starter ship and a visiting ticket.
## Follow the local ingredient through a disk failure, reload and galley use.

func greens() -> int:
 return w.life.pantry.get("greens",0)

func stand_at(id:String) -> void:
 if not check(h.harvest.sites.has(id),"Plant present "+id):return
 var f=h.flight
 var point:Dictionary=h.harvest.sites[id]
 var shore:Vector3=f.BERTHS[1]+f.ISLAND_CENTER
 h.walker.global_position=f.to_global(shore+point.at+Vector3(0,.22,1.04))
 h.walker.velocity=Vector3.ZERO
 for i in 20:await physics_frame
 check(h.walker.is_on_floor() and h._station()==id,"Reach "+id+" · "+h._station())
 var aim=h._station_target(id)
 check(aim is Vector3 and h.walker.global_position.distance_to(aim)<1.9,"Reachable fruit "+id)

func pick() -> void:
 use()
 for i in 65:
  if h.pressing.is_empty():break
  await physics_frame
 check(h.pressing.is_empty(),"Pick finished")

func cross(site:int) -> bool:
 if not board(site):return false
 var arrival:=Line.arrival(w.passage)
 var dest:int=Line.voyage(w.passage).dest
 skip(arrival)
 return check(h.passage_action("alight",-1,h.passage_site())=="" and h.passage_site()==dest,"Reach "+str(dest))

func run() -> void:
 h=load("res://main.tscn").instantiate()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host()
 h.store.directory="user://harvest-"+str(Time.get_ticks_usec())
 profile("starter")
 h.flight.avionics.fuel=0.
 for i in 6:await physics_frame
 check(h._station()=="ferry_pier","Boarding retains priority")
 h.harvest.nearby(h)
 if not check(h.harvest.sites.has("fruit/mother"),"Mother tree by the boards"):h._finish_exit(1);return
 await stand_at("fruit/mother")
 check(not w.devices.online() and w.captain_credits==0 and greens()==0,"Empty starter inventory")
 h.kit.held=true
 check(h.harvest.nearby(h)=="","A held field tool retains control")
 h.kit.held=false
 h.harvest.collect(h,"fruit/apple-0")
 check(greens()==0,"A stale interaction cannot pick from a distant tree")
 h.store.writable=false
 await pick()
 check(greens()==0 and w.life.town(1).basket<0,"No payout to a read-only profile")
 h.store.writable=true
 if not check(h.store.save(h.rows),"Save starter profile"):h._finish_exit(1);return
 var saved:Dictionary=h.store.region_state
 var stock:int=w.ports["1"].stock[0]
 # Fail the actual write after the save signal has staged a new world snapshot.
 var temporary:String=h.store.path()+".tmp"
 if not check(DirAccess.make_dir_absolute(temporary)==OK,"Block temporary output"):h._finish_exit(1);return
 await pick()
 check(DirAccess.remove_absolute(temporary)==OK,"Allow retry")
 check(greens()==0 and w.life.town(1).basket<0 and w.ports["1"].stock[0]==stock and is_same(saved,h.store.region_state),"Rollback pantry, clock, stock and staged save")
 await pick()
 check(greens()==1 and w.ports["1"].stock[0]==stock-1 and w.captain_credits==0,"One basket at the tree, no credit minted")
 check(not w.life.basket(w,1),"One shared cooldown with the terminal")
 profile("starter")
 if not check(greens()==1 and w.life.basket_reason(w,1).begins_with("Next basket"),"Harvest persists"):h._finish_exit(1);return
 var count:=1
 for kind:String in ["apple","pear","plum","currant","blueberry"]:
  var id:="fruit/"+kind+"-0"
  if not check(h.harvest.sites.has(id) and h.harvest.sites[id].kind==kind,"Matching plant "+id):h._finish_exit(1);return
  await stand_at(id)
  await pick()
  check(greens()==count,"Other plants share the existing clock")
  skip(w.life.town(1).basket+120)
  stock=w.ports["1"].stock[0]
  check(h.harvest.caption(h,id)!="","Action on "+kind)
  await pick()
  count+=1
  check(greens()==count and w.ports["1"].stock[0]==stock-1,"One surplus unit from "+kind)
 skip(w.life.town(1).basket+120)
 stock=w.ports["1"].stock[0]
 w.life.pantry.greens=w.life.CAP
 await pick()
 check(greens()==w.life.CAP and w.ports["1"].stock[0]==stock,"Pantry cap")
 w.life.pantry.greens=count
 w.ports["1"].stock[0]=w.districts[1].reserve
 await pick()
 check(greens()==count and w.ports["1"].stock[0]==w.districts[1].reserve,"Respect local reserves")
 w.ports["1"].stock[0]=stock
 h._outside(false)
 var galley=h.galley
 galley.open(false)
 galley.selected=galley.BOOK.data.recipes.size()+1
 galley.cook_player=h.profile
 galley.step=galley.Step.RESULT
 check(galley.use_local(false) and not galley.use_local(false),"Cook one local salad")
 check(greens()==count-1 and w.life.meals.get("greens")==1 and w.captain_credits==w.GALLEY_FEE,"Galley pays once")
 galley.close()
 profile("visitor")
 h.flight.reset(6)
 h.store.berth=6
 h.step_onto_pier(1)
 check(greens()==0 and h.harvest.nearby(h)=="","Separate profile and station")
 var fare:=2*Line.FARE
 w.ports["0"].credits-=fare
 w.captain_credits+=fare
 h.passage_action("buy",-1,15,1)
 if not cross(15):h._finish_exit(1);return
 # The visitor's ship faces another direction at home. A print must still
 # point along the visible trail, in the island frame used by the host.
 var f=h.flight
 var centre:Vector3=f.BERTHS[1]+f.ISLAND_CENTER
 var pad:Vector3=f.to_local(h.hare.global_position)-centre
 check(h.hare.visible and pad.distance_to(Vector3(-30,.002,48))<.01,"Hare anchored at the orchard on arrival")
 h.hare.leave_track(h.hare.foot,Vector3(.6,0,-.8),h.hare.elapsed)
 var mark=h.hare.prints[(h.hare.sequence-1)%h.hare.prints.size()]
 var previous:Basis=h.walker.camera.global_basis
 var dir:Vector3=f.global_basis*mark.heading
 h.walker.camera.global_basis=Basis.looking_at(dir,Vector3.UP)
 check(h.hare.track_reading(mark,h.walker.camera).ends_with("↑ Ahead"),"Trail bearing on arrival by Reed")
 h.walker.camera.global_basis=previous
 await stand_at("fruit/blueberry-0")
 await pick()
 check(greens()==1 and h.flight.berth==6 and Line.escrow(w.passage)==Line.FARE,"Visitor retains home berth and return fare")
 h.step_onto_pier(1)
 if not cross(1):h._finish_exit(1);return
 check(w.passage.is_empty() and greens()==1 and w.valid_save(w.snapshot()),"Home with the same basket")
 if not errors:print("PASS: Echo orchard harvest, five species, rollback, limits, restart, salad and Reed return")
 h._finish_exit(int(errors>0))
