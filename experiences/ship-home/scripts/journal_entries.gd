# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read the same orders, passengers and receipts as the station desks.
## Each step carries its own proof. Players can repair modules in any order.
const Proceeds=preload("haul/proceeds.gd")
const ChartNames=preload("school_map/words.gd")
const Notes=preload("captain_notes/words.gd")
const SurveyDesk=preload("survey_pay/desk.gd")
const Tales=preload("signal_tales/words.gd")
const R=preload("egregore_regions.gd")
const FieldDuty=preload("expedition_duty/text.gd")
const Orders=preload("drift_orders.gd")
const OreWords=Orders.Pay.OreWords
const Through=preload("orchard_passage.gd")
const Search=preload("search_party/case.gd")
const Dinner=preload("supper/journal.gd")
const Cutter=preload("siskin/notebook.gd")
const Wharf=preload("workrooms/logbook.gd")
const MarketLead=preload("bazaar_stamp/leaf.gd")
const Post=preload("personal_post.gd")
const Replay=preload("story_replay.gd")
const Council=preload("transit_office.gd")

static func place(site:int)->String:
 return ChartNames.port_name(site) if site>=0 else ""

static func region_name(index:int)->String:
 return ChartNames.name_of(R.NAMES[index])

static func entry(key:String,title:String,art:String,goal:int,pay:int,tip:String,steps:Array,can_drop:="",locked:="")->Dictionary:
 return {"key":key,"title":title,"art":art,"goal":goal,"pay":pay,"tip":tip,"steps":steps,"drop":can_drop,"locked":locked}

