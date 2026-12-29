# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the same orders, passengers and receipts as the station desks.
## Each step carries its own proof. Players can repair modules in any order.
const R=preload("egregore_regions.gd")
const FieldDuty=preload("expedition_duty/text.gd")
const Orders=preload("drift_orders.gd")
const Through=preload("orchard_passage.gd")
const Post=preload("personal_post.gd")
const Replay=preload("story_replay.gd")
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
 if h.crew.bridge.guest or h.flight.remote_helm:return list
 letters(h,false,list,true)
 if Through.journey(w).has("later"):
  var trees:=orchard(h,w,Through.journey(w))
  trees.resume="orchard";list.append(trees)
 if w.rescue_story=="declined":
  var lark:=entry(Replay.LARK,"The Lark","boarding",w.Rescue.POD,0,w.Rescue.JOURNAL.answered,
   [["Reach the capsule",false],["Transfer the survivors",false],["Land at "+place(w.Rescue.INFIRMARY),false]])
  lark.resume="lark";list.append(lark)
 if w.cat_story=="left":
  var cat:=entry(Replay.CAT,"Black Cat","receiver",w.Cat.CACHE,0,w.Cat.JOURNAL.found,
   [["Revisit the case",false],["Rescue the cat",false],["Find the owner",false]])
  cat.resume="cat";list.append(cat)
 for key in h.store.deferred_research:
  if h.survey.complete(key) or h.survey.accepted(key):continue
  var task:Dictionary=h.survey.request(key)
  var field:=entry(key,task.name,task.art,task.goal,0,task.tip,task.steps)
  field.resume="biology";list.append(field)
 for id in w.survey.deferred:
  var site:=int(id)
  var brief:Array=w.survey.BRIEFS[site]
  var ready:bool=w.survey.surveyed(w.survey.deferred[id])>=w.survey.REQUIRED
  var chart:=entry("chart/"+id,brief[1],"atoll",site,w.CHART_FEE,brief[2],
   [["Fly parallel passes with sensors on",ready],["File at "+place(brief[0]),false]])
  chart.resume="chart";list.append(chart)
 return list

static func resume(h,key:String)->String:
 if h.crew.bridge.guest or h.flight.remote_helm:return "Only the captain can resume a job."
 var row:Dictionary={}
 for pending in later(h):
  if pending.key==key:row=pending;break
 if not row.has("resume"):return "This job is no longer on hold."
 var w=h.flight.avionics.world
 var old:Dictionary=w.snapshot()
 match row.resume:
  "orchard":w.record.memories.erase("later")
  "letter":w.record.post[row.letter].erase("withdrawn")
  "lark":w.rescue_story="answered"
  "cat":w.cat_story="found"
  "chart":
   if not w.survey.take(row.goal,w.survey.BRIEFS[row.goal][0]):return "Finish the current chart first."
  "biology":
   var error:String=h.survey.set_accepted(key,true)
   if error=="":refresh_desk(h)
   return error
 if not h.store.save(h.rows):
  w.restore(old);h.store.region_state=old
  return "Could not save. The job is still on hold."
 refresh_desk(h)
 return ""

static func freight(h,lot:Dictionary)->Dictionary:
 var onboard:bool=lot.stage==2
 var goal:int=h.computer.freight.destination(lot)
 var action:="Unload" if onboard else "Load"
 var steps:=[["Reserve the shipment",true],["Load at "+place(lot.source),onboard],["Unload at "+place(lot.dest),false]]
 var lock:="Unload the pallet at the receiving port." if onboard else "Release through the carrier network." if lot.shared else ""
 var key:="carrier/%s/%d"%[lot.id,lot.attempt] if lot.shared else "cargo/"+str(lot.id)
 var item:=entry(key,"%d × %s"%[lot.units,lot.cargo],"yard",goal,lot.fee,
  action+" freight at "+place(goal),steps,"cargo" if lock=="" else "",lock)
 if not onboard and h.training.trip._missing_board():
  item.locked=h.training.trip._reservation_hint(lot)
 item.lot=lot.id;item.origin=place(lot.source);item.endpoint=place(lot.dest)
 return item

