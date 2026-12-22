# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const World=preload("res://scripts/region_director.gd")
const Line=preload("res://scripts/public_line.gd")
const Places=preload("res://scripts/atlas_places.gd")
var errors:=0

func check(ok:bool,why:String) -> void:
 if not ok:errors+=1;push_error(why)

func _initialize() -> void:
 for plan in Line.PLANS:
  var w:=World.new()
  w.pay_local(1,64)
  check(not Line.buy(w,1,14),"Closed network")
  check(Places.departures(19,0).size()==1,"Old timetable")
  check(Line.buy(w,1,0),"Buy before opening")
  var ticket:=w.passage.duplicate()
  w.corridor=plan
  check(ticket==w.passage and Line.escrow(ticket)==16 and Line.cancel(w,1) and w.captain_credits==64,"Preserve earlier fare")
  check(Places.departures(19,0,plan).size()==2,"Atlas lists both routes")
  check(Line.path_between(1,14).is_empty(),"No cache leak across campaigns")
  check(Line.buy(w,1,14) and Line.escrow(w.passage)==24,"Through fare")
  var path:=[1,15,19,14,19,15,1]
  check(Line.itinerary(w.passage)==path,"Round trip")
  var bad:=w.snapshot();bad.passage.plan="forged"
  check(not w.valid_save(bad),"Bad timetable rejected")
  for step in path.size()-1:
   var line:=Line.route(w.passage)
   w.advance(Line.wait_at(path[step],w.now,line,plan),0)
   var run:=Line.service(w.now,line,plan)
   if line==Line.LINK:
    check(run.arrive-run.leave==Line.PLANS[plan].time and run.riders+1==Line.PLANS[plan].seats,"Correct schedule "+plan)
   check(not Line.board(w,path[step],run.number+1),"Wrong service refused")
   check(Line.board(w,path[step],run.number),"Board "+plan)
   w.advance(run.arrive-w.now-1,0)
   var save:Dictionary=JSON.parse_string(JSON.stringify(w.snapshot()))
   check(w.valid_save(save),"Valid sailing "+plan)
   w.restore(save)
   check(not Line.disembark(w),"No early exit")
   w.advance(1,0)
   check(Line.disembark(w) and w.valid_save(w.snapshot()),"Disembark "+plan)
  check(w.passage.is_empty() and w.captain_credits==40,"Fare charged exactly once")
  w=World.new();w.corridor=plan
  w.jobs.clear()
  w.ports["15"].stock=[10,20,20];w.ports["19"].stock=[0,0,0];w.ports["14"].stock=[5,0,0]
  var priority:int=2 if plan=="research" else 1
  var before:int=w.ports["15"].stock[priority]
  var run:=Line.service(0,Line.LINK,plan)
  w.now=run.leave
  w.transit.load_hold(w,Line.LINK,run)
  var units:int=Line.PLANS[plan].cargo
  check(w.ports["15"].stock[priority]==before-units and w.ports["19"].stock[priority]==0,"Only loaded cargo is in transit "+plan)
  check(w.transit.loads.size()==1 and w.transit.loads[0].good==priority,"Real timetable priority "+plan)
  w.now=run.arrive;w.transit.arrive(w,Line.LINK,run)
  if plan=="research":
   check(w.transit.incoming(14,2)==units and w.ports["19"].stock[2]==0,"Atoll supplies remain sealed at Meridian")
   var connection:=Line.service(w.now+Line.wait_at(19,w.now,Line.IRIS,plan),Line.IRIS,plan)
   w.now=connection.leave;w.transit.load_hold(w,Line.IRIS,connection)
   w.now=connection.arrive;w.transit.arrive(w,Line.IRIS,connection)
   check(w.ports["14"].stock[2]==units,"Research supplies reached the bakery")
  else:check(w.ports["19"].stock[1]==units,"Parts reached the registry")
 if not errors:print("PASS: three services, six legs each, atlas, cargo, escrow, interrupted journey and closed-network cache")
 quit(1 if errors else 0)