static func orbital(h,book)->Dictionary:
 var job:Dictionary=book.job
 var work:String=place(job.target)
 var done:bool=book.ready()
 var a=h.flight.avionics
 var near:bool=a.sector==R.CONTACTS[job.target].sector and a.range_to(job.target)<8.
 if job.family=="mining":
  var page:=OreWords.journal(job,book.collected(),near,h.eva.active)
  if not done and not a.world.devices.online():page.tip=OreWords.module_hint()
  var lot:=entry(job.id,page.title,"materials",book.destination(),job.fee,page.tip,page.steps,"orbital" if book.done==0 else "",page.locked)
  lot.plan=job
  return lot
 var steps:=[[Tales.t("Reach %s")%work,near or book.done!=0]]
 var tip:=Tales.t("Fly to %s")%work if job.has("message") else Notes.purpose(job.family,work)
 var signal_job:bool=job.has("message")
 for i in job.steps.size():
  var item:Dictionary=job.steps[i]
  var where:=Notes.compartment(item.get("room",Tales.t("Seam %d")%(i+1)))
  steps.append([(Tales.t(Tales.CUES[item.label]) if signal_job else Notes.objective(item.label))+"  ·  "+where,not book.pending(i)])
 steps.append([Tales.t("Dock at %s")%place(job.port),false])
 if done:
  tip=Tales.t("Reel in and return to %s" if h.eva.active else "Dock at %s for payment")%place(job.port)
 elif near or book.done!=0:
  tip=Tales.Language.t("Stand and choose Stations → Spacewalk.","station") if near else Tales.t("Return to %s")%work
  if h.eva.active:tip=Tales.t(Tales.CUES[job.steps[book.collected()].label]) if job.has("message") else Notes.L.t(Orders.TYPES[job.family][2].trim_suffix("."),"station")
 var art:String={"power":"welding","rescue":"boarding","recorder":"receiver","assay":"materials"}[job.family]
 var locked:=(Tales.t("Finish the spacewalk and return to the station for payment.") if job.has("message") else Notes.t("The work is done. The port pays on arrival." if done else "Finish the job outside, then return to the port that hired you.")) if book.done!=0 else ""
 var row:=entry(job.id,job.title if signal_job else Notes.L.t(job.title,"payday"),art,book.destination(),job.fee,tip,steps,"orbital" if book.done==0 else "",locked)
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
  row.tip=Tales.t(job.message)
  row.drop=""
  row.locked=region_name(packet.region)+"   ·   "+Tales.Language.t("EVA suit + repair tool" if job.family=="power" else "EVA suit","station")
  if job.seats:row.locked+="   ·   "+Tales.t("Free seats required · %d")%job.seats
  list.append(row)
 if h.crew.bridge.guest or h.flight.remote_helm:return list
 letters(h,false,list,true)
 if Through.journey(w).has("later"):
  var trees:=orchard(h,w,Through.journey(w))
  trees.resume="orchard";list.append(trees)
 if w.rescue_story=="declined":
  var lark:=entry(Replay.LARK,Tales.t("The Lark"),"boarding",w.Rescue.POD,0,Tales.t(w.Rescue.JOURNAL.answered),
   [[Tales.t("Reach the capsule"),false],[Tales.t("Transfer the survivors"),false],[Tales.t("Land at %s")%place(w.Rescue.INFIRMARY),false]])
  lark.resume="lark";list.append(lark)
 if w.cat_story=="left":
  var cat:=entry(Replay.CAT,Tales.t("Black Cat"),"receiver",w.Cat.CACHE,0,Tales.t(w.Cat.JOURNAL.found),
   [[Tales.t("Revisit the case"),false],[Tales.t("Rescue the cat"),false],[Tales.t("Find the owner"),false]])
  cat.resume="cat";list.append(cat)
 for key in h.store.deferred_research:
  if h.survey.complete(key) or h.survey.accepted(key):continue
  var task:Dictionary=h.survey.request(key)
  var field:=entry(key,Notes.mission(task.name),task.art,task.goal,0,Notes.mission(task.tip),Notes.research_steps(task.steps))
  field.resume="biology";list.append(field)
 for id in w.survey.deferred:
  var site:=int(id)
  var brief:Array=w.survey.BRIEFS[site]
  var ready:bool=w.survey.surveyed(w.survey.deferred[id])>=w.survey.REQUIRED
  var chart:=entry("chart/"+id,Notes.mission(brief[1]),"atoll",site,w.survey.fee(site),Notes.mission(brief[2]),
   [[Notes.t("Fly parallel passes with sensors on"),ready],[Notes.t("File the chart at %s")%place(brief[0]),false]])
  chart.resume="chart"
  if w.survey.reserved(site)>0:
   chart.drop="survey_release"
   chart.locked=SurveyDesk.Terms.t("Your reward is set aside.")
  elif not w.survey.funded(site):chart.locked=SurveyDesk.Terms.t("Check back later. Your chart is safe.")
  list.append(chart)
 return list