static func letters(h,archive:bool,rows:Array,deferred:=false)->void:
 if h.crew.bridge.guest:return
 var w=h.flight.avionics.world
 var book=w.record
 for key:String in book.post:
  var state:Dictionary=book.post[key] if archive else w.replays.get(Post.job_key(key),book.post[key])
  var step:int=state.step
  if not Post.ready(book,key):continue
  if deferred:
   if not state.get("withdrawn",false):continue
  elif archive and step!=4 or not archive and not Post.active(state):continue
  var story:=Post.story(book.post,key)
  var goal:=-1 if archive else Post.destination(story,state)
  var sender:=Post.display_writer(story[1])
  var steps:=[[Post.caption("Accept %s’s letter")%sender,true],[Post.caption("Reply at %s")%place(story[4]),step>=2]]
  var tip:=Post.caption("Choose a reply at %s")%place(story[4])
  var origin:int=story[2]
  # The invitation must not reveal a branch, keepsake or epilogue.
  if step>=2:
   var branch:Array=story[6+int(state.path)]
   tip=Post.caption("Collect the postcard at %s")%place(branch[2])
   steps.append([preload("game_language.gd").t(branch[0],"insets-paper") if step>=3 else tip,step>=3])
   origin=story[4]
   if step>=3:
    steps.append([Post.caption("Read the last letter at %s")%place(story[2]),archive])
    tip=Post.caption(branch[4])+"  ·  "+Post.caption("Postcard kept") if archive else Post.caption("Return to %s for a last letter.")%place(story[2])
    origin=branch[2]
  var row:=entry(Post.job_key(key),Post.display_title(story[0]),"letter",goal,0,tip,steps,"" if archive else "letter")
  row.letter=key;row.step=step;row.sender=sender;row.at=state.at;row.path=state.get("path",-1)
  if archive and state.get("both",false):row.tip=Post.caption("Both postcards collected")
  row.origin=place(origin);row.endpoint=place(story[2] if archive else goal)
  if not archive and h.passage_site()==goal:
   row.tip=["",preload("game_language.gd").t("Choose your reply","insets-paper"),Post.caption("Collect your postcard"),Post.caption("Read the last letter")][step]+"  ·  "+sender
  if deferred:row.resume="letter";row.drop=""
  rows.append(row)

static func orchard(h,w,m:Dictionary)->Dictionary:
 var aboard:=m.has("boarded") or m.has("arranged")
 var steps:=[
  [Through.t(h,"Meet Sella at Reed 03"),m.has("met")],
  [Through.t(h,"Arrange a crossing"),aboard],
  [Through.t(h,"Deliver the saplings to Nila"),m.has("arrived")]]
 if not w.replays.has(Through.CASE):
  steps.append([Through.t(h,"Visit the canal by the bakery"),m.has("thanks")])
 return entry(Through.CASE,Through.t(h,"Two apple trees"),"orchard",Through.ATOLL if aboard else Through.ORCHARD,0,Through.progress(h,w,m),steps)

