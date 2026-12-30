# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local provenance only. A lot occupies an interval in the real warehouse
## queue. Stock that predates this receipt (including legacy stock, ferry
## cargo and direct sales) is consumed first. No second store or payout.
const Board=preload("contract_board.gd")
const Yard=preload("yard_production.gd")
const R=preload("egregore_regions.gd")
const Hull=preload("fleet.gd")
const Service=preload("passenger_service.gd")
const Line=preload("public_line.gd")
const KEEP:=12
var lots:Dictionary={}

func restore(saved:Array) -> void:
 # Receipt order matters for FIFO and pruning. JSON sorts dictionary keys.
 lots.clear()
 for row:Dictionary in saved.duplicate(true):
  lots[Board.freight_id(row)]=row
  for key in row:
   if key not in ["runs","hull"]:row[key]=int(row[key])
  for run:Dictionary in row.runs:
   for key in run:run[key]=int(run[key])

func received(w,job:Dictionary,carrier:int,hull:String) -> void:
 var site:int=job.dest
 var kind:int=job.good
 if kind==Board.FUEL:return
 var recipe:Dictionary=w.port_service(site)
 if not recipe.get("inputs",{}).has(kind) and w.districts.get(site,{}).get("need",-1)!=kind:return
 var prior:int=w.ports[str(site)].stock[kind]-job.units
 var key:=Board.freight_id(job)
 lots[key]={"source":job.source,"dest":site,"good":kind,"born":job.born,"at":w.now,
  "carrier":carrier,"hull":hull,"units":job.units,"prior":prior,"ahead":prior,"left":job.units,"moved":0,"runs":[]}
 prune(w.CAPTAIN)

func pending(row:Dictionary) -> bool:
 return not row.runs.is_empty() and row.runs.back().done<0

func prune(captain:int) -> void:
 # Keep the first successful contribution in each port after the log rolls.
 var remembered:Dictionary={}
 var settled:Array=[]
 for id in lots:
  var row:Dictionary=lots[id]
  if row.left>0 or pending(row):continue
  if row.carrier==captain and not row.runs.is_empty() and not remembered.has(row.dest):
   remembered[row.dest]=true
  else:settled.append(id)
 for i in range(settled.size()-KEEP):lots.erase(settled[i])

# Call only on an actual withdrawal. Dispatch, upkeep and production are
# distinct uses. A shift can consume several lots and a lot can span shifts.
func draw(site:int,kind:int,amount:int,start:=-1,team:Dictionary={}) -> void:
 if amount<=0:return
 for row:Dictionary in lots.values():
  if row.dest!=site or row.good!=kind or row.left==0:continue
  var used:=clampi(amount-int(row.ahead),0,int(row.left))
  row.ahead=maxi(0,int(row.ahead)-amount)
  if used==0:continue
  row.left-=used
  if start<0:row.moved+=used
  else:row.runs.append({"start":start,"used":used,"done":-1,"made":0}.merged(team))

# Only record an extra team when it actually advanced production. A worker
# may leave before a batch finishes. Capture their trip at the start.
func workforce(w,site:int) -> Dictionary:
 if w.duty.has(str(site)) and not w.districts.has(site):
  var crew:Dictionary=w.duty[str(site)]
  return {"origin":crew.origin,"slot":crew.slot}
 var worker:Dictionary=w.transit.present(site)
 if worker.is_empty() or not worker.paid:return {}
 return {"home":worker.home,"arrival":worker.until-Service.SHIFT}

# One output for the entire shift, even when several carriers supplied it.
# Return a detached view. Opening a report never changes stock or money.
func batch(site:int,started:int) -> Dictionary:
 var result:={}
 for key in lots:
  var row:Dictionary=lots[key]
  if row.dest!=site:continue
  for run:Dictionary in row.runs:
   if run.start!=started:continue
   if result.is_empty():
    result=run.duplicate()
    result.erase("used")
    result.merge({"id":"shift-%d-%d"%[site,started],"dest":site,"inputs":[]})
   result.inputs.append({"lot":key,"source":row.source,"carrier":row.carrier,"hull":row.hull,"good":row.good,"used":run.used})
 return result

func finish(w,site:int,kind:int,made:int) -> void:
 var mine:=false
 for row:Dictionary in lots.values():
  if row.dest!=site or not pending(row):continue
  var run:Dictionary=row.runs.back()
  run.done=w.now;run.made=made
  if row.carrier==w.CAPTAIN:mine=true
 if mine:
  var product:String=w.port_service(site).get("product",w.product_name(site,kind))
  w.report(site,"%s made %d × %s with supplies you delivered."%[R.CONTACTS[site].name,made,product])

func arrival_note(w,job:Dictionary,display:Dictionary={}) -> String:
 var site:int=job.dest
 var recipe:Dictionary=w.port_service(site)
 var message:="Captain delivered %s to %s."%[w.GOODS[job.good],R.CONTACTS[site].name]
 if recipe.is_empty() or not recipe.inputs.has(job.good):return message
 var stock:Array=w.ports[str(site)].stock
 for kind:int in recipe.inputs:
  var gap:int=recipe.inputs[kind]+w.reserved_exports(site,kind)-stock[kind]
  if gap>0:
   display.gap=gap;display.missing=kind
   return message+" Still need %d × %s."%[gap,w.GOODS[kind]]
 display.ready=true
 return message+" Supplies ready for a shift."