static func resume(h,key:String)->String:
 if h.crew.bridge.guest or h.flight.remote_helm:return "Only the captain can resume a job."
 var row:Dictionary={}
 for pending in later(h):
  if pending.key==key:row=pending;break
 if not row.has("resume"):return "This job is no longer on hold."
 if row.resume=="chart":
  var problem:=SurveyDesk.later(h,row.goal,"resume")
  if problem=="":refresh_desk(h)
  return problem
 var w=h.flight.avionics.world
 var old:Dictionary=w.snapshot()
 match row.resume:
  "orchard":w.record.memories.erase("later")
  "letter":w.record.post[row.letter].erase("withdrawn")
  "lark":w.rescue_story="answered"
  "cat":w.cat_story="found"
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
 var action:=Notes.unloading(lot) if onboard else Notes.t("Your pallet is waiting at %s.")
 var steps:=[[Notes.t("Load at %s")%place(lot.source),onboard],[Notes.t("Unload at %s")%place(lot.dest),false]]
 var lock:=Notes.t("Once loaded, the cargo must go to the receiving port.") if onboard else Notes.t("Release this booking through the carrier network.") if lot.shared else ""
 var key:="carrier/%s/%d"%[lot.id,lot.attempt] if lot.shared else "cargo/"+str(lot.id)
 var reward:=Proceeds.quote(h.computer,lot)
 var item:=entry(key,"%d × %s"%[lot.units,Notes.cargo(lot.cargo)],"yard",goal,reward,
  action%place(goal),steps,"cargo" if lock=="" else "",lock)
 if not onboard and h.training.trip._missing_board():
  item.locked=Notes.reservation(lot.shared)
 if reward!=lot.fee and (not onboard or h.computer.freight_port()!=lot.dest):item.approximate=true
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
  list.append(entry("chart/"+str(site),Notes.mission(brief[1]),"atoll",brief[0] if ready else site,survey.fee(site),
   Notes.t("The chart is ready. File it at %s.")%place(brief[0]) if ready else Notes.t("Fly 28–85 m above %s with the sensors on.")%place(site),
   [[Notes.t("Accept the survey"),true],[Notes.t("Fly parallel passes with sensors on"),ready],
    [Notes.t("File the chart at %s")%place(brief[0]),false]],"survey"))
 var lot:Dictionary=h.computer.freight.manifest()
 if not lot.is_empty() and lot.stage in [1,2]:list.append(freight(h,lot))
 var held:Dictionary=w.Service.Terms.pending(w)
 if not held.is_empty():
  var lines=w.Service.Lines
  var collect:String=lines.t("Board at %s")%place(held.origin)
  var destination:String=lines.t("Deliver to %s")%place(held.dest)
  list.append(entry("party/"+held.id,Notes.party(held.title),"cabin",held.origin,held.fare,collect+"  ·  "+destination,
   [[lines.t("Sign for later"),true],[collect,false],[destination,false]],"",Notes.t("The clock is running. To change the booking, visit the departure desk.")))
 for id in w.guest_parties:
  var party:Dictionary=w.guest_parties[id]
  if not party.has("ticket"):continue
  var ticket:Dictionary=party.ticket
  var at:=place(ticket.dest)
  var left:int=ceili((ticket.due-w.now)/60.)
  var timing:=Notes.t("%d min left")%left if left>0 else Notes.t("Due now" if left==0 else "Overdue")
  list.append(entry("party/"+id,Notes.party(party.title),"cabin",ticket.dest,ticket.get("fare",0),Tales.t("Dock at %s")%at+"  ·  "+timing,
   [[Notes.t("Passengers aboard · %d")%party.seats,true],[Notes.t("Take the group to %s")%at,false]],"",Notes.t("The group travels together. Dock at their stop to let them off.")))
 var e:Dictionary=w.expedition
 if not e.is_empty() and e.phase!="done":
  var phase:int=["ready","out","field","packed","back","lab"].find(e.phase)
  var aboard:bool=e.carrier=="private"
  var site:int=w.Trip.LAB if phase in [0,4,5] else w.Trip.ISLAND
  var hint:String=[Notes.t("Board Reed at the lab"),Notes.t("Meet the team at the camp by Pier 03."),Notes.t("Samples still needed · %s")%FieldDuty.samples(e.need & ~int(e.samples)),
   Notes.t("Pick up the team and the sealed case at camp." if aboard else "Board Reed at Echo Orchard."),Notes.t("Return to Lantern Biostation"),Notes.t("Hand the sealed case to the lab.")][phase]
  if phase==2 and e.need==e.samples:hint=Notes.t("Seal the case at the field camp")
  var steps:=[[Notes.t("Meet the team on Echo Orchard"),phase>=2]]
  for i in w.Trip.KEYS.size():
   if int(e.need)&(1<<i):steps.append([FieldDuty.site(i),bool(int(e.samples)&(1<<i))])
  steps.append([Notes.t("Seal the sample case"),phase>=3]);steps.append([Notes.t("File with the biostation"),false])
  var team_title:String=Notes.party(w.Trip.TITLE)
  if e.has("duty"):
   team_title=FieldDuty.title(e)
   hint=FieldDuty.hint(e)
   steps=FieldDuty.steps(e)
  list.append(entry("case/"+str(e.slot),team_title,"orchard",site,w.Trip.reward(e),hint,steps,"",Notes.t("The lab has set aside the grant for this team. Finish the expedition to collect it.")))
 for key in h.survey.JOBS:
  if not h.survey.accepted(key):continue
  var task:Dictionary=h.survey.request(key)
  list.append(entry(key,Notes.mission(task.name),task.art,task.goal,0,Notes.mission(task.tip),Notes.research_steps(task.steps),"biology"))
 if w.lark_phase() in ["answered","aboard"]:
  var safe:bool=w.lark_phase()=="aboard"
  list.append(entry("call/lark",Tales.t("The Lark"),"boarding",w.Rescue.INFIRMARY if safe else w.Rescue.POD,0,
   Tales.t(w.Rescue.JOURNAL.aboard) if safe else Tales.t("Two free seats. Get within 50 m of the capsule and slow to 5 m/s or less."),
   [[Tales.t("Answer the distress call"),true],[Tales.t("Transfer the survivors"),safe],[Tales.t("Bring them to the clinic"),false]],"" if safe else "lark"))
 if w.replays.has(Replay.CAT) and w.cat_phase()=="silent":
  list.append(entry(Replay.CAT,Tales.t("Black Cat"),"receiver",w.Cat.CACHE,0,Tales.t("Scan the sealed freight case within 50 m"),[[Tales.t("Check for a life sign"),false]]))
 if w.cat_phase() in ["found","aboard","called"]:
  var state:String=w.cat_phase()
  var hint:String={"found":Tales.t("A cat is scratching at the lid. Take her aboard or leave the case here."),"aboard":Tales.t("Get within 850 m of the unlit courier in Prism Shoal and answer the call."),"called":Tales.t("Pull alongside the courier. Stay within 50 m at 5 m/s or less to return the cat.")}[state]
  list.append(entry("call/cat",Tales.t("Black Cat"),"receiver",w.Cat.CACHE if state=="found" else w.Cat.CALLER,0,hint,
   [[Tales.t("Check for a life sign"),true],[Tales.t("Rescue the cat"),state!="found"],[Tales.t("Answer the pilot"),state=="called"],[Tales.t("Return the cat"),false]],"cat" if state=="found" else ""))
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
  row.replay=true;row.pay=Replay.fee(row.key,w)
  row.drop="" if Replay.locked(row.key,w.replays[row.key]) else "replay"
 if h.crew.bridge.guest and not w.replays.is_empty():return list.filter(func(r):return not w.replays.has(r.key))
 return list

