# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Slow regression. All four schedules, with NPCs alone and with a scripted
## hauler. The 120 s delay exercises real reservations, not flight physics.
const World=preload("res://scripts/region_director.gd")
const HUB:=19
const DOCK:="19"

func simulate(w,viewer:int,hour:int,assisted:bool) -> void:
 var end:=hour*3600
 if not assisted:
  w.advance(end-w.now,viewer)
  return
 while w.now<end:
  var job:Dictionary=w.jobs.get(DOCK,{})
  if job.get("owner")==w.CAPTAIN:
   if w.now%120==0:w.unload_freight(DOCK,HUB)
  elif job.get("phase")=="open" and job.good==1 and w.now%120==0:
   w.load_freight(DOCK,job.source)
  w.advance(30,viewer)

func _initialize() -> void:
 for assisted in [false,true]:
  for plan in ["","local","research","mail"]:
   var a:=World.new()
   var b:=World.new()
   a.corridor=plan;b.corridor=plan
   for hour:int in [1,6,12,24]:
    simulate(a,0,hour,assisted)
    simulate(b,2,hour,assisted)
    var data:=a.snapshot()
    var snapshot:=JSON.stringify(data)
    if snapshot!=JSON.stringify(b.snapshot()) or not World.valid_save(JSON.parse_string(snapshot)):
     push_error("Invalid or observer-dependent state at %s h, plan '%s', assisted %s"%[hour,plan,assisted])
     quit(1);return
    var p:Dictionary=a.ports[DOCK]
    var runs:=0
    var pending:=0
    var low:=100000
    var ports:=0
    var carriers:=0
    var reserved:=0
    for job in a.jobs.values():
     pending+=int(job.phase=="open")
     reserved+=a.purchase_total(job)
    for port in a.ports.values():
     low=mini(low,port.credits);ports+=port.credits
    for ship in a.ships.values():
     runs+=ship.runs;carriers+=ship.credits
    if ports+carriers+a.captain_credits!=a.PORTS.size()*a.STATION_FLOAT:
     push_error("Unexpected credit flow");quit(1);return
    if hour==24 and (low<=0 or pending<1 or p.credits<100 or carriers>ports/10):
     push_error("Service charges and funded purchases no longer sustain freight");quit(1);return
    print("BALANCE ",[plan,assisted,hour,a.life.town(HUB).comfort,p.stock[1],p.credits,pending,low,runs,a.captain_credits,snapshot.length(),ports,carriers,reserved])
   if assisted and a.captain_credits==0:
    push_error("Hauler was never paid");quit(1);return
 print("PASS identical snapshots at 32 checkpoints across four schedules and two delivery policies")
 quit()
