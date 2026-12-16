# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const World=preload("res://scripts/region_director.gd")
const T=World.Ticket
var errors:=0

func check(ok:bool,why:String) -> void:
 if not ok:
  errors+=1;push_error(why)

func roundtrip(w):
 var decoded=JSON.parse_string(JSON.stringify(w.snapshot()))
 check(World.valid_save(decoded),"Validate a complete home save")
 var next=World.new();next.restore(decoded)
 return next

func _initialize() -> void:
 var w=World.new()
 var total:=0
 var units:=0
 var oldest:Dictionary={}
 for watch in 150:
  # Settle real lots alongside regional haulers. Orders from other destinations
  # may have identical creation times but different receiving ports.
  for key in w.jobs.keys():
   var j:Dictionary=w.jobs[key]
   if j.phase!="open" or not w.load_freight(key,j.source):continue
   check(w.unload_freight(key,j.dest),"Handover")
   if oldest.is_empty():oldest=w.deliveries.back().duplicate(true)
   total+=1;units+=int(j.units)
   if total==46:break
  if total==46:break
  w.advance(30,0)
 check(total==46 and w.deliveries.size()==24 and w.record.recent.size()==12 and w.record.count("freight")==46,"Totals outlive both windows")
 w=roundtrip(w)
 var balance:int=w.captain_credits
 check(w.record.totals.freight.units==units and w.record.totals.freight.paid==balance and w.record.worked_at(oldest.dest),"Across reload")
 check(not w.record.delivery(oldest),"No credit for replay of an evicted receipt")
 var old:Dictionary=w.snapshot();old.erase("record")
 check(World.valid_save(old),"Legacy home")
 var copy=World.new();copy.restore(old)
 check(copy.record.count("freight")==24 and copy.captain_credits==w.captain_credits,"Import only existing receipts, no payout")
 copy=roundtrip(copy)
 check(copy.record.count("freight")==24,"Import once")
 var invalid:Dictionary=copy.snapshot()
 invalid.record.recent.append(invalid.record.recent[0])
 check(not World.valid_save(invalid),"Malformed evidence")
 for first in T.CLUES:
  var trial=World.new()
  check(T.choose(trial,first,T.STOPS[first],false),"Independent entry "+first)
  check(not T.choose(trial,first,T.STOPS[first],false),"Already read")
  for clue in T.CLUES:
   if clue!=first:check(T.choose(trial,clue,T.STOPS[clue],false),"Independent clue")
  trial=roundtrip(trial)
  check(not T.choose(trial,"boarded",1,true) and trial.record.memories.size()==3,"Investigating never accepts passage")
 check(not T.choose(w,"met",19,true) and T.choose(w,"met",1,false),"Talk at the orchard")
 check(T.choose(w,"asked",1,false) and not T.choose(w,"boarded",1,false),"No remote seat")
 check(w.embark_party("full","Test",w.seat_limit),"Full ship")
 check(not T.choose(w,"boarded",1,true) and T.choose(w,"arranged",1,false),"A full cabin can arrange a lift")
 check(not T.choose(w,"arranged",1,false) and not T.land(w,14),"No double passage")
 var arrival:int=T.due(w.now)
 w.advance(arrival-w.now-1,0)
 w=roundtrip(w)
 check(not w.record.memories.has("arrived") and w.record.count("referral")==0,"No recognition before courier arrival")
 w.advance(1,0);w=roundtrip(w)
 check(w.record.memories.arrived==arrival and w.record.count("referral")==1 and w.record.count("passengers")==0,"Correct role")
 check(w.passengers()==w.seat_limit and w.captain_credits==balance,"No seat or money side effects")
 w.advance(900,0)
 check(w.record.count("referral")==1 and not T.choose(w,"boarded",1,true),"No second credit")
 check(w.Line.path_between(1,14).is_empty(),"No public link invented")
 var fresh=World.new()
 check(fresh.record.totals.is_empty() and fresh.record.memories.is_empty(),"Separate campaign")
 if errors==0:print("PASS: 46 handovers, replay, legacy import, three first clues, full cabin, timed referral, private scope")
 quit(1 if errors else 0)