static func find(h,key:String)->Dictionary:
 if key==Dinner.KEY:return Dinner.row(h)
 if key==Cutter.KEY:return Cutter.row(h)
 if key==Wharf.KEY:return Wharf.row(h)
 if key in [MarketLead.KEY,MarketLead.TEA,MarketLead.HAT,MarketLead.ORS,MarketLead.CROWN,MarketLead.CLOCK,MarketLead.LETTER]:return MarketLead.row(h,false,key)
 if key==Cutter.Refit.KEY:return Cutter.repair(h)
 if key==Search.KEY and h.get(&"search_scene"):return h.search_scene.row(h)
 if key.begins_with("frontier/"):return h.store.frontier.lookup(h,key)
 if key!="":
  for row in active(h,false):
   if row.key==key:return row
 return {}

static func history(h,compact:=false)->Array:
 var w=h.flight.avionics.world
 var pages:=[]
 for r in w.orbital.receipts.values():
  var job:=Orders.recover(r,w.now)
  if job.is_empty():continue
  var label:=OreWords.title(job) if r.family=="mining" else (str(job.title) if job.has("outcome") else Notes.L.t(job.title,"payday"))
  var page:=entry(job.id,label,{"power":"welding","rescue":"boarding","recorder":"receiver","assay":"materials","mining":"materials"}[r.family],-1,Orders.deposit(r),
   Tales.t(job.outcome) if job.has("outcome") else preload("drift_board.gd").result(job),
   [[place(job.target),true],[Tales.t("Handed over at %s")%place(r.port),true]])
  page.plan=job;page.at=r.at;pages.append(page)
 for r in w.deliveries:
  var passengers:bool=r.family=="passengers"
  var page:=entry(r.id,Notes.t("Passenger run" if passengers else "Freight delivery"),"cabin" if passengers else "yard",-1,Proceeds.paid(r),Notes.delivery(r),
   [[place(r.source),true],[place(r.dest),true]])
  page.origin=place(r.source);page.endpoint=place(r.dest)
  page.at=r.at;pages.append(page)
 letters(h,true,pages)
 pages.sort_custom(func(l,r):return l.at>r.at)
 pages.append_array(h.store.frontier.assignments(h,true,-1,compact))
 for id in w.survey.reports:
  var info:Array=w.survey.BRIEFS[int(id)]
  pages.append(entry("chart/"+id,Notes.mission(info[1]),"atoll",-1,w.survey.paid(int(id)),Notes.mission(info[3]),[[Notes.t("Chart filed at %s")%place(info[0]),true]]))
 if w.expedition.get("phase")=="done":
  pages.append(entry("case",Notes.party(w.Trip.TITLE),"orchard",-1,w.Trip.reward(w.expedition),
   Notes.t("Added to the lab collection · %s")%(FieldDuty.pair(w.expedition) if w.expedition.has("duty") else FieldDuty.samples(w.expedition.need)),[[Notes.t("The lab received the sealed case"),true]]))
 for key in h.survey.JOBS:
  if h.survey.complete(key):
   var task:Dictionary=h.survey.request(key)
   pages.append(entry(key,Notes.mission(task.name),task.art,-1,0,Notes.research_result(task.result),Notes.research_steps(task.steps)))
 # Meeting Sella on the canal is still part of the original journey.
 # Keep already saved replays accessible on older profiles.
 if w.record.memories.has("thanks") or w.replays.has(Through.CASE):
  var note:=Through.t(h,"Nila invites you for apples by the canal.") if w.record.memories.has("invited") else "Glass Atoll"
  pages.append(entry(Through.CASE,Through.t(h,"A through ticket"),"orchard",-1,0,note,[[Through.t(h,"Nila received the saplings"),true]]))
 if w.rescue_story=="delivered":
  pages.append(entry("call/lark",Tales.t("The Lark"),"boarding",-1,0,Tales.t(w.Rescue.JOURNAL[w.rescue_story]),[[Tales.t(w.Rescue.LABEL[w.rescue_story]),true]]))
 if w.cat_story=="returned":
  pages.append(entry("call/cat",Tales.t("Black Cat"),"receiver",-1,0,Tales.t(w.Cat.JOURNAL[w.cat_story]),[[Tales.t(w.Cat.LABEL[w.cat_story]),true]]))
 if not h.crew.bridge.guest and not h.flight.remote_helm:
  for page in pages:
   if page.has("letter") or page.key in [Replay.LARK,Replay.CAT,Through.CASE]:
    page.repeatable=true
    page.replaying=w.replays.has(page.key)
 return pages

static func answer_again(h,row:Dictionary,choice:int)->String:
 if h.crew.bridge.guest or h.flight.remote_helm or h.passage_site()!=row.goal:return "You can send your reply at the port."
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
 if h.crew.bridge.guest or h.flight.remote_helm or h.eva.active or h.fighter.active:return "Return to your ship before leaving this job."
 if kind=="survey_release":
  for held in later(h):
   if held.key==key and held.get("drop")==kind and held.get("resume")=="chart":
    var problem:=SurveyDesk.later(h,held.goal,"cancel")
    if problem=="":refresh_desk(h)
    return problem
  return SurveyDesk.Terms.t("Check the chart again.")
 var row:=find(h,key)
 if row.is_empty() or kind=="" or row.drop!=kind:return "The assignment has changed. Check its current stage."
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
  "survey":ok=SurveyDesk.owner(h) and w.survey.postpone(w.survey.active)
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
 if f.mode==f.Mode.LANDING or a.charge>0 or a.transit>0:return "Wait for docking or the jump to finish."
 if a.airlock_busy:return "Return through the airlock before you set a course."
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
