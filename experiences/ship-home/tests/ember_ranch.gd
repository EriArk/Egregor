# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const FarmPlan=preload("res://scripts/ranch_plan.gd")

func run() -> void:
 await prepare_islands()
 h.set_physics_process(true)
 var ranch=f.ranch
 check(f.ranch_berth==14,"Keep the saved berth at Ember Isle")
 f.reset(14);h.store.berth=14;h._outside(true)
 formation=f.trails[14]
 var site:int=h.passage_site()
 var world=f.avionics.world
 check(site==13 and world.districts[site].id=="range","Existing dairy district")
 check(formation.stops.has("creamery") and formation.stops.has("archive"),"Chart preserves ruins")
 for i in 2:
  var side:=1. if i==0 else -1.
  var flock=ranch.flocks[i]
  var other=ranch.flocks[1-i]
  place(FarmPlan.foot(FarmPlan.LANE+side*2.21,FarmPlan.BELL_Z))
  await frames(10)
  check(w.is_on_floor() and h._station()==FarmPlan.CALL[i],"Reach bell "+str(i))
  var before:Array=world.ports[str(site)].stock.duplicate()
  tap(JOY_BUTTON_X)
  check(flock.call_end>ranch.clock and other.call_end<=ranch.clock,"Independent bell")
  check(before==world.ports[str(site)].stock,"Bells must not grant cargo")
  await frames(610)
  check(flock.grazing==flock.herd.size(),"Animals reach feeder "+str(i))
  for a in flock.herd:
   check(a.tag.is_visible_in_tree() and a.tag.observation=="At the feeder" and absf(a.here.x-FarmPlan.LANE)>FarmPlan.FENCE,"Stay inside pasture")
  var at:=FarmPlan.foot(FarmPlan.LANE+side*1.33,40.84)
  await scan_samples({FarmPlan.HERD[i]:at},ranch.parent)
  h.kit.select_slot(0)
  place(FarmPlan.foot(FarmPlan.LANE+side*2.21,FarmPlan.BELL_Z))
  await frames(8);tap(JOY_BUTTON_X);await frames(165)
  check(flock.call_end<=ranch.clock and flock.grazing==0 and flock.herd[0].offset>flock.FEEDER,"Return to pasture")
 await scan_samples({"ember-dairy":FarmPlan.foot(FarmPlan.LANE,31.03)},ranch.parent)
 h.kit.select_slot(0)
 place(formation.nodes[formation.stops.creamery].p);await frames(15)
 check(w.is_on_floor() and h._station()=="dairy_exchange","Reach counter")
 tap(JOY_BUTTON_X)
 # The terminal reacts when the hand reaches it during the press animation.
 for tick in 60:
  if h.pressing.is_empty():break
  await physics_frame
 check(h.computer.visible and h.computer.page in [h.computer.WAREHOUSE,h.computer.SHARED_FREIGHT],"Use local warehouse")
 h.computer.close()
 var inputs:int=world.districts[site].need
 var goods:Array=world.ports[str(site)].stock
 var saved:=goods.duplicate()
 goods[0]=world.reserved_exports(site,0)+9;goods[inputs]=world.reserved_exports(site,inputs)
 world.jobs["ranch-test"]={"source":site,"good":0,"phase":"reserved","units":5}
 ranch.update_at=-1;ranch.tick(world,site,true,.01)
 check("4 READY" in ranch.dispatch.text and not ranch.supplied and ranch.bales[0].visible,"Shortfall and held exports")
 world.jobs.erase("ranch-test")
 goods[inputs]+=2
 ranch.update_at=-1;ranch.tick(world,site,true,.01)
 check("9 READY" in ranch.dispatch.text and ranch.supplied,"Resupply and release")
 var start:int=goods[0]
 world.League.shift(world.districts[site],goods,90,world.reserved_exports(site,inputs),world.MAX_STOCK)
 check(goods[0]==mini(world.MAX_STOCK,start+5) and goods[inputs]==world.reserved_exports(site,inputs),"Use free supplies for the dairy shift")
 goods.assign(saved)
 h._outside(false)
 check(not ranch.active and not ranch.crew[0].visible and not ranch.flocks[0].visible,"Dormant when away")
 print("EMBER RANCH: ","PASS" if errors.is_empty() else errors)
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)
