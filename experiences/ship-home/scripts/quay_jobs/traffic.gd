# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the local director only. A buyer's waiting record is not a pickup
## order, and a claimed pallet is still on the quay until collect succeeds.

static func carrier(w,job:Dictionary)->Dictionary:
 var id:int=job.owner
 var dest:int=job.dest
 var loaded:bool=job.phase=="aboard"
 if id<0 or job.phase not in ["claimed","aboard"]:return {}
 var s:Dictionary=w.ships.get(str(id),{})
 var code:=""
 if s.is_empty():
  var tender:Dictionary=w.tenders.get(str(id),{})
  if not loaded or tender.get("phase")!="supply" or tender.get("to")!=dest:return {}
  code="in_transit"
 else:
  if s.job!=str(dest):return {}
  var stop:int=dest if loaded else job.source
  match s.phase:
   "flight":
    if s.to!=stop:return {}
    code="in_transit" if loaded else "pickup"
   "queue","service":
    if s.site!=stop:return {}
    if s.phase=="queue":code="arrival_queue" if loaded else "pickup_queue"
    else:code="unloading" if loaded else "loading"
   "distress":code="distress"
   _:return {}
 return {"code":code,"ship":id,"dest":dest,"lot_id":w.Board.freight_id(job)}

# A nearby buyer may be waiting for this port's product, without having
# posted a lot. Never infer a departure time or assign that buyer to us.
static func demand(w,site:int)->Dictionary:
 var good:int=w.PORTS[site][0]
 var nearest:=INF
 var found:Dictionary={}
 for dest:int in w.PORTS:
  if dest==site or w.jobs.has(str(dest)) or w.R.CONTACTS[dest].sector!=w.R.CONTACTS[site].sector:continue
  var wait:Dictionary=w.ports[str(dest)].get("freight_wait",{})
  var code:=""
  if wait.get("good")==good or (wait.get("good")==w.Board.FUEL and w.fuel_platform(dest)==site):
   code={"budget":"unfunded","supply":"gathering","storage":"storage","busy":"busy",
    "fuel":"fleet_fuel","margin":"margin"}.get(wait.reason,"")
  else:
   # supply_gap measures a buffer even for goods the port never orders.
   # Match the inputs used by post_jobs before attributing demand.
   var recipe:Dictionary=w.port_service(dest)
   var needs:bool=recipe.inputs.has(good) if not recipe.is_empty() else w.PORTS[dest][1]==good
   if not needs or w.supply_gap(dest,good)<=0:continue
   if w.available_credits(dest,true)<=0:code="unfunded"
   elif w.exportable(site,good)<=0:code="gathering"
  if code=="":continue
  var distance:float=w.distance_between(site,dest)
  if distance<nearest:
   nearest=distance
   found={"code":code,"dest":dest}
 return found
