# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Director:=preload("res://scripts/region_director.gd")
var failures:Array[String]=[]
func check(ok:bool,label:String) -> void:
 if not ok and label not in failures:failures.append(label);push_error(label)

func _initialize() -> void:
 var world:=Director.new()
 var key:String=world.jobs.keys()[0]
 var job:Dictionary=world.jobs[key]
 var units:int=world.ports[str(job.source)].stock[job.good]
 check(world.load_freight(key,job.source),"Captain can claim stock")
 check(not world.load_freight(key,job.source) and world.ports[str(job.source)].stock[job.good]==units-world.LOT,"Exactly one pickup")
 var legacy:=world.snapshot();legacy.schema=3;legacy.erase("captain_credits")
 for port in legacy.ports.values():port.erase("credits")
 for vessel in legacy.ships.values():vessel.erase("credits")
 for order in legacy.jobs.values():order.erase("fee")
 var converted:=Director.upgrade_save(JSON.parse_string(JSON.stringify(legacy)))
 check(Director.valid_save(converted) and converted.jobs[key].fee==job.fee and converted.jobs[key].phase=="aboard","In-transit legacy cargo gains a funded quote")
 var limited:=Director.new();limited.jobs.clear()
 limited.ports[key].credits=Director.purchase_total(job)/job.units;limited.post_jobs()
 check(limited.jobs[key].units==1 and Director.purchase_total(limited.jobs[key])==limited.ports[key].credits,"Only post affordable units")
 limited.jobs.erase(key);limited.ports[key].credits=job.fee/job.units;limited.post_jobs()
 check(not limited.jobs.has(key),"Covering freight alone cannot fund a purchase")
 # A cash-poor exporter can fund an import out of actual sale proceeds.
 var trade:=Director.new()
 var lot:Dictionary=trade.jobs[key];var exporter:String=str(lot.source)
 trade.jobs.erase(exporter)
 trade.ports[key].credits+=trade.ports[exporter].credits
 trade.ports[exporter].credits=0
 trade.post_jobs()
 check(not trade.jobs.has(exporter),"Empty treasury cannot fund a purchase")
 var quoted_price:int=lot.goods_value
 trade.ports[exporter].stock[lot.good]=lot.units
 check(Director.goods_unit_price(lot.good,lot.units)*lot.units>quoted_price,"Fresh quote would rise with scarcity")
 check(trade.load_freight(key,lot.source) and trade.unload_freight(key,lot.dest),"First real sale")
 trade.post_jobs()
 check(trade.jobs.has(exporter) and trade.ports[exporter].credits==quoted_price,"Original quote honoured and sale reopens purchasing")
 if trade.jobs.has(exporter):
  var purchase:Dictionary=trade.jobs[exporter]
  check(trade.load_freight(exporter,purchase.source) and trade.unload_freight(exporter,purchase.dest),"Exporter spends its proceeds on an import")
  check(trade.ports[exporter].credits==lot.goods_value-Director.purchase_total(purchase),"Both legs settle from finite balances")
 var old_money:=world.snapshot();old_money.schema=4
 old_money.ports[key].credits-=10;old_money.captain_credits+=10
 for order in old_money.jobs.values():order.erase("goods_value")
 var carried:=Director.upgrade_save(JSON.parse_string(JSON.stringify(old_money)))
 check(Director.valid_save(carried) and carried.jobs[key].goods_value==0 and carried.captain_credits==10,"Existing agreements and balances keep their original terms")
 var previous:=Director.new();previous.restore(carried)
 check(previous.unload_freight(key,job.dest) and previous.captain_credits==10+job.fee and previous.ports[str(job.source)].credits==Director.STATION_FLOAT,"Old freight settles at its original quote")
 var saved:Dictionary=JSON.parse_string(JSON.stringify(world.snapshot()))
 check(Director.valid_save(saved),"Validate occupied captain manifest")
 var overbooked:=saved.duplicate(true);overbooked.jobs[key].goods_value=overbooked.ports[key].credits
 check(not Director.valid_save(overbooked),"Reject underfunded combined hold")
 var resumed:=Director.new();resumed.restore(saved)
 check(not resumed.unload_freight(key,job.source) and resumed.unload_freight(key,job.dest) and not resumed.unload_freight(key,job.dest),"Deliver once at destination after reload")
 var phases:Dictionary={}
 var distressed:=false
 var finished:=false
 var tender_worked:=false
 var piracy:=false
 var begin:=Time.get_ticks_usec()
 for t in 10800:
  resumed.advance(1,0)
  for id:int in Director.FLEET:
   var phase:=resumed.phase_of(id)
   phases[phase]=true
   if phase=="distress":
    if distressed and not finished:
     finished=resumed.rescue(id,true);check(not resumed.rescue(id,true),"Rescue consumes the incident once")
    distressed=true
  for tender:Dictionary in resumed.tenders.values():
   if tender.phase=="repair":tender_worked=true
  if resumed.ships[str(resumed.R.HAULER)].raided:piracy=true
  if t%79==0:
   var checkpoint:Dictionary=JSON.parse_string(JSON.stringify(resumed.snapshot()))
   check(Director.valid_save(checkpoint),"Valid checkpoint at "+str(t))
   var copy:=Director.new();copy.restore(checkpoint)
   resumed.advance(.5,0);copy.advance(.5,0)
   resumed.advance(2,0);copy.advance(2,0)
   check(JSON.stringify(copy.snapshot())==JSON.stringify(resumed.snapshot()),"Deterministic continuation from JSON")
 for id:int in Director.FLEET:check(resumed.ships[str(id)].runs>0 and resumed.ships[str(id)].credits>0,"Paid deliveries for vessel "+str(id))
 check(tender_worked and piracy,"Station lifeboat reaches distress scene and a real laden hauler encounters Ash Jackal")
 check(resumed.record.count("aid")==1,"Only the captain’s successful restart counts, not tender work or a replay")
 check(finished and phases.has("flight") and phases.has("queue") and phases.has("service"),"Flight, queue, service and rescue all exercised")
 check(resumed.news.size()<=Director.HISTORY and JSON.stringify(resumed.snapshot()).length()<24000,"Bounded history and save size")
 var inflated:=resumed.snapshot();inflated.captain_credits+=1
 check(not Director.valid_save(inflated),"Reject credits without matching station debit")
 var damaged:=resumed.snapshot();damaged.ports["0"].queue.append(999)
 check(not Director.valid_save(damaged),"Invalid queue is rejected")
 # A single paid crossing cannot cover the empty leg to the hub.
 # The open return load can, without reserving either job on speculation.
 var remote:=Director.new()
 remote.jobs.clear();remote.now=9
 var pilot:Dictionary=remote.ships["21"]
 pilot.site=13;pilot.to=13;pilot.fuel=0;pilot.credits=100
 remote.ports["13"].credits-=100
 for berth in ["12","13","17","20"]:remote.ports[berth].pump_price=3
 remote.jobs["17"]={"source":20,"dest":17,"good":1,"phase":"open","born":0,"owner":-1,"units":4,"fee":24,"goods_value":24}
 remote.assign_job(21,pilot)
 check(pilot.phase=="idle","One marginal order cannot pay for repositioning")
 remote.jobs["20"]={"source":17,"dest":20,"good":2,"phase":"open","born":0,"owner":-1,"units":4,"fee":24,"goods_value":20}
 remote.assign_job(21,pilot)
 check(pilot.phase=="fuel_stop" and pilot.to==11 and pilot.credits==79 and Director.valid_save(remote.snapshot()),"Two paying loads justify a real flight to the hub")
 check(remote.jobs["17"].phase=="open" and remote.jobs["20"].phase=="open","Unclaimed work stays open")
 # Fuel starvation previously stopped every region after the short checkpoint run.
 var traffic:=Director.new()
 traffic.advance(9*3600,0)
 var runs:Dictionary={}
 for id:int in Director.FLEET:runs[id]=traffic.ships[str(id)].runs
 traffic.advance(3*3600,0)
 for id:int in Director.FLEET:
  check(traffic.ships[str(id)].runs>runs[id],"Freighter still delivering during hours 9–12: "+str(id))
 check(Director.valid_save(traffic.snapshot()),"Long-term fuel and credit balances remain valid")
 if failures.is_empty():print("PASS: regional checkpoints and twelve-hour unattended fuel and freight operation (",Time.get_ticks_usec()-begin," us).")
 quit(0 if failures.is_empty() else 1)
