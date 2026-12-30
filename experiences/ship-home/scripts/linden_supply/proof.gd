# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One private letter per campaign. Observe the existing ferry, warehouse
## and FIFO receipts. No stock, timers, claims or account data live here.
const Line=preload("../public_line.gd")
const Office=preload("../transit_office.gd")
const Trace=preload("../supply_trace.gd")
const League=preload("../island_confederation.gd")
const R=Trace.R
const HUB:=19
const ATOLL:=14
const PARTS:=1
const ARCHIVES:=2

static func order(w)->Dictionary:
 var job:Dictionary=w.jobs.get(str(HUB),{})
 if job.get("dest")!=HUB or job.get("good")!=PARTS or job.has("lines") or job.has("manifest"):return {}
 return job

static func free_parts(w)->int:
 return w.ports[str(HUB)].stock[PARTS]-w.reserved_exports(HUB,PARTS)

static func cost(w)->int:
 return League.shift_cost(w.districts[HUB])

static func credit(book)->String:
 if book.count("works")>0:
  for key:String in Office.JOBS:
   if book.marks.get("linden/"+key)==0:return key
 return ""

# A published timetable does not prove a departure. Watch the actual
# direct consignment on Iris, never through cargo waiting on the quay.
static func departure(w)->Dictionary:
 if w.corridor not in Line.PLANS:return {}
 var run:=Line.service(w.now,Line.IRIS,w.corridor)
 if run.docked or run.origin!=HUB or run.dest!=ATOLL:return {}
 for row:Dictionary in w.transit.loads:
  if row.home!=HUB or row.dest!=ATOLL or row.good!=ARCHIVES or row.ready!=run.leave:continue
  if row.units>0 and w.Exchange.aboard(row,Line.IRIS,run,w.corridor):
   return {"sent":run.leave,"crates":row.units,"plan":w.corridor}
 return {}

# Called after posting bids. The two deltas span only DistrictLife.shift,
# before relief convoys. Maintenance, a full output shelf and deliveries
# on their own are not productive shifts.
static func observe(w,used:int,made:int)->void:
 var note:Dictionary=w.linden_supply
 if note.has("posted"):
  if not note.has("shift") and w.now>note.posted and made>0 and used==cost(w):
   note.shift=receipt(w,note.posted,made)
  return
 if w.corridor not in Line.PLANS:
  note.clear()
  return
 var trip:=departure(w)
 if not trip.is_empty():note.merge(trip,true)
 if note.is_empty():return
 if note.plan!=w.corridor or w.now-note.sent>Trace.Service.SHIFT:
  note.clear()
  return
 if made<=0 or free_parts(w)>=cost(w):return
 var job:=order(w)
 if job.is_empty():return
 note.merge({"posted":w.now,"source":job.source,"born":job.born,"units":job.units,
  "used":used,"made":made,"credit":credit(w.record)})

# Freeze the first subsequent shift with a full kit, even when all its
# inputs were unlabelled. A later carrier cannot take credit for that shift.
static func receipt(w,posted:int,made:int)->Dictionary:
 var result:={"at":w.now,"made":made,"inputs":[]}
 var batch:Dictionary=w.supply.batch(HUB,w.now)
 if batch.get("done")!=w.now or batch.get("made")!=made:return result
 for item:Dictionary in batch.inputs:
  var lot:Dictionary=w.supply.lots[item.lot]
  if lot.good!=PARTS or lot.at<posted or item.used<=0:continue
  if lot.carrier==w.CAPTAIN and w.record.marks.get("lot/"+str(HUB),-1)<lot.born:continue
  result.inputs.append({"source":lot.source,"born":lot.born,"carrier":lot.carrier,
   "at":lot.at,"units":lot.units,"used":item.used})
 return result

static func supplier(site:Variant,ports:Dictionary)->bool:
 if not Trace.integer(site,0,R.CONTACTS.size()-1) or not ports.has(int(site)):return false
 return site!=HUB and R.CONTACTS[int(site)].sector==R.CONTACTS[HUB].sector

# Surviving lots must still corroborate the archived input. Trace.prune
# legitimately retires older completed lots, so keep a bounded excerpt.
static func agrees(v:Dictionary,item:Dictionary,shift:Dictionary)->bool:
 for lot:Dictionary in v.get("supply_lots",[]):
  if lot.dest!=HUB or lot.born!=item.born or lot.source!=item.source:continue
  if lot.good!=PARTS or lot.at!=item.at or lot.units!=item.units or lot.carrier!=item.carrier:return false
  for run:Dictionary in lot.runs:
   if run.start==shift.at:return run.done==shift.at and run.made==shift.made and run.used==item.used
  return false
 return true