static func active(h,with_field:=true,compact:=false)->Array:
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
 var held:Dictionary=w.Service.Terms.pending(w)
 if not held.is_empty():
  var lines=w.Service.Lines
  var collect:String=lines.t("Board at %s")%place(held.origin)
  var destination:String=lines.t("Deliver to %s")%place(held.dest)
  list.append(entry("party/"+held.id,held.title,"cabin",held.origin,held.fare,collect+"  ·  "+destination,
   [[lines.t("Sign for later"),true],[collect,false],[destination,false]],"",lines.t("Visit the departure desk to change this charter.")))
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
  var team_title:String=w.Trip.TITLE
  if e.has("duty"):
   team_title=FieldDuty.title(e)
   hint=FieldDuty.hint(e)
   steps=FieldDuty.steps(e)
  list.append(entry("case/"+str(e.slot),team_title,"orchard",site,w.Trip.reward(e),hint,steps,"","The lab has committed the team and budget."))
 for key in h.survey.JOBS:
  if not h.survey.accepted(key):continue
  var task:Dictionary=h.survey.request(key)
  list.append(entry(key,task.name,task.art,task.goal,0,task.tip,task.steps,"biology"))
 if w.lark_phase() in ["answered","aboard"]:
  var safe:bool=w.lark_phase()=="aboard"
  list.append(entry("call/lark","The Lark","boarding",w.Rescue.INFIRMARY if safe else w.Rescue.POD,0,
   "Land at Lantern Biostation" if safe else "Match speed within 50 m of the capsule",
   [["Answer the distress call",true],["Transfer the survivors",safe],["Bring them to the clinic",false]],"" if safe else "lark"))
 if w.replays.has(Replay.CAT) and w.cat_phase()=="silent":
  list.append(entry(Replay.CAT,"Black Cat","receiver",w.Cat.CACHE,0,"Scan the sealed freight case within 50 m",[["Check for a life sign",false]]))
 if w.cat_phase() in ["found","aboard","called"]:
  var state:String=w.cat_phase()
  var hint:String={"found":"Inspect the sealed freight case","aboard":"Listen for a call in Prism Shoal","called":"Match speed with the owner’s ship"}[state]
  list.append(entry("call/cat","Black Cat","receiver",w.Cat.CACHE if state=="found" else w.Cat.CALLER,0,hint,
   [["Check for a life sign",true],["Rescue the cat",state!="found"],["Answer the pilot",state=="called"],["Return the cat",false]],"cat" if state=="found" else ""))
 var memories:=Through.journey(w)
 if not memories.has("later") and not memories.has("thanks") and (memories.has("lead") or memories.has("met") or w.replays.has(Through.CASE)):
  list.append(orchard(h,w,memories))
 var feed=h.computer.captain_freight
 if feed.profile==h.profile and feed.office.enabled:
  var claim:String=feed.office.mine()
  if Council.JOBS.has(claim):
   var task:Array=Council.JOBS[claim]
   list.append(entry("linden/"+claim,task[0],"yard",task[3],0,task[4],
    [["Reserve a shift at Linden",true],[task[0]+"  ·  "+place(task[3]),false]],"","Manage this reservation at Linden."))
 if with_field:list.append_array(h.store.frontier.assignments(h,false,-1,compact))
 letters(h,false,list)
 for row in list:
  if not w.replays.has(row.key):continue
  if h.crew.bridge.guest:continue
  row.replay=true;row.pay=Replay.fee(row.key)
  row.drop="" if Replay.locked(row.key,w.replays[row.key]) else "replay"
 if h.crew.bridge.guest and not w.replays.is_empty():return list.filter(func(r):return not w.replays.has(r.key))
 return list

static func find(h,key:String)->Dictionary:
 if key.begins_with("frontier/"):return h.store.frontier.lookup(h,key)
 if key!="":
  for row in active(h,false):
   if row.key==key:return row
 return {}

static func history(h,compact:=false)->Array:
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
 letters(h,true,pages)
 pages.sort_custom(func(l,r):return l.at>r.at)
 pages.append_array(h.store.frontier.assignments(h,true,-1,compact))
 for id in w.survey.reports:
  var info:Array=w.survey.BRIEFS[int(id)]
  pages.append(entry("chart/"+id,info[1],"atoll",-1,0,info[3],[["Chart filed at "+place(info[0]),true]]))
 if w.expedition.get("phase")=="done":
  pages.append(entry("case","Orchard field team","orchard",-1,w.Trip.reward(w.expedition),"Lab collection",[["Sealed case filed",true]]))
 for key in h.survey.JOBS:
  if h.survey.complete(key):
   var task:Dictionary=h.survey.request(key)
   pages.append(entry(key,task.name,task.art,-1,0,task.result,task.steps))
 # Meeting Sella on the canal is still part of the original journey.
 # Keep already saved replays accessible on older profiles.
 if w.record.memories.has("thanks") or w.replays.has(Through.CASE):
  var note:=Through.t(h,"Nila invites you for apples by the canal.") if w.record.memories.has("invited") else "Glass Atoll"
  pages.append(entry(Through.CASE,Through.t(h,"A through ticket"),"orchard",-1,0,note,[[Through.t(h,"Nila received the saplings"),true]]))
 if w.rescue_story=="delivered":
  pages.append(entry("call/lark","The Lark","boarding",-1,0,w.Rescue.JOURNAL[w.rescue_story],[[w.Rescue.LABEL[w.rescue_story],true]]))
 if w.cat_story=="returned":
  pages.append(entry("call/cat","Black Cat","receiver",-1,0,w.Cat.JOURNAL[w.cat_story],[[w.Cat.LABEL[w.cat_story],true]]))
 if not h.crew.bridge.guest and not h.flight.remote_helm:
  for page in pages:
   if page.has("letter") or page.key in [Replay.LARK,Replay.CAT,Through.CASE]:
    page.repeatable=true
    page.replaying=w.replays.has(page.key)
 return pages

