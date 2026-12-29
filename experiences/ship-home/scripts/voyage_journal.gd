# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Journal views of the existing voyage checkpoint and first paid job or
## study. These aren't new contracts. Never create an order, item or payout.
const Entries=preload("journal_entries.gd")
const KEY:="return-flight/voyage"
const PAYDAY:="return-flight/payday"

static func section(book)->int:
 var coach=book.ship.training
 var trip=coach.trip
 if not trip.story.available() or trip.story.record.is_empty():return -1
 match trip.progress.decision:
  "complete":return book.HISTORY
  "started":
   if not coach.voyage and trip.story.record.get("phase") in ["later","free"] and trip.story.record.get("heard",false):return book.LATER
   return book.ACTIVE
  "unset":return -1 if trip.has_passage() else book.LATER
 return -1

static func append_pages(book)->void:
 var coach=book.ship.training
 var trip=coach.trip
 if not trip.story.available():return
 if section(book)==book.tab or (book.archive and not trip.first_report.is_empty()):book.pages.append(voyage(book))
 var pay=trip.payday
 var delivery:Dictionary=pay.facts.get("delivery",{})
 if delivery.is_empty() and not pay.research_done():return
 var lead:=Entries.Through.can_refer(book.ship)
 if book.tab!=(book.ACTIVE if lead else book.HISTORY):return
 var steps:=[]
 if not delivery.is_empty():
  steps.append([pay.t("Delivery complete")+"  ·  "+pay.t("%d cr")%delivery.fee,true])
 if pay.facts.has("study"):
  steps.append([trip.text("COLLECTED" if pay.facts.study.sample else "DISCOVERY")+"  ·  "+trip.good(pay.facts.study.id),true])
 elif pay.research_done():steps.append([trip.text("Discoveries"),true])
 var hint:String=pay.t("Sella is by the pier on Echo Orchard. She has two apple trees and a long way to go. Ask her about them.")
 if lead:
  steps.append([Entries.Through.t(book.ship,"To the pier"),false])
  if coach.voyage and book.ship.store.tracked_job=="":
   hint=Entries.Through.t(book.ship,"Sella needs a ride for two apple trees. Follow this lead to pause the guide. Resume in Journal.")
 else:hint=Entries.Through.t(book.ship,"Two apple trees")
 # A receipt is evidence, not a second payable contract. The ordinary
 # delivery in History already owns the displayed credit award.
 var page:=Entries.entry(PAYDAY,pay.t("Fieldwork" if delivery.is_empty() else pay.CHAPTER),"orchard",-1,0,hint,steps)
 page.voyage=["pier"] if lead else []
 page.pilot=coach.pilot
 page.session=book.ship.store.pilot.get_instance_id()
 book.pages.append(page)

