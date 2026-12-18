# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the same orders, passengers and receipts as the station desks.
## Each step carries its own proof. Players can repair modules in any order.
const R=preload("egregore_regions.gd")
const Orders=preload("drift_orders.gd")
const Through=preload("orchard_passage.gd")
const Council=preload("transit_office.gd")

static func place(site:int)->String:
 return R.CONTACTS[site].name if site>=0 else ""

static func entry(key:String,title:String,art:String,goal:int,pay:int,tip:String,steps:Array,can_drop:="",locked:="")->Dictionary:
 return {"key":key,"title":title,"art":art,"goal":goal,"pay":pay,"tip":tip,"steps":steps,"drop":can_drop,"locked":locked}

static func orbital(h,book)->Dictionary:
 var job:Dictionary=book.job
 var work:String=place(job.target)
 var done:bool=book.ready()
 var a=h.flight.avionics
 var near:bool=a.sector==R.CONTACTS[job.target].sector and a.range_to(job.target)<8.
 var steps:=[["Reach "+work,near or book.done!=0]]
 var tip:="Fly to "+work
 var action:String={"power":"Repair ","rescue":"Open ","recorder":"Copy ","assay":"Collect "}[job.family]
 for i in job.steps.size():
  var item:Dictionary=job.steps[i]
  var where:String=item.get("room","Seam %d"%(i+1))
  steps.append([action+str(item.label).to_lower()+"  ·  "+where,not book.pending(i)])
 steps.append(["Dock at "+place(job.port),false])
 if done:
  tip="Reel in and return to "+place(job.port) if h.eva.active else "Dock at "+place(job.port)+" for payment"
 elif near or book.done!=0:
  tip="Stations → Spacewalk" if near else "Return to "+work
  if h.eva.active:tip=Orders.TYPES[job.family][2]
 var art:String={"power":"welding","rescue":"boarding","recorder":"receiver","assay":"materials"}[job.family]
 var locked:="Finish field work and return to the issuer." if book.done!=0 else ""
 var row:=entry(job.id,job.title,art,book.destination(),job.fee,tip,steps,"orbital" if book.done==0 else "",locked)
 row.plan=job;return row

static func later(h)->Array:
 var w=h.flight.avionics.world
 var list:=[]
 for packet in w.calls.inbox(w):
  var job:Dictionary=packet.plan
  var preview:=Orders.new()
  preview.job=job
  var row:=orbital(h,preview)
  row.steps[0][1]=false
  row.tip=job.message
  row.drop=""
  row.locked=R.NAMES[packet.region]+"   ·   EVA suit"
  if job.family=="power":row.locked+=" + repair tool"
  if job.seats:row.locked+="   ·   %d seats"%job.seats
  list.append(row)
 return list

static func freight(h,lot:Dictionary)->Dictionary:
 var onboard:bool=lot.stage==2
 var goal:int=h.computer.freight.destination(lot)
 var action:="Unload" if onboard else "Load"
 var steps:=[["Reserve the shipment",true],["Load at "+place(lot.source),onboard],["Unload at "+place(lot.dest),false]]
 var lock:="Unload the pallet at the receiving port." if onboard else "Release through the carrier network." if lot.shared else ""
 var key:="carrier/%s/%d"%[lot.id,lot.attempt] if lot.shared else "cargo/"+str(lot.id)
 var item:=entry(key,"%d × %s"%[lot.units,lot.cargo],"yard",goal,lot.fee,
  action+" freight at "+place(goal),steps,"cargo" if lock=="" else "",lock)
 item.lot=lot.id;item.origin=place(lot.source);item.endpoint=place(lot.dest)
 return item

