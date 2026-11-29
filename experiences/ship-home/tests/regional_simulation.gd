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
 limited.ports[key].credits=job.fee/job.units;limited.post_jobs()
 check(limited.jobs[key].units==1 and limited.jobs[key].fee==limited.ports[key].credits,"Only post affordable units")
 limited.jobs.erase(key);limited.ports[key].credits=0;limited.post_jobs()
 check(not limited.jobs.has(key),"No unfunded offers")
 var saved:Dictionary=JSON.parse_string(JSON.stringify(world.snapshot()))
 check(Director.valid_save(saved),"Validate occupied captain manifest")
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
 check(finished and phases.has("flight") and phases.has("queue") and phases.has("service"),"Flight, queue, service and rescue all exercised")
 check(resumed.news.size()<=Director.HISTORY and JSON.stringify(resumed.snapshot()).length()<24000,"Bounded history and save size")
 var inflated:=resumed.snapshot();inflated.captain_credits+=1
 check(not Director.valid_save(inflated),"Reject credits without matching station debit")
 var damaged:=resumed.snapshot();damaged.ports["0"].queue.append(999)
 check(not Director.valid_save(damaged),"Invalid queue is rejected")
 if failures.is_empty():print("PASS: three simulated hours across four regions, freight, recovery, persistence (",Time.get_ticks_usec()-begin," us).")
 quit(0 if failures.is_empty() else 1)
