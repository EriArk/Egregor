# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const Quays=preload("res://scripts/atoll_plan.gd")

func run() -> void:
 await prepare_islands()
 h.set_physics_process(true)
 var town=f.atoll
 check(f.atoll_berth==15,"Keep the existing berth")
 f.reset(15);h.store.berth=15;h._outside(true)
 formation=f.trails[15]
 var site:int=h.passage_site()
 var world=f.avionics.world
 var climate=f.climates[site]
 check(site==14 and world.districts[site].id=="homes","Residential inventory")
 for key in ["bakery","cafe","tide_clock","lookout","archive"]:
  check(formation.stops.has(key),"Missing landmark "+key)
 place(Quays.BAKERY);await frames(12)
 check(w.is_on_floor() and h._station()=="bread_exchange","At the counter")
 tap(JOY_BUTTON_X)
 check(h.computer.page in [h.computer.WAREHOUSE,h.computer.SHARED_FREIGHT],"Collect through existing warehouse")
 h.computer.close()
 for i in 2:
  place(Quays.CAFE if i==0 else Vector3(-65.72,0,45.41));await frames(10)
  check(w.is_on_floor() and h._station()=="atoll_seat/"+str(i),"Seat "+str(i))
  tap(JOY_BUTTON_X);await frames(4)
  check(h.leisure==town.seats[i] and w.stationary,"Rest")
  tap(JOY_BUTTON_X);await frames(4)
  check(h.leisure==null and not w.stationary,"Get up")
  h._end_leisure()
 await scan_samples({"atoll-clock":Quays.PLAZA,"atoll-oven":Vector3(-55.28,0,33.),"atoll-cafe":Vector3(-70.12,0,33.)},town.parent)
 h.kit.select_slot(0)
 var visitor=town.neighbours.back()
 place(visitor.position+Vector3(.19,0,.15));await frames(4)
 check(h._station().begins_with("neighbour/"),"Meet a neighbour")
 tap(JOY_BUTTON_X);await frames(4)
 check(town.neighbours.any(func(n):return n.paused_at>=0.),"Turn to speak")
 var courier=town.neighbours[0]
 var start_time:float=fposmod(9.-climate.phase,24.)*climate.period/24.
 start_time+=courier.period-fposmod(start_time+courier.offset,courier.period)
 var stock:Array=world.ports[str(site)].stock
 var saved:=stock.duplicate()
 var inputs:int=world.districts[site].need
 stock[0]=world.reserved_exports(site,0)+9;stock[inputs]=world.reserved_exports(site,inputs)
 world.jobs["atoll-test"]={"source":site,"good":0,"phase":"reserved","units":5}
 town.update_at=-1;town.tick(world,site,start_time,climate,true)
 check("4 READY" in town.dispatch.text and not town.supplied,"Reserved freight")
 var before:=stock.duplicate()
 for i in 7:
  courier.step(start_time+courier.phases[i]+.09,climate,town.illustrator)
  check(courier.visible and courier.carrying==(i in [2,3,4]),"Bread route stop "+str(i))
 var middle:float=start_time+(courier.phases[2]+courier.phases[3])*.5
 courier.step(middle,climate,town.illustrator)
 check(courier.position.y>1.24 and courier.basket.visible,"Cross the bridge carrying bread")
 courier.speak(courier.position+Vector3.RIGHT)
 courier.step(middle+1.,climate,town.illustrator)
 check(courier.basket.visible and courier.animator.current_animation=="Idle_Carry","Hold the bread while talking")
 check(courier.display.get_node("Chubrik").look.id=="atoll/Nila","Nila keeps her appearance at the bridge")
 courier.step(middle+3.65,climate,town.illustrator)
 check(courier.paused_at<0 and courier.carrying and courier.basket.visible,"Resume delivery with the same tray")
 check(before==stock,"No extra shift or grant")
 world.jobs.erase("atoll-test");stock[inputs]+=2
 town.update_at=-1;town.tick(world,site,start_time,climate,true)
 check("9 READY" in town.dispatch.text and town.supplied and not town.lanterns.visible,"Resupplied in daylight")
 var count:int=stock[0]
 world.League.shift(world.districts[site],stock,60,world.reserved_exports(site,inputs),world.MAX_STOCK)
 check(stock[0]==mini(world.MAX_STOCK,count+2) and stock[inputs]==world.reserved_exports(site,inputs),"One shift")
 stock.assign(saved)
 town.tick(world,site,fposmod(23.25-climate.phase,24.)*climate.period/24.,climate,true)
 check(town.lanterns.visible and is_equal_approx(town.hands[1].rotation.z,-PI*.5),"Local time at night")
 for i in 2:
  var hand:Node3D=town.hands[i]
  check(hand.get_child_count()==1,"Moving pointer must survive static batching")
  if hand.get_child_count()==1:
   var face:MultiMeshInstance3D=hand.get_child(0)
   # The headless renderer does not retain the instance buffer. Test the visible mesh axis.
   check(face.multimesh.instance_count==1,"Single hand")
   var dir:=face.global_basis.y.normalized()
   check(dir.dot(Vector3.LEFT if i else Vector3.UP)>.89,"Rendered clock at 23:15")
 h._outside(false)
 check(not town.active and not town.neighbours.back().visible and not town.crew[0].visible,"Off duty")
 print("GLASS ATOLL: ","PASS" if errors.is_empty() else errors)
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)
