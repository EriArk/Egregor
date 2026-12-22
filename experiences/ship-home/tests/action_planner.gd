# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Search:=preload("res://scripts/action_planner.gd")
const Camp:=preload("res://scripts/field_camp.gd")
const Director:=preload("res://scripts/region_director.gd")
const Line:=preload("res://scripts/public_line.gd")
var failed:=false

func check(ok:bool,message:String) -> void:
 if not ok:
  failed=true
  push_error(message)

func _initialize() -> void:
 # Donor cases: cheap detour, combined goal, already satisfied and unreachable.
 var ops:=[Search.travel(0,2,12,"fly"),Search.travel(0,1,1,"fly"),Search.travel(1,2,1,"fly"),
  Search.work(1,0,1,["refuel"]),Search.work(2,0,2,["deliver"])]
 var trip:=Search.plan(Vector2i.ZERO,2,3,ops)
 check(trip.get("actions")==[["fly",1],["refuel"],["fly",2],["deliver"]],"Plan both obligations in one route")
 check(Search.plan(Vector2i.ZERO,2,0,ops).get("cost")==2.0,"Pick the cheaper route")
 check(Search.plan(Vector2i(2,3),2,3,ops).get("actions")==[],"Skip satisfied goal")
 check(Search.plan(Vector2i.ZERO,2,4,ops).is_empty(),"No operator may grant a missing fact")
 check(Line.path_between(0,1)==[0,15,1] and Line.path_between(1,0)==[1,15,0],"Published lines connect via real interchange")
 var route:=Camp.survey_plan(Camp.SITES[1],3,0)
 var scans:Array=[]
 for step:Array in route:
  if step[0]=="scan":scans.append(step[1])
 check(scans==[1,0] and route.back()[0]=="pack","Compose nearest scan and a sealed case")
 var resumed:=Camp.survey_plan(Camp.SITES[0],3,1)
 scans.clear()
 for step:Array in resumed:
  if step[0]=="scan":scans.append(step[1])
 check(scans==[1],"Plan only missing evidence after restore")
 var world:=Director.new()
 world.jobs.clear()
 for site:int in world.PORTS:
  world.ports[str(site)].stock[2]=0
 world.ports["1"].stock[2]=16
 world.ports["9"].stock[2]=13
 var job:=world.freight_offer(0,2,4)
 check(job.get("surplus")==true and job.get("source")==1 and job.get("units")==4,"Use largest actual local surplus")
 if not job.is_empty():
  world.jobs["0"]=job
  check(world.exportable(1,2)==2,"Outstanding pickup has a unique claim")
  var snapshot:Dictionary=JSON.parse_string(JSON.stringify(world.snapshot()))
  check(Director.valid_save(snapshot),"Surplus shipment survives JSON save")
  world.restore(snapshot)
  check(world.load_freight("0",1) and world.unload_freight("0",0),"Deliver surplus via normal cargo executor")
  check(not world.unload_freight("0",0) and world.ports["0"].stock[2]==4,"Credit and stock settle once")
 world.ports["15"].stock[2]=1
 check(world.freight_offer(0,2,4).get("source")==15,"Keep available specialist suppliers")
 var factory:={"stock":[2,0,2],"batches":0,"batch_due":0}
 world.Yard.tick(factory,30,32,world.Yard.SHIPYARD,false,{2:1})
 check(factory.batch_due==0 and factory.stock==[2,0,2],"Factory cannot consume outbound freight")
 if not failed:print("PASS: costed compound goals, public crossings, live survey and regional market backup supply")
 quit(1 if failed else 0)