static func answer_again(h,row:Dictionary,choice:int)->String:
 if h.crew.bridge.guest or h.flight.remote_helm or h.passage_site()!=row.goal:return "Visit the port to reply."
 var w=h.flight.avionics.world
 var old:Dictionary=w.snapshot()
 var pin_before:String=h.store.tracked_job
 if not Replay.answer(w,row.letter,row.step,choice,row.goal):return "This letter has changed."
 if row.step==3 and pin_before==row.key:h.store.tracked_job=""
 if h.store.save(h.rows):return ""
 w.restore(old);h.store.region_state=old;h.store.tracked_job=pin_before
 return "Could not save. Your letter is unchanged."

static func replay(h,key:String)->String:
 if h.crew.bridge.guest or h.flight.remote_helm or h.eva.active or h.fighter.active:return "Return to your ship to replay this story."
 var w=h.flight.avionics.world
 var old:Dictionary=w.snapshot()
 var error:=Replay.start(w,key)
 if error!="":return error
 if not h.store.save(h.rows):
  w.restore(old);h.store.region_state=old
  return "Could not save. No replay started."
 refresh_desk(h)
 return ""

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
 var prior_systems:Dictionary=h.store.systems
 if kind=="biology":
  var issue:String=h.survey.set_accepted(key,false)
  if issue=="":refresh_desk(h)
  else:h.store.systems=prior_systems
  return issue
 var old:Dictionary=w.snapshot()
 var previous:String=h.store.tracked_job
 var ok:=false
 match kind:
  "replay":ok=Replay.close(w,key,false)
  "lark":w.rescue_story="declined";ok=true
  "cat":w.cat_story="left";ok=true
  "letter":ok=Post.withdraw(w.record,row.letter)
  "orbital":ok=w.orbital.release(w,key)
  "cargo":ok=w.release_freight(w.cargo_contract(),row.lot)
  "survey":ok=w.survey.cancel(w.survey.active)
 if not ok:return "This assignment can no longer be cancelled."
 if previous==key:h.store.tracked_job=""
 if not h.store.save(h.rows):
  w.restore(old);h.store.region_state=old;h.store.tracked_job=previous;h.store.systems=prior_systems
  return "Could not save. Your assignment is still active."
 if kind=="cargo":h.computer.captain_freight.confirmed.emit(h.profile,row.lot,0)
 refresh_desk(h)
 return ""

static func refresh_desk(h):
 var pc=h.computer
 if not pc.visible:return
 if pc.page in [pc.BOARD,pc.LOGBOOK,pc.SIGNALS,pc.RESEARCH,pc.WAREHOUSE,pc.THROUGH,pc.REPLY,pc.LETTERS,pc.CONTACTS]:
  var current:String=pc.items[pc.index].get("key","") if pc.page in [pc.LETTERS,pc.CONTACTS] and not pc.items.is_empty() else ""
  pc.confirmation.clear();pc.refresh()
  if current!="":
   var slot:int=pc.items.find_custom(func(item):return item.get("key")==current)
   if slot>=0:pc.select(slot)

static func route_problem(h,row:Dictionary)->String:
 if row.has("letter") or row.get("replay",false):
  if row.has("letter") and h.passage_site()==row.goal:return "Open the letter at this port."
  if not h.store.recall.is_empty() or (h.outside and h.visit_berth()!=h.flight.berth):
   return "Travel by shuttle or return to your ship to plot a course."
 return route_issue(h,row.goal)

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
 var issue:=route_problem(h,row)
 if issue!="":return issue
 var a=h.flight.avionics
 if row.drop=="survey" and not a.world.survey.ready():
  if not a.world.survey.plot_entry(h.flight):return "Approach unavailable. Check your helm."
  h.job_tracker.pins.claim_course(row.key,-1)
 else:
  if not a.navigate_to(row.goal):return "Course unavailable."
  h.job_tracker.pins.claim_course(row.key,row.goal)
 return ""
