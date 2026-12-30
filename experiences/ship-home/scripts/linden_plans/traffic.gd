# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the same passenger, holds and warehouse as the moving launches.
## The next departure is a timetable, never a promise of a seat or a sale.
const Line=preload("../public_line.gd")
const L=preload("../game_language.gd")
const Exchange=preload("../transit_exchange.gd")
const Life=preload("../district_life.gd")
const Slip=preload("../linden_supply/desk.gd")
const SHORT:={0:"Lantern",1:"Orchard",15:"Biostation",19:"Meridian",14:"Atoll",Line.Channel.HOME:"Threshold"}
const PACKS:=["Food × %d","Parts × %d","Samples × %d","Fuel cans × %d"]
const PARTS:=1

static func t(key:String)->String:
 return L.t(key,"linden-traffic")

static func clock(seconds:int)->String:
 return "%02d:%02d"%[seconds/60,seconds%60]

static func goods(item:Dictionary)->String:
 if item.has("lines"):return t("Bakery crates × %d")%item.units
 return t(PACKS[item.good])%item.units

# People board when the doors open. Through cargo may still connect
# during the dwell, as late as the moment of loading. No time is advanced.
static func connection(w,row:Dictionary)->Dictionary:
 var route:=Exchange.next_line(row,w.corridor)
 var aboard:bool=row.leg>=0
 var cargo:=row.has("good")
 var run:=Line.service(w.now,route,w.corridor)
 if not aboard:
  var first:int=maxi(row.ready,w.now+1)
  var event:int=run.leave-(0 if cargo else Line.DWELL)
  if run.origin!=row.site:event+=Line.period(route,w.corridor)
  while event<first:event+=2*Line.period(route,w.corridor)
  run=Line.service(event,route,w.corridor)
 return {"aboard":aboard,"line":route,"from":run.origin,"to":run.dest,
  "leave":run.leave,"arrive":run.arrive,"leg":run.number}

static func location(w,row:Dictionary,compact:=false)->String:
 var leg:=connection(w,row)
 var link:String=Line.NAMES[leg.line]
 if leg.aboard:
  var target:=String(SHORT[leg.to])
  return link+" → "+target+("" if compact else "  ·  "+clock(leg.arrive-w.now))
 var place:=String(SHORT[leg.from])
 return place+" → "+link+("" if compact else "  ·  "+clock(leg.leave-w.now))

static func worker(w,site:int)->Array:
 var row:Dictionary=w.transit.assigned(site)
 if row.is_empty():return [t("No visiting worker")]
 var label:=L.t(Exchange.role(w,site),"aboard-talk")
 var wage:=t("Paid %d cr")%Exchange.WAGE if row.paid else t("No pay yet")
 if row.until>0:
  return [label+"  ·  "+t("on duty %s")%clock(row.until-w.now),
   w.R.CONTACTS[row.home].name+"  ·  "+wage]
 var bound:=t("Homeward") if row.until<0 else t("To work")
 if row.until<0:bound+="  ·  "+(wage if row.paid else t("No pay"))
 elif row.leg==-1:bound=t("Changing ferries")
 return [label+"  ·  "+bound,location(w,row)]

static func inventory(w,site:int)->String:
 var d:Dictionary=w.districts[site]
 var port:Dictionary=w.ports[str(site)]
 var free:int=port.stock[d.need]-w.reserved_exports(site,d.need)
 var need:int=w.League.shift_cost(d)
 var type_name:=L.t(["Food","Parts","Samples"][d.need],["station","stalls-paper","city-freight"][d.need])
 var quantity:=t("%s · %d free · %d per shift")%[type_name,free,need]
 if Life.awaiting_collection(d,port.stock,port.stock[d.output]+w.stock_room(site,d.output)):
  # Output waits at the quay. One spare in an idle maintenance
  # interval is not a missing production kit.
  return t("Awaiting pickup · %s · %d free")%[type_name,free]
 return quantity

static func order(w,job:Dictionary)->Array:
 if job.is_empty():return []
 var phase:=String(job.phase)
 var state:=t("Order open") if phase=="open" else t("Pickup booked") if phase=="claimed" else Slip.t("On board")
 if phase!="open" and w.ships.get(str(job.owner),{}).get("phase")=="distress":
  state=Slip.t("Distress call")
 var label:=state+"  ·  "+goods(job)
 var detail:=t("Pickup · %s")%w.R.CONTACTS[job.source].name
 if phase!="open":detail=t("Carrier · %s")%Slip.carrier(w,job.owner)
 return [label,detail]

static func read(w,site:int)->Dictionary:
 var key:=str(site)
 var totals:Dictionary=w.transit.totals.get(key,{})
 var port:Dictionary=w.ports[key]
 var head:=L.t(Exchange.job(w,site),"aboard-talk")
 var groups:=[["user",worker(w,site)]]
 var third:Array
 var incoming:=[]
 for lot:Dictionary in w.transit.loads:
  if lot.dest!=site:continue
  incoming.append(goods(lot)+"  ·  "+location(w,lot,true))
 if incoming.is_empty():incoming.append(t("No crates on a ferry"))
 groups.append(["ship",incoming])
 if w.districts.has(site):
  var town:Dictionary=w.life.read_town(site)
  head+="  ·  "+t("Habitat %d%%")%town.habitat
  third=["friends",str(town.comfort)+"%",t("Wellbeing")]
  groups.append(["work",[inventory(w,site)]])
 else:
  third=["work",port.batches,t("Batches")]
  groups.append(["work",[t("Faster batches · %d")%totals.get("batches",0)]])
 var job:=order(w,w.jobs.get(key,{}))
 if not job.is_empty():groups.append(["cargo",job])
 var all:=PackedStringArray()
 for group in groups:all.append_array(PackedStringArray(group[1]))
 return {"head":head,"groups":groups,"text":"\n".join(all),
  "counters":[["user",totals.get("shifts",0),t("Paid shifts")],["cargo",totals.get("crates",0),t("Delivered")],third]}
