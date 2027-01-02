# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Journal views of the existing voyage checkpoint and first paid job or
## study. These aren't new contracts. Never create an order, item or payout.
const Proceeds=preload("haul/proceeds.gd")
const Notes=preload("captain_notes/words.gd")
const Quay=preload("quay_jobs/availability.gd")
const Entries=preload("journal_entries.gd")
const Grass=preload("search_party/journal.gd")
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
 _append_voyage(book)
 Grass.append_pages(book)
 Entries.Dinner.append_pages(book)
 Entries.Cutter.append_pages(book)
 Entries.Wharf.append_pages(book)
 Entries.MarketLead.append_pages(book)

static func _append_voyage(book)->void:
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
  steps.append([pay.t("Delivery complete")+"  ·  "+pay.t("%d cr")%Proceeds.received(book.ship.flight.avionics.world,delivery),true])
 if pay.facts.has("study"):
  steps.append([trip.text("COLLECTED" if pay.facts.study.sample else "DISCOVERY")+"  ·  "+pay.study_name(pay.facts.study),true])
 elif pay.research_done():steps.append([trip.text("Discoveries"),true])
 var hint:String=pay.t("Sella is by the pier on Echo Orchard. She has two apple trees and a long way to go. Ask her about them.")
 var field:=Grass.snapshot(book.ship) if lead else {}
 if lead:
  if field.is_empty():steps.append([Entries.Through.t(book.ship,"To the pier"),false])
  if coach.voyage and book.ship.store.tracked_job=="":
   hint=Entries.Through.t(book.ship,"Sella needs a ride for two apple trees. Follow this lead to pause the guide. Resume in Journal.")
 else:hint=Entries.Through.t(book.ship,"Two apple trees")
 # A receipt is evidence, not a second payable contract. The ordinary
 # delivery in History already owns the displayed credit award.
 var page:=Entries.entry(PAYDAY,pay.t("Fieldwork" if delivery.is_empty() else pay.CHAPTER),"orchard",-1,0,hint,steps)
 page.voyage=["pier"] if lead else []
 if not field.is_empty():
  page.voyage.append("grass")
  page.leads=field
  page.badge=steps[0][0]
  if not delivery.is_empty():
   page.art="freight"
   page.origin=Entries.place(delivery.source)
   page.endpoint=Entries.place(delivery.dest)
   page.tip=pay.route_label(delivery)
  else:
   page.art="scanner"
   page.badge=trip.text("Voyage report")
   page.tip=steps[0][0]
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
 var terms:=[]
 var route:Dictionary={}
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
    hint=Notes.t("A delivery or an island survey? You can pause the voyage and pick it up here later.")
    commands.append("survey_now")
  elif coach.voyage:
   commands.append("continue")
   if trip.survey_allowed():commands.append("survey")
   elif trip.can_finish_scan():commands.append("scan")
   commands.append("hide")
  else:commands.append("resume")
  # One job or one reading. Terms belong to the real bill of lading,
  # never to a second checklist or a second payout.
  var pay=trip.payday
  var order:Dictionary=book.ship.computer.freight.manifest()
  var proof:Dictionary=trip._filed("delivery")
  var study:Dictionary=trip._filed("study")
  if id=="finish" or (p.decision=="unset" and (not proof.is_empty() or not study.is_empty())):
   var field:bool=p.field_only if id=="finish" else not study.is_empty() and (proof.is_empty() or pay.facts.get("first")=="study")
   art="scanner" if field else "docking"
   stage=trip.text("Voyage report")
   if field:
    var specimen:String=trip.sample if trip.sample!="" else trip.reading if trip.reading!="" else study.get("id","")
    steps.append([trip.text("Report for Dr. Neri · %s")%trip.good(specimen),true])
   else:
    steps.append([pay.route_label(proof) if not proof.is_empty() else trip.receipt(),true])
    if not proof.is_empty() and (id!="finish" or trip.lot==proof.id):
     terms=[pay.t("Paid  ·  +%d cr")%Proceeds.received(book.ship.flight.avionics.world,proof)]
   if book.ship.outside:hint=trip.text("To file your voyage report, return to the deck while docked.")
  elif not order.is_empty():
   route=order
   art="freight"
   stage=trip.text("Delivery")
   steps.append([pay.route_label(order),false])
   terms=[pay.offer_status({"shipment":order})]
   hint=pay.route_note(order) if order.stage==2 or book.ship.flight.avionics.world.devices.online() else Notes.voyage_hint(trip.description())
  elif p.field_only or (p.decision=="unset" and (trip._recorded_scan()!="" or not trip._stock().is_empty())):
   art="scanner";stage=trip.text("Island survey")
   var scan:String=trip._recorded_scan()
   var stock:Array=trip._stock()
   if not stock.is_empty():
    var key:String=book.ship.store.last_scan if book.ship.store.last_scan in stock else stock[0]
    steps.append([trip.text("COLLECTED")+"  ·  "+trip.good(key),true])
    hint=Notes.t("A scan or a sample will do for Dr. Neri. You keep the sample.")
   elif scan!="":
    steps.append([trip.text("DISCOVERY")+"  ·  "+trip.good(scan),true])
    hint=trip.reading_hint(scan)
   else:steps.append([Notes.t("One scan from any island is enough for Dr. Neri."),false])
  else:
   var quote:Dictionary=trip.proposal()
   art="boarding"
   if quote.is_empty():steps.append([trip.text("Choose your first trip"),false])
   else:
    route=quote;art="freight"
    var pc=book.ship.computer
    var collect:=Quay.collection(quote,pc.freight_port())
    steps.append([Quay.pickup_label(pc,quote) if collect else pay.route_label(quote),false])
    terms=[pay.offer_status({"shipment":quote})]
    if not book.ship.flight.avionics.world.devices.online():
     terms.append(trip.story.text("Fit the compression module in the hold."))
    hint=trip.story.text("Prefer fieldwork? One scan from any island will do for Dr. Neri.")
    if p.decision=="started":
     hint=pay.t("The dispatch desk still needs a carrier.") if pay.name_for(quote.dest)=="" else pay.forecast(quote)
 var title:String="Replay voyage" if not book.archive and not trip.first_report.is_empty() else "First voyage"
 var row:=Entries.entry(KEY,trip.text(title),art,-1,0,hint,steps)
 row.pilot=coach.pilot
 row.session=book.ship.store.pilot.get_instance_id()
 row.voyage=commands
 if not route.is_empty():
  row.origin=Entries.place(route.source)
  row.endpoint=Entries.place(route.dest)
 if not terms.is_empty():row.waybill_terms=terms
 row.badge=trip.text("Completed") if book.archive else (stage if p.decision=="started" else trip.text("Voyage report" if trip.pending_report() else "Start voyage"))
 return row