static func integer(n:Variant,low:int,high:int) -> bool:
 return (n is float or n is int) and n>=low and n<=high and n==int(n)

static func valid(v:Dictionary,sites:Dictionary,districts:Dictionary,fleet:Dictionary,captain:int,limit:int,capacity:int) -> bool:
 var data:Variant=v.get("supply_lots",[])
 if not data is Array or data.size()>KEEP+sites.size()*(3*capacity+6):return false
 var bounds:Dictionary={}
 var batches:Dictionary={}
 var results:Dictionary={}
 var ids:Dictionary={}
 var last_at:=0
 for row in data:
  if not row is Dictionary or row.size()!=13 or not row.get("runs") is Array:return false
  for field in ["source","dest"]:
   if not integer(row.get(field),0,R.CONTACTS.size()-1) or not sites.has(int(row[field])):return false
  var site:=int(row.dest)
  if site==row.source or R.CONTACTS[site].sector!=R.CONTACTS[int(row.source)].sector:return false
  if not integer(row.get("born"),0,v.now) or not integer(row.get("at"),maxi(last_at,row.born),v.now):return false
  last_at=int(row.at)
  var id:=Board.freight_id(row)
  if ids.has(id):return false
  ids[id]=true
  if not integer(row.get("carrier"),captain,R.CONTACTS.size()-1) or (row.carrier!=captain and not fleet.has(int(row.carrier))):return false
  if row.carrier==captain:
   if not row.get("hull") is String or row.hull not in Hull.MODELS:return false
  elif row.get("hull")!="" or R.CONTACTS[int(row.carrier)].sector!=R.CONTACTS[site].sector:return false
  if not integer(row.get("good"),0,2) or not integer(row.get("units"),1,limit) or row.runs.size()>row.units:return false
  var kind:=int(row.good)
  var port:Dictionary=v.ports[str(site)]
  var recipe:=Yard.recipe_at(R.CONTACTS[site])
  var district:Dictionary=districts.get(site,{})
  if not recipe.get("inputs",{}).has(kind) and district.get("need",-1)!=kind:return false
  if not integer(row.get("prior"),0,capacity-row.units) or not integer(row.get("ahead"),0,row.prior):return false
  if not integer(row.get("left"),0,row.units) or not integer(row.get("moved"),0,row.units-row.left):return false
  if row.left<row.units and row.ahead!=0:return false
  if row.left>0:
   var key:=Vector2i(site,kind)
   if row.ahead<bounds.get(key,0) or row.ahead+row.left>port.stock[kind]:return false
   bounds[key]=row.ahead+row.left
  var used:=int(row.left+row.moved)
  var earliest:=int(row.at)
  for run in row.runs:
   if not run is Dictionary or run.size() not in [4,6] or not integer(run.get("start"),earliest,v.now) or int(run.start)%30!=0:return false
   if not integer(run.get("used"),1,row.units) or not integer(run.get("done"),-1,v.now) or not integer(run.get("made"),0,capacity):return false
   if run.size()==6:
    if run.has("origin"):
     if not integer(run.origin,0,R.CONTACTS.size()-1) or not integer(run.get("slot"),0,int(run.start)/Service.SHIFT):return false
     if recipe.is_empty() or Service.departure(run.origin,int(run.slot)*Service.SHIFT).get("dest")!=site:return false
    else:
     if not integer(run.get("home"),0,R.CONTACTS.size()-1) or not integer(run.get("arrival"),0,run.start):return false
     if int(run.home) not in Line.PORTS or site not in Line.PORTS:return false
     if not preload("transit_exchange.gd").work_route(int(run.home),site,v.get("corridor",""),districts) or run.start>=run.arrival+Service.SHIFT:return false
   var shift:=Vector2i(site,int(run.start))
   var result:Dictionary=run.duplicate()
   result.erase("used")
   if results.has(shift) and results[shift]!=result:return false
   results[shift]=result
   var batch:=Vector3i(site,kind,int(run.start))
   batches[batch]=batches.get(batch,0)+int(run.used)
   if recipe.is_empty():
    if run.done!=run.start or run.made<1 or run.made>district.units+1 or batches[batch]>preload("island_confederation.gd").shift_cost(district):return false
   else:
    if batches[batch]>recipe.inputs[kind]:return false
    var completed:=int(port.batch_due if run.done==-1 else run.done)
    if completed-int(run.start) not in [recipe.cycle,maxi(30,recipe.cycle-30)]:return false
    if run.made!=(0 if run.done==-1 else recipe["yield"]):return false
   used+=int(run.used)
   earliest=int(v.now)+1 if run.done==-1 else int(run.done)+int(run.done==run.start)
  if used!=row.units:return false
 return true