static func active(h)->Array:
 var w=h.flight.avionics.world
 var list:=[]
 if not w.orbital.job.is_empty():list.append(orbital(h,w.orbital))
 var survey=w.survey
 if survey.active>=0:
  var site:int=survey.active
  var brief:Array=survey.BRIEFS[site]
  var ready:bool=survey.ready()
  list.append(entry("chart/"+str(site),brief[1],"atoll",brief[0] if ready else site,w.CHART_FEE,
   "File the chart at "+place(brief[0]) if ready else "Fly 28–85 m above "+place(site),
   [["Accept the survey",true],["Fly parallel passes with sensors on",ready],
    ["File at "+place(brief[0]),false]],"survey"))
 var lot:Dictionary=h.computer.freight.manifest()
 if not lot.is_empty() and lot.stage in [1,2]:list.append(freight(h,lot))
 for id in w.guest_parties:
  var party:Dictionary=w.guest_parties[id]
  if not party.has("ticket"):continue
  var ticket:Dictionary=party.ticket
  var at:=place(ticket.dest)
  var left:int=ceili((ticket.due-w.now)/60.)
  var timing:="%d min left"%left if left>0 else "Due now" if left==0 else "Overdue"
  list.append(entry("party/"+id,party.title,"cabin",ticket.dest,ticket.get("fare",0),"Dock at "+at+"  ·  "+timing,
   [["Welcome %d passengers"%party.seats,true],["Bring the group to "+at,false]],"","Passengers must disembark safely."))
 var e:Dictionary=w.expedition
 if not e.is_empty() and e.phase!="done":
  var phase:int=["ready","out","field","packed","back","lab"].find(e.phase)
  var aboard:bool=e.carrier=="private"
  var site:int=w.Trip.LAB if phase in [0,4,5] else w.Trip.ISLAND
  var hint:String=["Board Reed at the lab","Meet the team at Echo Orchard","Collect "+w.Trip.brief(e.need & ~int(e.samples)),
   "Collect the team at camp" if aboard else "Board Reed at Echo Orchard","Return to Lantern Biostation","File the case at the lab"][phase]
  if phase==2 and e.need==e.samples:hint="Seal the case at the field camp"
  var steps:=[["Meet the team on Echo Orchard",phase>=2]]
  for i in w.Trip.KEYS.size():
   if int(e.need)&(1<<i):steps.append([w.Trip.LABELS[i],bool(int(e.samples)&(1<<i))])
  steps.append(["Seal the sample case",phase>=3]);steps.append(["File with the biostation",false])
  list.append(entry("case/"+str(e.slot),w.Trip.TITLE,"orchard",site,w.Trip.reward(e),hint,steps,"","The lab has committed the team and budget."))
 if h.store.survey_started and h.store.observations.size()<h.survey.NOTES.size():
  var steps:=[]
  for sku in h.survey.NOTES:steps.append(["Record "+str(h.Catch.SPECIES[sku][0]),h.store.observations.has(sku)])
  var goal:int=h.survey.next_site()
  list.append(entry("fish/neri","Echo Orchard survey","rod",goal,0,
   "Keep a new species at Echo Orchard" if goal==1 else "Show the catch to Dr. Neri",steps))
 if w.rescue_story in ["answered","aboard"]:
  var safe:bool=w.rescue_story=="aboard"
  list.append(entry("call/lark","The Lark","boarding",w.Rescue.INFIRMARY if safe else w.Rescue.POD,0,
   "Land at Lantern Biostation" if safe else "Match speed within 50 m of the capsule",
   [["Answer the distress call",true],["Transfer the survivors",safe],["Bring them to the clinic",false]]))
 if w.cat_story in ["found","aboard","called"]:
  var state:String=w.cat_story
  var hint:String={"found":"Inspect the sealed freight case","aboard":"Listen for a call in Prism Shoal","called":"Match speed with the owner’s ship"}[state]
  list.append(entry("call/cat","Black Cat","receiver",w.Cat.CACHE if state=="found" else w.Cat.CALLER,0,hint,
   [["Check for a life sign",true],["Rescue the cat",state!="found"],["Answer the pilot",state=="called"],["Return the cat",false]]))
 var memories:Dictionary=w.record.memories
 if memories.has("met") and not memories.has("arrived"):
  var ready:bool=memories.has("boarded") or memories.has("arranged")
  var hint:="Wait for the courier" if memories.has("arranged") else "Land at Glass Atoll" if ready else "Arrange passage at Echo Orchard"
  list.append(entry(Through.CASE,"A through ticket","orchard",-1 if memories.has("arranged") else Through.ATOLL if ready else Through.ORCHARD,0,hint,
   [["Meet Sella at Pier 03",true],["Arrange a crossing",ready],["Deliver the saplings to Nila",false]]))
 var feed=h.computer.captain_freight
 if feed.profile==h.profile and feed.office.enabled:
  var claim:String=feed.office.mine()
  if Council.JOBS.has(claim):
   var task:Array=Council.JOBS[claim]
   list.append(entry("linden/"+claim,task[0],"yard",task[3],0,task[4],
    [["Reserve a shift at Linden",true],[task[0]+"  ·  "+place(task[3]),false]],"","Manage this reservation at Linden."))
 return list

static func find(h,key:String)->Dictionary:
 if key!="":
  for row in active(h):
   if row.key==key:return row
 return {}

