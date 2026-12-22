# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany.gd"
var farm

func walk(x:float,z:float,row:int) -> void:
 var target:Vector3=farm.parent.to_global(Vector3(x,row*farm.STEP,z))
 var w=home.walker
 w.yaw=0
 for i in 4:await physics_frame
 Input.action_press("walk_run")
 for i in 840:
  var remaining:Vector3=target-w.global_position
  if Vector2(remaining.x,remaining.z).length()<.26:break
  for axis in [["walk_right",remaining.x],["walk_left",-remaining.x],["walk_back",remaining.z],["walk_forward",-remaining.z]]:
   if axis[1]>.14:Input.action_press(axis[0],minf(1.,axis[1]))
   else:Input.action_release(axis[0])
  await physics_frame
 for key in ["walk_run","walk_left","walk_right","walk_forward","walk_back"]:Input.action_release(key)
 await frames(7)
 var end:Vector3=farm.parent.to_local(w.global_position)
 check(w.is_on_floor() and w.global_position.distance_to(target)<.83,"Ramp to %s stopped at %s"%[Vector2(x,z),end])

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://terraces-"+str(Time.get_ticks_usec())
 home._load_profile("grower");home._pause(false)
 var f=home.flight
 var berth:int=f.terrace_berth
 check(berth==5,"Keep the existing berth in saves")
 f.reset(berth);home.store.berth=berth;home._outside(true)
 farm=f.terraces
 home.walker.global_position=farm.parent.to_global(Vector3(-.76,.04,39.73))
 await frames(6)
 await walk(-.77,30.51,1)
 check(home._station()=="garden","Starbloom accessible from landing")
 await walk(-.77,28.,1)
 await walk(0,19.19,2)
 await walk(6.07,19.19,2)
 check(home._station()=="fruit_exchange","Fruit counter")
 press(JOY_BUTTON_X)
 check(home.computer.page in [home.computer.WAREHOUSE,home.computer.SHARED_FREIGHT],"Open warehouse at packing house")
 home.computer.close()
 var world=f.avionics.world
 var site:int=home.passage_site()
 var stock:Array=world.ports[str(site)].stock
 var before:=stock.duplicate()
 var count:int=world.jobs.size()
 stock[0]=9;stock[1]=0
 world.jobs["test-garden"]={"source":site,"good":0,"phase":"reserved","units":5}
 farm.sample_time=-1;farm.tick(world,site,true)
 check("4 AVAILABLE" in farm.display.text and farm.stocks[0].visible and not farm.stocks[1].visible,"Exclude promised freight")
 check(farm.shift.text=="LOW SUPPLIES","Show shortfall")
 stock[1]=9;world.jobs.erase("test-garden")
 farm.sample_time=-1;farm.tick(world,site,true)
 check(farm.shift.text=="FULL HARVEST" and farm.stocks[2].visible and world.jobs.size()==count,"Release reserved fruit and restore full yield")
 stock.assign(before)
 await walk(0,19.19,2)
 await walk(0,7.48,3)
 await walk(-12.75,7.48,3)
 await walk(-12.75,38.97,0)
 await walk(17.25,39.51,0)
 await walk(17.25,7.48,3)
 await walk(0,7.48,3)
 await walk(-.72,39.38,0)
 check(farm.active and farm.crew.size()>=5,"Crew present")
 home._outside(false)
 check(not farm.active and not farm.crew[0].visible,"Crew sleeps on departure")
 print("CINDER: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
