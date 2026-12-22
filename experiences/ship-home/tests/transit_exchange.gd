# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const W=preload("res://scripts/region_director.gd")
const Line=preload("res://scripts/public_line.gd")
var errors:=0

func check(ok:bool,why:String) -> void:
 if not ok:errors+=1;push_error(why)

func cross_check() -> void:
 var w=W.new();w.corridor="local"
 w.advance(100,0)
 var ticket:=w.snapshot()
 var corrupt:=ticket.duplicate(true)
 corrupt.transit.workers[0].paid=1
 check(not W.valid_save(corrupt),"No early pay")
 corrupt=ticket.duplicate(true)
 corrupt.transit.loads.append(corrupt.transit.loads[0].duplicate())
 check(not W.valid_save(corrupt),"Reject duplicate cargo")
 corrupt=ticket.duplicate(true);corrupt.transit.loads[0].units=999
 check(not W.valid_save(corrupt),"Reject impossible cargo volume")
 corrupt=ticket.duplicate(true);corrupt.transit.workers[0].leg=9
 check(not W.valid_save(corrupt),"Reject worker on wrong boat")
 var older:=W.new().snapshot();older.erase("transit")
 check(W.valid_save(older),"Earlier campaign")
 var twin=W.new()
 twin.restore(JSON.parse_string(JSON.stringify(ticket)))
 for clock in [140,280,330,450,615,783,1061,1210,1460,2400]:
  for sim in [w,twin]:sim.advance(clock-sim.now,0)
  var save:Dictionary=JSON.parse_string(JSON.stringify(twin.snapshot()))
  check(W.valid_save(save),"Validate transfer at %d"%clock)
  twin.restore(save)
  check(twin.transit.snapshot()==w.transit.snapshot() and twin.ports==w.ports,"Reload cannot affect inventory, pay or manifests at %d"%clock)
 var ready:Dictionary=twin.transit.snapshot()
 check(not ready.is_empty(),"Active manifest")
 twin.restore(older)
 check(twin.transit.snapshot().is_empty(),"No carryover between campaigns")

func economics() -> void:
 var w=W.new()
 w.corridor="local";w.jobs.clear()
 var town:Dictionary=w.life.town(1)
 var port:Dictionary=w.ports["19"]
 var t=w.transit
 t.workers.append({"home":1,"dest":19,"site":19,"leg":-1,"until":600,"ready":0,"paid":0})
 port.stock=[0,5,0];w.now=60
 var buyer:int=port.credits
 var seller:int=w.ports["1"].credits
 var before:int=town.comfort
 w.life.shift(w,19,w.districts[19],port.stock,5)
 check(port.stock[1]==5 and port.credits==buyer and town.comfort==before,"No work on protected inputs")
 w.now=120;w.life.shift(w,19,w.districts[19],port.stock,0)
 check(port.stock[2]==1+w.districts[19].units+1 and port.stock[1]==3,"Paid supplied shift adds one unit")
 w.now=180;w.life.shift(w,19,w.districts[19],port.stock,0)
 check(port.credits==buyer-t.WAGE and w.ports["1"].credits==seller+t.WAGE and town.comfort>before and t.stats(19).shifts==1,"One payment to the worker's town")
 port.stock=[1,5,w.MAX_STOCK];w.now=240
 w.life.shift(w,19,w.districts[19],port.stock,0)
 check(port.stock[1]==5,"No industrial input wasted on full stores")
 w.now=360;w.life.shift(w,19,w.districts[19],port.stock,0)
 check(port.stock[1]==4,"Resident upkeep continues")
 # Do not spend the funds for an open freight order on the ferry.
 w.jobs["19"]={"source":0,"dest":19,"units":3,"good":1,"phase":"open","goods_value":18,"fee":12}
 port.stock[1]=0;port.credits=30
 w.ports["15"].stock=[0,19,0]
 var run:=Line.service(0,Line.LINK,"local")
 w.now=run.leave
 t.load_hold(w,Line.LINK,run)
 check(t.loads.is_empty(),"Ordinary charter fully funded")
 port.credits=500
 t.load_hold(w,Line.LINK,run)
 check(t.incoming(19,1)==1 and w.supply_gap(19,1)==8,"Deduct both deliveries from the shortfall")
 w.ports["15"].stock[1]=0;w.now=run.arrive
 t.arrive(w,Line.LINK,run)
 check(port.stock[1]==1 and t.incoming(19,1)==0,"Deliver the original cargo even when source is empty")
 t.arrive(w,Line.LINK,run)
 check(port.stock[1]==1,"No second receipt")
 var late=W.new();late.advance(60,0);late.corridor="local";late.advance(90,0)
 check(late.transit.totals.is_empty(),"Publishing in flight cannot conjure cargo")

func compare() -> void:
 var baseline:=0
 for plan in ["","local","research","mail"]:
  var w=W.new();w.corridor=plan
  for minute in 60:
   w.advance(60,0)
   check(W.valid_save(w.snapshot()),"Conserved credit and valid cargo at %s %d"%[plan,minute+1])
  var totals:Dictionary=w.transit.totals
  var jobs:=0;var home:=0;var boxes:=0
  for site:Dictionary in totals.values():
   jobs+=int(site.shifts);home+=int(site.homecomings);boxes+=int(site.crates)
  var batches:int=w.ports["15"].batches
  if plan=="":
   baseline=batches
   check(totals.is_empty(),"Closed network")
  else:
   check(jobs>0 and home>0 and boxes>0 and batches>baseline,"Useful work and return trips "+plan)
  print("HOUR ",plan if plan!="" else "closed"," shifts ",jobs," returns ",home," crates ",boxes," registry ",totals.get("19",{}).get("crates",0)," lab ",batches," yard ",w.ports["0"].batches," comfort ",[1,19,14].map(func(id):return w.life.town(id).comfort))

func _initialize() -> void:
 cross_check()
 economics()
 compare()
 if not errors:print("PASS: workers, wages, protected freight, legacy saves, repeated transfer reloads, hour comparison")
 quit(1 if errors else 0)