static func voyage(book)->Dictionary:
 var coach=book.ship.training
 var trip=coach.trip
 var p=trip.progress
 var id:String=p.chapter
 var hint:String=trip.description()
 var steps:=[]
 var art:="cabin"
 var commands:=[]
 var stage:String=trip.text(trip.TITLES[id][0])
 if book.archive:
  hint=trip.text("Voyage complete")
  steps.append([hint,true])
  for result in trip.results(true):
   if result[0]!="assigned":steps.append([trip.text(result[1])+"  ·  "+result[2],true])
  art="docking"
 else:
  if p.decision!="started":
   commands.append("start")
   if trip.work_choice():
    hint=trip.text("Take a delivery or go straight to an island survey. Pause and resume whenever you like.")
    commands.append("survey_now")
  elif coach.voyage:
   commands.append("continue")
   if trip.survey_allowed():commands.append("survey")
   elif trip.can_finish_scan():commands.append("scan")
   commands.append("hide")
  else:commands.append("resume")
  if trip.paid!="":steps.append([trip.receipt(),true])
  if id in ["booking","chart","approach","receipt"]:
   art="docking" if id in ["chart","approach"] else "yard"
   if id=="booking":steps.append([trip.text("Choose your first trip"),false])
   if id!="receipt":steps.append([trip.text("Fly to a landing pad"),false])
   if not book.ship.computer.freight.manifest().is_empty():steps.append([trip.text("Delivery"),false])
   steps.append([trip.text("Island survey"),false])
  else:
   art="scanner" if id!="hold" else "materials"
   if trip.can_finish_scan():
    steps.append([trip.text("DISCOVERY")+"  ·  "+trip.good(trip._recorded_scan()),true])
   elif id in ["shore","scanner","sample"]:steps.append([stage,false])
   if id=="hold" and not p.field_only:steps.append([trip.text("Cargo & recipes"),false])
   if trip.sample!="":steps.append([trip.good(trip.sample),true])
  steps.append([trip.text("Return aboard for your voyage report."),false])
  if coach.voyage and trip.service_stop<0 and not coach.cue.is_empty() and coach.cue[4]==coach.step and trip.story.preview<=0.:
   hint=coach.cue[2]
   stage=coach.cue[1]
  if trip.can_finish_scan():
   stage=trip.text("Island survey")
   hint=trip.text("Bring a sample aboard or finish with your recorded discovery.")
 var title:String="Replay voyage" if not book.archive and not trip.first_report.is_empty() else "First voyage"
 var row:=Entries.entry(KEY,trip.text(title),art,-1,0,hint,steps)
 row.pilot=coach.pilot
 row.session=book.ship.store.pilot.get_instance_id()
 row.voyage=commands
 row.badge=trip.text("Completed") if book.archive else (stage if p.decision=="started" else trip.text("Start voyage"))
 return row

static func labels(book,row:Dictionary)->Array:
 var trip=book.ship.training.trip
 var result:=[]
 for action in row.voyage:
  match action:
   "start":result.append(trip.text("Start voyage"))
   "resume":result.append(trip.text("Resume voyage"))
   "continue":result.append(trip.text("Continue"))
   "survey","survey_now":result.append(trip.text(trip.SURVEY))
   "scan":result.append(trip.text(trip.READING))
   "hide":result.append(trip.story.text("Hide guide"))
   "pier":result.append(Entries.Through.t(book.ship,"To the pier"))
 return result

static func act(book,row:Dictionary,slot:int)->void:
 var h=book.ship
 var coach=h.training
 var trip=coach.trip
 if slot<0 or slot>=row.voyage.size():return
 if row.pilot!=h.profile or not trip.story.available() or row.get("session")!=h.store.pilot.get_instance_id():
  book.section(book.ACTIVE,false);return
 var action:String=row.voyage[slot]
 if action=="pier":
  if not Entries.Through.can_refer(h):
   book.section(book.ACTIVE,false);return
  if not Entries.Through.refer(h):
   book.message=trip.story.text("Could not save. Try again.");book.queue_redraw();return
  if coach.voyage and h.store.tracked_job==Entries.Through.CASE:
   trip.checkpoint();coach.stop()
   h.notify(Entries.Through.t(h,"Guide paused. Resume in Journal."))
  book.section(book.ACTIVE,false);book.select_job(Entries.Through.CASE)
  return
 # An account reply or dispatch confirmation can arrive with the book open.
 if section(book)!=book.tab or action not in voyage(book).voyage:
  book.section(book.tab,false);book.select_job(KEY);return
 match action:
  "start","resume","survey_now":
   if coach.lesson!="":
    book.message=trip.story.text("Finish or stop your current lesson in Training first.")
    book.queue_redraw();return
   if not h.store.writable:
    book.message=trip.story.text("Could not save. Try again.");book.queue_redraw();return
   if not trip.start(action=="survey_now"):
    book.message=trip.story.text("Could not save. Try again.");book.queue_redraw();return
  "survey":
   if not trip.survey_only():
    book.message=trip.story.text("Could not save. Try again.");book.queue_redraw();return
  "scan":trip.enter("finish")
  "hide":coach.stop()
 h._pause(false)
 if action in ["start","resume","survey_now"] and h.computer.visible and h.computer.access.device==trip.story.CHANNEL and h.computer.receiver.can_listen():
  h.computer.close()