# After Record.valid and SupplyTrace.valid. All values are identifiers or
# integers, never translated prose. The plan at posting can later change.
static func valid(v:Dictionary,ports:Dictionary,d:Dictionary,fleet:Dictionary,captain:int,limit:int)->bool:
 var note:Variant=v.get("linden_supply",{})
 if not note is Dictionary:return false
 if note.is_empty():return true
 if not note.get("plan") is String or note.plan not in Line.PLANS:return false
 if not Trace.integer(note.get("sent"),0,v.now) or not Trace.integer(note.get("crates"),1,preload("../transit_exchange.gd").capacity(Line.IRIS,note.plan)):return false
 var run:=Line.service(int(note.sent),Line.IRIS,note.plan)
 if run.origin!=HUB or run.dest!=ATOLL or run.leave!=note.sent:return false
 if not note.has("posted"):return note.size()==3
 if note.size()!=10+int(note.has("shift")) or not Trace.integer(note.posted,note.sent,mini(v.now,note.sent+Trace.Service.SHIFT)):return false
 if int(note.posted)%int(d.period)!=0 or not supplier(note.get("source"),ports):return false
 if not Trace.integer(note.get("born"),0,note.posted) or not Trace.integer(note.get("units"),1,limit):return false
 var need:=League.shift_cost(d)
 if not Trace.integer(note.get("made"),1,d.units+1) or not Trace.integer(note.get("used"),0,need):return false
 if note.used!=need and (note.used!=0 or note.made!=1):return false
 var book:Dictionary=v.get("record",{})
 var marks:Dictionary=book.get("marks",{})
 if not note.get("credit") is String:return false
 if note.credit!="":
  if note.credit not in Office.JOBS or marks.get("linden/"+note.credit)!=0:return false
  if book.get("totals",{}).get("works",{}).get("count",0)<1:return false
 if not note.has("shift"):return true
 var shift:Variant=note.shift
 if not shift is Dictionary or shift.size()!=3 or not Trace.integer(shift.get("at"),note.posted+1,v.now):return false
 if int(shift.at)%int(d.period)!=0 or not Trace.integer(shift.get("made"),1,d.units+1):return false
 if not shift.get("inputs") is Array or shift.inputs.size()>need:return false
 var seen:={}
 var total:=0
 for item in shift.inputs:
  if not item is Dictionary or item.size()!=6 or not supplier(item.get("source"),ports):return false
  if not Trace.integer(item.get("at"),note.posted,shift.at) or not Trace.integer(item.get("born"),0,item.at):return false
  if not Trace.integer(item.get("units"),1,limit) or not Trace.integer(item.get("used"),1,item.units):return false
  if not Trace.integer(item.get("carrier"),captain,R.CONTACTS.size()-1):return false
  var who:=int(item.carrier)
  if who==captain:
   if marks.get("lot/"+str(HUB),-1)<item.born:return false
  elif not fleet.has(who) or R.CONTACTS[who].sector!=R.CONTACTS[HUB].sector:return false
  var key:=Vector2i(item.source,item.born)
  if seen.has(key) or not agrees(v,item,shift):return false
  seen[key]=true
  total+=int(item.used)
 if total>need:return false
 # Also check the other direction. An unlabelled part is allowed, but
 # a surviving receipt must never silently disappear from the excerpt.
 for lot:Dictionary in v.get("supply_lots",[]):
  if lot.dest!=HUB or lot.good!=PARTS or lot.at<note.posted or lot.at>shift.at:continue
  if lot.carrier==captain and marks.get("lot/"+str(HUB),-1)<lot.born:continue
  if seen.has(Vector2i(lot.source,lot.born)):continue
  for debit:Dictionary in lot.runs:
   if debit.start==shift.at and debit.done==shift.at and debit.used>0:return false
 return true

static func restore(saved:Dictionary)->Dictionary:
 var note:=saved.duplicate(true)
 for key in note:
  if key not in ["plan","credit","shift"]:note[key]=int(note[key])
 if note.has("shift"):
  note.shift.at=int(note.shift.at)
  note.shift.made=int(note.shift.made)
  for item:Dictionary in note.shift.inputs:
   for key in item:item[key]=int(item[key])
 return note
