# SPDX-License-Identifier: GPL-3.0-or-later
extends "mining.gd"
const Plan=preload("res://scripts/kiln_plan.gd")
var works

func stand(p:Vector3,action:String) -> void:
 home.walker.velocity=Vector3.ZERO
 home.walker.global_position=works.parent.to_global(p+Vector3.UP*.065)
 await frames(10)
 var end:Vector3=works.parent.to_local(home.walker.global_position)
 check(home.walker.is_on_floor() and home._station()==action,"Expected %s at %s, found %s at %s"%[action,p,home._station(),end])

func take_lift(action:String,y:float) -> void:
 press(JOY_BUTTON_X)
 check(home.riding,"Board "+action)
 await frames(120)
 var end:Vector3=works.parent.to_local(home.walker.global_position)
 check(not home.riding and home.walker.is_on_floor() and absf(end.y-y)<.12 and home._station()==action,"Exit %s on foot at %s, got %s"%[action,y,end])

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home);mine=home.mine
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://kiln-"+str(Time.get_ticks_usec())
 home._load_profile("miner");home._pause(false)
 var f=home.flight
 works=f.kiln
 check(f.kiln_berth==11,"Keep existing berth")
 f.reset(11);home.store.berth=11;home._outside(true)
 var site:int=home.passage_site()
 check(site==20,"Kiln district")
 works.lifts[0].position.y=Plan.LOW
 await stand(Plan.SHAFT+Vector3.BACK*3.1,"pit_lift")
 check(works.lifts[0].position.y==0.,"Call a platform left underground")
 await take_lift("pit_lift",Plan.LOW)
 var first:Vector3=works.carts[0].position
 await stand(Plan.VEIN+Vector3.BACK*1.25,"mine")
 check(works.carts[0].position!=first,"Haulage runs in the drift")
 if home._station()=="mine":
  press(JOY_BUTTON_X)
  if mine.active:
   for i in 3:await hit()
  check(not mine.active and home.store.ore.has("magnetite"),"Three cuts yield magnetite")
 await frames(85)
 await stand(Plan.SHAFT+Vector3(0,Plan.LOW,2.84),"pit_lift")
 await take_lift("pit_lift",0.)
 await stand(Plan.SKY+Vector3.BACK*2.6,"rim_lift")
 await take_lift("rim_lift",Plan.RISE*3.)
 await stand(Plan.SKY+Vector3(0,Plan.RISE*3.,-2.65),"rim_lift")
 await take_lift("rim_lift",0.)
 await stand(Plan.DESK+Vector3(0,-.89,1.1),"ore_exchange")
 press(JOY_BUTTON_X)
 check(home.computer.page in [home.computer.WAREHOUSE,home.computer.SHARED_FREIGHT],"Direct access to cargo")
 home.computer.close()
 var world=f.avionics.world
 var stock:Array=world.ports[str(site)].stock
 var before:=stock.duplicate()
 stock[1]=9+world.reserved_exports(site,1);stock[2]=0
 world.jobs["test-kiln"]={"source":site,"good":1,"phase":"reserved","units":5}
 works.shift_tick=-1;works.tick(world,site,true)
 check("4 AVAILABLE" in works.ore_label.text and works.shift_label.text=="LOW SUPPLIES","Deduct reservations and show shortfall")
 stock[2]=9+world.reserved_exports(site,2);world.jobs.erase("test-kiln")
 works.shift_tick=-1;works.tick(world,site,true)
 check("9 AVAILABLE" in works.ore_label.text and works.shift_label.text=="REFINING","Recover output")
 stock.assign(before)
 home._outside(false)
 check(not works.active and not works.crew[0].visible,"Workers sleep outside the port")
 print("KILN: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