static func history(h)->Array:
 var w=h.flight.avionics.world
 var pages:=[]
 for r in w.orbital.receipts.values():
  var job:=Orders.plan(r.port,r.slot,r.family)
  var page:=entry(job.id,job.title,{"power":"welding","rescue":"boarding","recorder":"receiver","assay":"materials"}[r.family],-1,r.paid,
   place(r.port),[[place(job.target),true],["Handed over at "+place(r.port),true]])
  page.plan=job;page.at=r.at;pages.append(page)
 for r in w.deliveries:
  var passengers:bool=r.family=="passengers"
  var page:=entry(r.id,"Passenger run" if passengers else "Freight delivery","cabin" if passengers else "yard",-1,r.get("paid",0),r.outcome,
   [[place(r.source),true],[place(r.dest),true]])
  page.origin=place(r.source);page.endpoint=place(r.dest)
  page.at=r.at;pages.append(page)
 pages.sort_custom(func(l,r):return l.at>r.at)
 for id in w.survey.reports:
  var info:Array=w.survey.BRIEFS[int(id)]
  pages.append(entry("chart/"+id,info[1],"atoll",-1,0,info[3],[["Chart filed at "+place(info[0]),true]]))
 if w.expedition.get("phase")=="done":
  pages.append(entry("case","Orchard field team","orchard",-1,w.Trip.reward(w.expedition),"Lab collection",[["Sealed case filed",true]]))
 if h.store.survey_started and h.store.observations.size()==h.survey.NOTES.size():
  pages.append(entry("fish/neri","Echo Orchard survey","rod",-1,0,"Aquarium plates unlocked",[["Both species recorded",true]]))
 if w.record.memories.has("arrived"):
  pages.append(entry(Through.CASE,"A through ticket","orchard",-1,0,"Glass Atoll",[["Nila received the saplings",true]]))
 if w.rescue_story in ["delivered","declined"]:
  pages.append(entry("call/lark","The Lark","boarding",-1,0,w.Rescue.JOURNAL[w.rescue_story],[[w.Rescue.LABEL[w.rescue_story],true]]))
 if w.cat_story in ["returned","left"]:
  pages.append(entry("call/cat","Black Cat","receiver",-1,0,w.Cat.JOURNAL[w.cat_story],[[w.Cat.LABEL[w.cat_story],true]]))
 return pages

static func pin(h,key:String)->String:
 if key!="" and find(h,key).is_empty():return "This assignment has changed."
 var previous:String=h.store.tracked_job
 h.store.tracked_job=key
 if h.store.save(h.rows):return ""
 h.store.tracked_job=previous
 return "Could not save tracking. Try again."

static func release(h,key:String,kind:String)->String:
 # Re-read the contract, including who owns the pallet, at confirmation time.
 var row:=find(h,key)
 if row.is_empty() or kind=="" or row.drop!=kind:return "The assignment has changed. Check its current stage."
 if h.crew.bridge.guest or h.flight.remote_helm or h.eva.active or h.fighter.active:return "Return to your ship before leaving this job."
 var w=h.flight.avionics.world
 var old:Dictionary=w.snapshot()
 var previous:String=h.store.tracked_job
 var ok:=false
 match kind:
  "orbital":ok=w.orbital.release(w,key)
  "cargo":ok=w.release_freight(w.cargo_contract(),row.lot)
  "survey":
   if h.flight.autopilot.survey_entry and h.flight.autopilot.active():return "Stop the survey autopilot before cancelling."
   ok=w.survey.cancel(w.survey.active)
 if not ok:return "This assignment can no longer be cancelled."
 if previous==key:h.store.tracked_job=""
 if not h.store.save(h.rows):
  w.restore(old);h.store.region_state=old;h.store.tracked_job=previous
  return "Could not save. Your assignment is still active."
 if kind=="cargo":h.computer.captain_freight.confirmed.emit(h.profile,row.lot,0)
 if h.computer.visible and h.computer.page in [h.computer.BOARD,h.computer.LOGBOOK,h.computer.SIGNALS,h.computer.RESEARCH,h.computer.WAREHOUSE]:
  h.computer.confirmation.clear();h.computer.refresh()
 return ""

static func route_issue(h,goal:int)->String:
 var f=h.flight
 var a=f.avionics
 if f.remote_helm or h.crew.bridge.guest:return "Only your own ship can take this route."
 if f.mode==f.Mode.LANDING or a.charge>0 or a.transit>0:return "Finish docking or jumping first."
 if a.airlock_busy:return "Recover the spacewalker first."
 if a.raid.block()!="":return a.raid.block()
 if goal==h.computer.freight_port():return "Your ship is already here."
 if goal not in a.chart_contacts(R.CONTACTS[goal].sector):return "Contact unavailable. Check your sensors."
 if a.sector!=R.CONTACTS[goal].sector and R.passage(a.sector,R.CONTACTS[goal].sector).is_empty():return "No known route to this region."
 return ""

static func plot(h,row:Dictionary)->String:
 var fresh:=find(h,row.key)
 if fresh.get("goal",-1)!=row.goal or row.goal<0:return "The next destination has changed."
 var issue:=route_issue(h,row.goal)
 if issue!="":return issue
 var a=h.flight.avionics
 if row.drop=="survey" and not a.world.survey.ready():
  if not a.world.survey.plot_entry(h.flight):return "Approach unavailable. Check your helm."
 elif not a.navigate_to(row.goal):return "Course unavailable."
 return ""