static func labels(book,row:Dictionary)->Array:
 var trip=book.ship.training.trip
 var result:=[]
 for action in row.voyage:
  match action:
   "start":result.append(trip.text("Send report" if trip.pending_report() else "Start voyage"))
   "resume":result.append(trip.text("Resume voyage"))
   "continue":result.append(trip.text("Continue"))
   "survey","survey_now":result.append(trip.text(trip.SURVEY))
   "scan":result.append(trip.text(trip.READING))
   "hide":result.append(trip.story.text("Hide guide"))
   "pier":result.append(Entries.Through.t(book.ship,"Two apple trees" if row.has("leads") else "To the pier"))
   "grass":result.append(Grass.title())
 return result

static func act(book,row:Dictionary,slot:int)->void:
 var h=book.ship
 var coach=h.training
 var trip=coach.trip
 if slot<0 or slot>=row.voyage.size():return
 if row.pilot!=h.profile or not trip.story.available() or not is_instance_valid(h.store.pilot) or row.get("session")!=h.store.pilot.get_instance_id():
  book.section(book.ACTIVE,false);return
 var action:String=row.voyage[slot]
 if action=="grass":
  if row.key!=PAYDAY or book.tab!=book.ACTIVE or not Grass.visible_slot(book,row,slot):return
  if book.reader!=h.profile or book.mode!="" or book.actions[slot].text!=Grass.title():return
  if not Entries.Through.can_refer(h) or Grass.snapshot(h).is_empty():
   book.section(book.ACTIVE,false);return
  book.highlight(slot)
  book.remember()
  Grass.open_page(book,true)
  return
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
