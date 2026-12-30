# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A guide through the live world. Every transaction and every course change
## belongs to the normal controls. Only the optional voyage checkpoint is ours.
const Progress=preload("voyage_progress.gd")
const Orchard=preload("orchard_passage.gd")
const L=preload("res://scripts/game_language.gd")
const SURVEY:="Survey without cargo"
const READING:="Finish with a scan"
const TITLES={
 "walk":["On the deck","user"],"deck":["Your ship","terminal"],"booking":["First job","list"],
 "chart":["Flight plan","chart"],"flight":["At the helm","launch"],"approach":["Approach","pad"],
 "receipt":["Delivery","cargo"],"shore":["Island survey","chart"],"scanner":["Discoveries","scan"],
 "sample":["Island survey","bag"],"hold":["Island survey","work"],"finish":["Voyage report","course"]}
var progress:=Progress.new()
var story:=preload("return_flight.gd").new()
var payday:=preload("payday_log.gd").new()
var coach
var ship
var lot:=""
var local_cargo:=""
var sample:=""
var reading:=""
var recipe_seen:=false
var target:=-1
var paid:=""
# The display line is never evidence. Keep the confirmed order for this run.
var _delivery:Dictionary={}
var first_report:Dictionary={}
var settled:=0.
var service_stop:=-1

func setup(owner) -> void:
 coach=owner;ship=coach.ship;story.coach=owner
 progress.setup(owner)
 payday.setup(owner)
 # Both readers need the same proof, including when the guide is hidden.
 # Otherwise a rejected event could come back via the saved first job.
 ship.computer.freight.delivered.connect(_paid)

func good(sku:String)->String:
 return payday.study_name({"id":sku})

func text(source:String) -> String:
 return L.t(source,"voyage") if ship.desktop_input else source

func font() -> Font:
 return L.font_for(L.current()) if ship.desktop_input else ThemeDB.fallback_font

func clear_receipts() -> void:
 lot="";local_cargo="";sample="";reading="";recipe_seen=false;target=-1;paid="";service_stop=-1
 _delivery={}

func remember_completion() -> void:
 # Keep one local, read-only result when the player starts a practice run.
 # It is never used by the coach, dispatch, inventory or account checkpoint.
 if progress.decision=="complete" and first_report.is_empty():
  first_report={"receipt":paid,"sample":sample,"reading":reading,"recipe_seen":recipe_seen}

func reset(data:Dictionary) -> void:
 clear_receipts()
 progress.reset(data)
 first_report={}
 var original=data.get("first_report")
 if progress.decision!="unset" and original is Dictionary and original.get("receipt") is String and original.receipt.length()<=256:
  var picked:String=original.sample if original.get("sample") is String and ship.kit.Catalogue.product(original.sample)!="" else ""
  first_report={"receipt":original.receipt,"sample":picked,"recipe_seen":picked!="" and original.get("recipe_seen")==true,
   "reading":original.reading if picked=="" and _has_scan(original.get("reading")) else ""}
 if progress.decision=="started" or (progress.decision=="complete" and progress.chapter=="finish"):
  if not progress.field_only:
   if data.get("lot") is String and data.get("local_cargo") is String:
    lot=data.lot;local_cargo=data.local_cargo
  # Only an archived report is read as text. Resume reconstructs payment
  # from the original order or the captain's filed Payday receipt.
  if progress.decision=="complete" and not progress.field_only and data.get("receipt") is String and data.receipt.length()<=256:
   paid=data.receipt
  if progress.chapter in ["hold","finish"] and data.get("sample") is String and ship.kit.Catalogue.product(data.sample)!="":
   sample=data.sample
   recipe_seen=progress.chapter=="finish" and data.get("recipe_seen")==true
  if progress.chapter=="finish" and sample=="":
   # Only the actual selection can enter a completed report.
   if _has_scan(data.get("reading")):reading=data.reading

func _checkpoint_data() -> Dictionary:
 if progress.decision=="unset":return {}
 # Local receipt text is for the debrief only. It is never sent as proof of delivery.
 var data:=progress.snapshot()
 if lot!="":data.lot=lot;data.local_cargo=local_cargo
 if paid!="":data.receipt=paid
 if sample!="":data.sample=sample;data.recipe_seen=recipe_seen
 if reading!="":data.reading=reading
 if not first_report.is_empty():data.first_report=first_report
 return data

func save(file:ConfigFile) -> void:
 if progress.decision!="unset":file.set_value("training","voyage",_checkpoint_data())

func safe_deck() -> bool:
 var f=ship.flight
 var a=f.avionics
 return ship._free_look() and not ship.outside and not ship.walker.seated and not ship.quick.visible and not ship.editing and not ship.riding and not ship.eva.active and not ship.fighter.active and not ship.crew.bridge.guest and not f.remote_helm and not ship.crew.panel.camera_view and not (ship.harbour.active or ship.frontier.active) and not ship.comms.visible and not is_instance_valid(ship.leisure) and f.mode==f.Mode.BERTH and not f.autopilot.active() and a.incoming<=0 and not a.raid.active(a) and a.disabled_time<=0 and a.charge<=0 and a.transit<=0

func poll() -> void:
 # A flight is a private journal choice, never a welcome from the old
 # training service. Even an immediate departure retains the original.
 story.recover()
 progress.poll()

func caption() -> String:
 var verb:="First voyage"
 if progress.decision=="started":verb="Resume voyage"
 elif progress.decision=="complete":verb="Replay voyage"
 var id:String=progress.chapter if progress.decision=="started" else "booking"
 return "%s    ·    %s"%[text(verb),text(TITLES[id][0])]

func has_passage() -> bool:
 var w=ship.flight.avionics.world
 var m:Dictionary=w.record.memories
 return w.replays.has(Orchard.CASE) or m.has("lead") or m.has("met")

func next_chapter() -> String:
 var w=ship.flight.avionics.world
 if not has_passage():return payday.brief()
 var m:=Orchard.journey(w)
 if m.has("thanks"):
  return Orchard.t(ship,"Nila invites you for apples by the canal.") if m.has("invited") else Orchard.t(ship,"Nila received the saplings")
 if m.has("later"):return story.text("Find “Two apple trees” under For later in the journal.")
 return Orchard.progress(ship,w,m)

func _open_choice() -> bool:
 return story.available() and progress.decision=="unset" and not has_passage() and _filed("delivery").is_empty() \
  and _filed("study").is_empty() and not _booking_pending() and ship.computer.freight.manifest().is_empty()

func work_choice() -> bool:
 return _open_choice() and _recorded_scan()=="" and _stock().is_empty()

func pending_report() -> bool:
 return _open_choice() and (_recorded_scan()!="" or not _stock().is_empty())

func reading_hint(key:String) -> String:
 if ship.outside:return text("Back on board, send Dr. Neri the scan of %s.")%good(key)
 return text("Dr. Neri can use your scan of %s. No sample needed.")%good(key)

func start(survey:=false) -> bool:
 if not story.available() or (coach.lesson!="" and not coach.voyage):return false
 if coach.voyage:return survey_only() if survey else true
 if survey and not _open_choice():return false
 if not story.capture():return false
 var before:=_checkpoint_data()
 var confirmed:=_delivery
 var previous:Dictionary=story.record
 var resume:=progress.decision=="started"
 if not resume:
  remember_completion()
  clear_receipts()
 var field:bool=progress.field_only if resume else survey
 var id:String=progress.chapter if resume else ("chart" if field else "booking")
 var n:int=progress.step if resume else 0
 var held:Dictionary=ship.computer.freight.manifest()
 # A filed first job can predate the signal. A replay keeps its own order
 # and an explicitly submitted reading survives subsequent discoveries.
 if payday.check_home and first_report.is_empty():payday.restore_home()
 var submitted:bool=resume and id=="finish" and field and verified(true)
 var study_first:bool=lot=="" and payday.facts.get("first")=="study" and not _filed("study").is_empty()
 if submitted or (study_first and _select_study()):
  field=true;id="finish";n=0
 elif (resume and verified(false)) or _recover_delivery():
  field=false;id="finish";n=0
 elif not held.is_empty():
  clear_receipts()
  field=false;id=_watch_order(held);n=0
 elif not _booking_pending() and lot=="" and (field or first_report.is_empty()) and _select_study():
  field=true;id="finish";n=0
 elif id in ["finish","shore","scanner","sample","hold"] or (lot!="" and not _booking_pending()):
  # A cancelled order or stale selection leaves a usable choice.
  field=field or id in ["shore","scanner","sample","hold"]
  clear_receipts()
  id="chart" if field else "booking";n=0
 if previous.heard and previous.phase!="complete":story.record=previous.merged({"phase":"active"},true)
 if not progress.mark("started",id,n,field,true):
  story.record=previous
  reset(before)
  if resume and not confirmed.is_empty():_accept_delivery(confirmed)
  return false
 story.silence()
 coach.stop()
 coach.voyage=true
 enter(id,n)
 return true

func enter(id:String,n:=0) -> void:
 if not coach.voyage or not story.available() or id not in Progress.STAGES:return
 if id in ["walk","deck"]:id="booking";n=0
 elif id=="flight":id="approach";n=0
 elif id in ["sample","hold"]:id="scanner";n=0
 if id=="finish":
  if can_finish_scan() and sample=="" and reading=="" and _delivery.is_empty():reading=_recorded_scan()
  if not verified(_delivery.is_empty()):return
  target=-1;service_stop=-1
 settled=0.
 coach.lesson=id;coach.step=n;coach.destination=-1
 coach.origin=ship.flight.avionics.sector
 coach.cue=[];coach.hide();coach.seen_scan=""
 coach._checkpoint()
 checkpoint()

func checkpoint() -> void:
 if not coach.voyage or not story.available():return
 var id:String=coach.lesson
 if id not in Progress.STAGES:return
 var n:int=clampi(coach.step,0,Progress.STEPS[Progress.STAGES.find(id)]-1)
 var field:bool=_delivery.is_empty() if id=="finish" else progress.field_only
 if progress.decision!="started" or progress.chapter!=id or progress.step!=n or progress.field_only!=field:
  progress.mark("started",id,n,field)

func next() -> void:
 # Lesson counters can never turn a panel visit into a job or a discovery.
 if coach.lesson not in Progress.STAGES:return
 coach.step=mini(coach.step,Progress.STEPS[Progress.STAGES.find(coach.lesson)]-1)
 coach._checkpoint()
 checkpoint()

func _filed(kind:String) -> Dictionary:
 var row:Dictionary=payday.facts.get(kind,{})
 if row.is_empty() or row.get("call")!=story.callsign():return {}
 # A replay cannot borrow the first report. Its own first-ever delivery
 # can still be recovered after a survey, by its exact checkpointed ID.
 if not first_report.is_empty() and (kind!="delivery" or first_report.receipt!="" or row.id!=lot):return {}
 if kind=="delivery":
  if row.fee<=0 or row.cargo.is_empty():return {}
  if not row.shared:
   var w=ship.flight.avionics.world
   var cargo:Dictionary=w.supply.lots.get(row.id,{})
   if not cargo.is_empty() and (cargo.carrier!=w.CAPTAIN or cargo.source!=row.source or cargo.dest!=row.dest \
    or cargo.units!=row.units or w.product_name(row.source,cargo.good)!=row.cargo):return {}
   for entry:Dictionary in w.deliveries:
    if entry.family!="freight" or entry.id!=row.id:continue
    if entry.source!=row.source or entry.dest!=row.dest or entry.units!=row.units or entry.get("paid",0)!=row.fee:return {}
    break
 return row

func _local_delivery(id:String) -> Dictionary:
 # The home commits before the training file. Match the carrier as well as
 # the order. Fuel and some supplies have only a short-lived port receipt.
 var w=ship.flight.avionics.world
 for row:Dictionary in w.deliveries:
  if row.family!="freight" or row.id!=id or row.get("paid",0)<=0:continue
  var cargo:Dictionary=w.supply.lots.get(id,{})
  if cargo.is_empty():
   var receipts:Array=w.freight_receipts.filter(func(item):return payday.matches_delivery(w,row,item))
   if receipts.size()!=1:return {}
   cargo=receipts[0]
  elif not payday.matches_delivery(w,row,cargo):return {}
  return {"id":id,"source":row.source,"dest":row.dest,"units":row.units,"fee":row.paid,
   "cargo":w.product_name(row.source,cargo.good),"shared":false,"call":story.callsign()}
 return {}

func _accept_delivery(row:Dictionary) -> bool:
 if row.is_empty() or row.fee<=0 or row.units<1 or row.cargo.is_empty() or row.id.is_empty():return false
 if lot!="" and (row.id!=lot or row.shared!=(local_cargo=="") or (not row.shared and row.cargo!=local_cargo)):return false
 _delivery=row.duplicate()
 lot=row.id;local_cargo="" if row.shared else row.cargo
 paid="%d × %s   ·   +%d credits"%[row.units,row.cargo,row.fee]
 reading="";sample="";recipe_seen=false;target=-1
 return true

func _recover_delivery() -> bool:
 if not story.available():return false
 var filed:=_filed("delivery")
 if lot!="" and local_cargo!="":
  var local:=_local_delivery(lot)
  if not local.is_empty():return _accept_delivery(local)
 # The first personal receipt outlives both rolling port logs. A vanished
 # network order, an unpaid offer or a formatted string is never a receipt.
 return _accept_delivery(filed)

func _paid(pilot:String,shipment:Dictionary) -> void:
 if pilot!=coach.pilot or not story.available():return
 if not shipment.has_all(["id","stage","units","fee","cargo","source","dest","shared"]) or shipment.stage!=2:return
 if not shipment.id is String or shipment.id=="" or not shipment.cargo is String or shipment.cargo=="":return
 if not shipment.shared is bool or shipment.units<1 or shipment.fee<=0:return
 var pc=ship.computer
 if shipment.shared:
  # The dispatcher emits synchronously, before replacing its old manifest.
  var feed=pc.captain_freight
  if not pc.use_shared_freight() or feed.profile!=pilot or feed.submitted_lot!=shipment.id or feed.expected_stage!=3:return
  if feed.account_enabled() and feed.account_id!=ship.store.pilot.actor:return
  if pc.freight.network(feed.active)!=shipment:return
 else:
  var local:=_local_delivery(shipment.id)
  if local.is_empty():return
  for key in ["source","dest","units","fee","cargo"]:
   if local[key]!=shipment[key]:return
 payday.received(pilot,shipment)
 if progress.decision!="started" or progress.chapter=="finish":return
 if not _accept_delivery(shipment):return
 if coach.voyage:enter("finish")
 else:progress.mark("started","finish")

func _booking_pending() -> bool:
 return ship.computer.captain_freight.writing or ship.instruments.radio.pending=="freight"

func _missing_board() -> bool:
 var slots=ship.flight.avionics.world.devices
 return not slots.online() and ship.store.personal_modules.get(slots.MATRIX,0)<1

func _reservation_hint(held:Dictionary) -> String:
 if held.shared:return text("No compression module. At a port, open Freight exchange and choose Release reservation.")
 return text("No compression module. To release the reservation, open the freight job in the Journal and choose Abandon.")

func survey_allowed() -> bool:
 if not coach.voyage or not story.available() or progress.field_only:return false
 if coach.lesson not in ["booking","chart","approach","receipt"]:return false
 return ship.computer.freight.manifest().is_empty() and not _booking_pending()

# Use the actual menu actions. A pending booking or a real load takes
# precedence, even if the player opened the guide before dispatch replied.
func alternative() -> String:
 if survey_allowed():return text(SURVEY)
 if can_finish_scan():return text(READING)
 return ""

func survey_only() -> bool:
 if not survey_allowed():return false
 var next_id:="shore" if _recorded_scan()!="" else "chart"
 var old_lot:=lot
 var old_cargo:=local_cargo
 lot="";local_cargo=""
 if not progress.mark("started",next_id,0,true,true):
  lot=old_lot;local_cargo=old_cargo
  return false
 target=-1
 enter(next_id)
 return true

func _busy() -> bool:
 return ship.walker.helm_transfer.active or ship.eva.active or ship.fighter.active or ship.rover.driving or ship.editing or ship.fitting.active or ship.galley.visible or ship.riding or is_instance_valid(ship.leisure) or ship.survey.visible or ship.garden.active or ship.mine.active or ship.fishing.phase!=ship.fishing.Phase.AWAY or ship.crew.bridge.guest or ship.crew.seat or ship.flight.remote_helm or (ship.harbour.active or ship.frontier.active) or ship.comms.visible

func update(dt:float) -> void:
 if not coach.voyage or not story.available() or _busy():coach.hide();return
 service_stop=-1
 var pc=ship.computer
 if coach.lesson=="finish":
  _report(dt)
  return
 if pc.visible and pc.splitter.visible:
  coach.hide();return
 # A delayed dispatch reply outranks an unsubmitted survey. A finished
 # job, on the other hand, never takes control of a second booking.
 if _booking_pending():
  coach._hint("","Checking dispatch","We’re waiting for the station’s reply about the freight.");return
 var held:Dictionary=pc.freight.manifest()
 if not held.is_empty() and progress.field_only:
  clear_receipts()
  var stage:=_watch_order(held)
  progress.mark("started",stage)
  enter(stage)
 if held.is_empty() and lot=="" and (progress.field_only or first_report.is_empty()):
  if ship.outside and can_finish_scan():
   target=-1
   coach._hint("",reading_hint(_recorded_scan()),text("Scan saved. Head back now or stay and collect a sample."))
   return
  if _select_study():
   enter("finish")
   if ship.fabricator.visible:_hold()
   return
 if coach.lesson in ["booking","chart","approach","receipt"]:_trip()
 elif coach.lesson in ["shore","scanner","sample","hold"]:_field()
 checkpoint()

func ready_to_file() -> bool:
 return coach.voyage and coach.lesson=="finish" and not _busy() and not coach._covered() \
  and not _booking_pending() and safe_deck()

func _report(dt:float) -> void:
 if ship.fabricator.visible:
  _hold();coach.hide();return
 if not verified(progress.field_only):
  clear_receipts()
  enter("chart" if progress.field_only else "booking")
  return
 if not ready_to_file():
  if settled>0.:settled=0.
  if coach._covered():coach.hide()
  elif ship.outside:coach._hint("",text("To file your voyage report, return to the deck while docked."),description())
  elif ship.flight.mode!=ship.flight.Mode.BERTH:_return_to_port()
  else:coach._hint("",description(),text("To file your voyage report, return to the deck while docked."))
  return
 coach.hide()
 settled+=dt
 if settled<.3:return
 # Retry the same observation, never a payment, collection or navigation.
 settled=-2.
 if progress.field_only:
  var key:=sample if sample!="" else reading
  payday.field(key)
  var study:Dictionary=payday.facts.get("study",{})
  if study.is_empty() or (study.id==key and sample!="" and not study.sample):return
 elif payday.deferred.has("delivery"):
  payday.note("delivery",payday.deferred.delivery)
  if payday.deferred.has("delivery"):return
 if progress.mark("complete","finish",0,progress.field_only):coach.stop()

func course_selected(id:int) -> void:
 if coach.voyage and coach.lesson=="chart" and id==target and story.available():
  enter("approach")

func _return_to_port(service_only:=false) -> bool:
 var f=ship.flight
 var a=f.avionics
 var dock:int=a.arrival_target if a.route>=0 else a.target
 if f.mode==f.Mode.LANDING:dock=f.Regions.BERTH_CONTACT[f.destination]
 elif dock not in f.Regions.BERTH_CONTACT or (not f.autopilot.service_port(f,dock) and (service_only or ship.computer.freight.cost_to(dock)>a.fuel)):
  dock=f.autopilot.nearest_service(f)
 if dock<0:return false
 if service_only:
  service_stop=dock
  coach._hint("",text("Fuel at %s")%a.CATALOG[dock].name,story.text("Use the splitter below deck or fly on thrusters to %s for fuel. A dock shift can cover the cost.")%a.CATALOG[dock].name)
 else:coach._hint("",text("Report at any landing pad"),description())
 return true

func _short_of_fuel(id:int) -> bool:
 var f=ship.flight
 var a=f.avionics
 if id<0 or f.mode not in [f.Mode.BERTH,f.Mode.FLYING] or a.transit>0. or a.charge>0. or f.autopilot.active():return false
 if f.autopilot.service_port(f,id):return false
 return a.fuel<ship.computer.freight.cost_to(id)

func _fuel_help(id:int) -> bool:
 if not _short_of_fuel(id):return false
 var f=ship.flight
 var pc=ship.computer
 if not f.autopilot.service_port(f,pc.freight_port()) and _return_to_port(true):return true
 _refuel(pc.freight.cost_to(id))
 return true

func _refuel(needed:int) -> void:
 var fuel:=text("%.0f fuel aboard · %d needed")%[ship.flight.avionics.fuel,needed]
 coach._hint("",story.text("Refuel at the helm or use the splitter below."),text("%s. No credits to refuel? Check for a dock shift.")%fuel)

# Use the same funded, reachable offers as the mission desk. A suggestion
# never reserves a pallet, selects a destination or changes the journal pin.
func _offer(preview:=false) -> Dictionary:
 var pc=ship.computer
 var w=ship.flight.avionics.world
 var port:int=pc.freight_port()
 if port<0 or pc.visiting() or ship.crew.bridge.guest or ship.flight.remote_helm or w.trade_office.aboard():return {}
 if pc.use_shared_freight():return pc.freight.shared_offer(preview)
 var choices:=[]
 for job:Dictionary in w.jobs.values():
  if job.phase!="open" or job.source!=port or job.has("manifest") or job.has("lines"):continue
  choices.append(pc.freight.local(job))
 return pc.freight.recommend(choices,preview)

func proposal() -> Dictionary:
 if not story.available() or _booking_pending() or not ship.computer.freight.manifest().is_empty():return {}
 if progress.decision=="complete" or progress.chapter=="finish" or progress.field_only:return {}
 if progress.decision=="unset" and not work_choice():return {}
 return _offer(true)

func _terms(order:Dictionary) -> String:
 var request:String=payday.forecast(order,true)
 return request+" · "+payday.offer_status({"shipment":order})

func _trip() -> void:
 var pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 var held:Dictionary=pc.freight.manifest()
 var port:int=pc.freight_port()
 if held.is_empty():
  if progress.field_only:
   _field();return
  if pc.use_shared_freight() and not pc.captain_freight.ready_manifest:
   coach._hint("","Checking dispatch","The freight list hasn’t come in yet. You can start an island survey in the meantime.");return
  var cancelled:=lot!=""
  lot="";local_cargo="";target=-1
  if coach.lesson!="booking":enter("booking")
  elif cancelled:progress.mark("started","booking")
  if f.mode!=f.Mode.BERTH or a.route>=0 or f.autopilot.active() or pc.captain_freight.service.get("status")=="active":
   coach.hide();return
  if not a.world.devices.online():
   var quote:=_offer(true)
   if quote.is_empty():coach._hint("","Cargo offline",description())
   else:coach._hint("",payday.route_label(quote),_terms(quote),false,story.text("Fit the compression module in the hold."))
   return
  var offer:=_offer()
  if offer.is_empty():coach._hint("","No short haul here",text("Another port might have freight. Or you could survey an island for Dr. Neri."))
  else:coach._hint("",payday.route_label(offer),_terms(offer))
  return
 var changed:bool=held.id!=lot or held.shared!=(local_cargo=="")
 var id:=_watch_order(held)
 if coach.lesson!=id:enter(id)
 elif changed:progress.mark("started",id,coach.step)
 if held.stage==1 and not a.world.devices.online():
  coach._hint("","Cargo offline",description());return
 if held.stage==2 and port==target:
  _unload(held);return
 if port!=target and _fuel_help(target):return
 coach._hint("",payday.route_note(held),_terms(held))

func _watch_order(held:Dictionary) -> String:
 lot=held.id;local_cargo="" if held.shared else held.cargo
 target=ship.computer.freight.destination(held)
 if held.stage==1:return "booking"
 if ship.computer.freight_port()==target:return "receipt"
 return "approach" if _plotted() else "chart"

func _plotted() -> bool:
 var f=ship.flight
 var a=f.avionics
 return target>=0 and f.autopilot.mark_sector<0 and (a.arrival_target if a.route>=0 else a.target)==target

func _unload(held:Dictionary) -> void:
 # Even a ship with a missing board can hand over its sealed load.
 coach._hint("",payday.route_note(held),_terms(held))

func _stock() -> Array:
 var held:=[]
 for group:Dictionary in [ship.store.botany,ship.store.ore]:
  for sku in group:
   if not group[sku].days.is_empty():held.append(sku)
 # The connection can switch pilots before the workshop cache is replaced.
 # Use the same ownership check as the locker and the refinery.
 var player:String=ship.sample_player()
 if player!="" and ship.store.pilot and player==ship.store.pilot.actor:
  for row in ship.avatar_client.inventory.get("stock",[]):
   if int(row.units)<=0 or row.sku in held:continue
   if (row.kind=="ore" and row.sku in ship.mine.ORES) or (row.kind=="botanical" and row.sku in ship.garden.PLANTS):held.append(row.sku)
 return held

func _specimens(site:int) -> Array:
 var keys:=[]
 if site in ship.garden.SITES:keys.append(ship.garden.PLANTS[ship.garden.SITES[site]])
 if site in ship.mine.SITES:keys.append(ship.mine.ORES[ship.mine.SITES[site]])
 # Table Isle and Cinder Garden each have both. A scan of the vein
 # must not lead back to the flower bed just because it is listed first.
 if keys.size()>1 and (ship.store.last_scan==keys.back() or (not ship.kit.known(keys.front()) and ship.kit.known(keys.back()))):keys.reverse()
 return keys

func _harvested(sku:String) -> bool:
 var today:int=ship.garden.today()
 var stock:Dictionary=ship.store.field_cargo(sku).get(sku,{})
 return int(stock.get("last",-1))==today or stock.get("days",[]).any(func(day):return int(day)==today)

func _patch(site:int) -> String:
 for sku:String in _specimens(site):
  if not _harvested(sku):return sku
 return ""

func _island(check_fuel:=true,scan_only:=false) -> int:
 var f=ship.flight
 var a=f.avionics
 var best:=-1
 var nearest:=INF
 var site:int=ship.visit_berth()
 if f.mode==f.Mode.BERTH and site>=0 and (_patch(site)!="" or (scan_only and not _specimens(site).is_empty())):return f.Regions.BERTH_CONTACT[site]
 # Respect a real destination selected in another region. A gate, a school
 # specimen and an island's trade goods are not field scanner targets.
 var plotted:int=a.arrival_target if a.route>=0 else a.target
 if f.autopilot.mark_sector<0 and plotted in f.Regions.BERTH_CONTACT:
  var chosen:int=a.CATALOG[plotted].site
  if (not check_fuel or ship.computer.freight.cost_to(plotted)<=a.fuel) and (_patch(chosen)!="" or (scan_only and not _specimens(chosen).is_empty())):
   return plotted
 for berth in ship.garden.SITES.keys()+ship.mine.SITES.keys():
  var id:int=f.Regions.BERTH_CONTACT[berth]
  if a.CATALOG[id].sector!=a.sector or (not scan_only and _patch(berth)==""):continue
  if check_fuel and ship.computer.freight.cost_to(id)>a.fuel:continue
  var distance:float=a.range_to(id)
  if distance<nearest:nearest=distance;best=id
 if best>=0:return best
 # Nearshore has no authorised garden or ore bed. The real sunbell at
 # Echo Orchard shares a shore with Reed pier. This suggestion is read-only.
 var orchard:Dictionary=a.CATALOG[Orchard.ORCHARD]
 if orchard.sector==a.sector or a.Regions.passage(a.sector,orchard.sector).is_empty():return -1
 if _specimens(orchard.site).is_empty() or (not scan_only and _patch(orchard.site)==""):return -1
 if check_fuel and ship.computer.freight.cost_to(Orchard.ORCHARD)>a.fuel:return -1
 return Orchard.ORCHARD

func _no_patch() -> void:
 target=-1
 var island:=_island(false,true)
 if island>=0 and _fuel_help(island):return
 coach._hint("","No local samples in range",text("Dr. Neri can use scans from any island. Even a mined-out vein will do."))

func _scan_here() -> void:
 var sku:=_patch(ship.visit_berth())
 var goal:=text("Dr. Neri can use scans from any island. Even a mined-out vein will do.")
 if sku!="":goal=text("Scan %s for Dr. Neri")%good(sku)
 coach._hint("",goal,text("A scan or a sample will do. Whatever you collect is yours to keep."))

func _field() -> void:
 var f=ship.flight
 var site:int=ship.visit_berth()
 if f.mode==f.Mode.BERTH and not _specimens(site).is_empty():
  target=f.Regions.BERTH_CONTACT[site]
  var id:="scanner" if ship.outside else "shore"
  if coach.lesson!=id:enter(id)
  _scan_here()
  return
 # An exhausted patch is still a scanner target. A voluntary diversion
 # to any other survey site is just as good as the suggested one.
 target=_island(true,true)
 if target<0:_no_patch();return
 var leg:="approach" if _plotted() else "chart"
 if coach.lesson!=leg:enter(leg)
 if _fuel_help(target):return
 var port:String=f.avionics.CATALOG[target].name
 coach._hint("",text("Survey for Dr. Neri · %s")%port,_survey_description())

func _offline() -> bool:
 var devices=ship.flight.avionics.world.devices
 return not devices.online() or not devices.online("refinery")

func _has_scan(key:Variant) -> bool:
 return key is String and key!="" and payday.has_reading(key)

func _recorded_scan() -> String:
 var store=ship.store
 var filed:=_filed("study")
 if _has_scan(filed.get("id")):return filed.id
 if _has_scan(store.last_scan):return store.last_scan
 for key in store.field_scans:
  if _has_scan(key):return key
 return ship.hare.SKU if _has_scan(ship.hare.SKU) else ""

func _recorded_sample(key:String) -> bool:
 if key=="":return false
 if payday.has_sample(key):return true
 # Only a filed collection can outlive its stock.
 var filed:=_filed("study")
 return filed.get("id")==key and filed.sample and payday.recorded_sample(key)

func _select_study() -> bool:
 var filed:=_filed("study")
 var picked:String=sample
 if filed.get("sample",false):picked=filed.id
 if not _recorded_sample(picked):
  picked=""
  if filed.is_empty():
   var stock:=_stock()
   if not stock.is_empty():picked=ship.store.last_scan if ship.store.last_scan in stock else stock[0]
 var scan:="" if picked!="" else _recorded_scan()
 if picked=="" and scan=="":return false
 if sample!=picked:recipe_seen=false
 lot="";local_cargo="";paid="";_delivery={}
 sample=picked;reading=scan
 return true

func verified(field:bool) -> bool:
 if not story.available():return false
 if not field:return not _delivery.is_empty() and _delivery.id==lot and _delivery.fee>0
 if not _delivery.is_empty() or lot!="":return false
 return _recorded_sample(sample) if sample!="" else _has_scan(reading)

func can_finish_scan() -> bool:
 if not coach.voyage or not story.available() or not progress.field_only:return false
 if coach.lesson not in ["chart","approach","scanner","sample","shore","hold"]:return false
 return not _booking_pending() and ship.computer.freight.manifest().is_empty() and _recorded_scan()!=""

# Observe only the page the captain actually opened. A queue, a different
# sample or an unvisited recipe cannot add a preview to the report.
func _hold() -> void:
 var fab=ship.fabricator
 if recipe_seen or sample=="" or not fab.visible or not fab.processor:return
 if fab.page!=int(sample in ship.garden.PLANTS) or fab.sample_sku()!=sample:return
 if payday.has_sample(sample):recipe_seen=true

func _survey_description() -> String:
 var f=ship.flight
 var a=f.avionics
 var goal:=_island(false,true)
 if _short_of_fuel(goal):
  var port:int=f.autopilot.nearest_service(f)
  if f.autopilot.service_port(f,ship.computer.freight_port()) or port<0:
   return story.text("Refuel at the helm or use the splitter below.")
  var station:String=a.CATALOG[port].name
  if ship.desktop_input:station=L.t(station,"school-map")
  return story.text("Use the splitter below deck or fly on thrusters to %s for fuel. A dock shift can cover the cost.")%station
 if goal>=0 and ship.passage_site()!=goal:
  return story.text("%s · %s. Scan a find and come back aboard. No compression module needed.")%[a.CATALOG[goal].name,f.autopilot.cost_line(f,goal)]
 return story.text("Scan a find on the island. Back aboard, send the reading to Dr. Neri. You can leave the specimen where it is.")

func description() -> String:
 if progress.decision=="complete" or (progress.decision=="unset" and has_passage()):return next_chapter()
 if progress.chapter=="finish":
  if progress.field_only:
   var key:=sample if sample!="" else reading
   if key!="":return text("Report for Dr. Neri · %s")%good(key)
  elif not _delivery.is_empty():
   var filed:=_filed("delivery")
   if filed.get("id")==lot and filed.shared==_delivery.shared:
    return receipt()+" · "+payday.received_note(filed.dest,true)
   return receipt()
  return text("To file your voyage report, return to the deck while docked.")
 if progress.decision=="unset" and (not _filed("study").is_empty() or not _filed("delivery").is_empty()):
  return payday.brief()
 if _open_choice():
  var stock:=_stock()
  if not stock.is_empty():return text("Report for Dr. Neri · %s")%good(ship.store.last_scan if ship.store.last_scan in stock else stock[0])
  var scan:=_recorded_scan()
  if scan!="":return reading_hint(scan)
 if _booking_pending():return text("We’re waiting for the station’s reply about the freight.")
 var pc=ship.computer
 var held:Dictionary=pc.freight.manifest()
 var slots=ship.flight.avionics.world.devices
 if held.get("stage")==1 and _missing_board():return _reservation_hint(held)
 if not held.is_empty() and (held.stage==2 or slots.online()):
  return payday.route_note(held)+" "+_terms(held)
 if progress.field_only and held.is_empty():
  var scan:=_recorded_scan()
  if scan!="":return reading_hint(scan)
  return _survey_description()
 if not slots.online():
  var reason:String=slots.blocked(ship)
  if reason!="":return text(reason)
  return text("For deliveries, fit the compression module in the hold below deck. You can survey an island without it.") if held.is_empty() else text("For deliveries, fit a compression module at Cargo Hold on the lower deck.")
 if pc.use_shared_freight() and not pc.captain_freight.ready_manifest:
  return text("The freight list hasn’t come in yet. You can start an island survey in the meantime.")
 var offer:=_offer()
 return _terms(offer) if not offer.is_empty() else text("Another port might have freight. Or you could survey an island for Dr. Neri.")

# The original English receipt remains the save value. Rebuild the displayed
# line only from matching signed freight data, never from simulated stock.
func receipt()->String:
 return _receipt(paid)

func _receipt(value:String)->String:
 var lot_info:Dictionary=_delivery if value==paid and not _delivery.is_empty() else payday.facts.get("delivery",{})
 if lot_info.is_empty():return value
 var template:="%d × %s   ·   +%d credits"
 if value!=template%[lot_info.units,lot_info.cargo,lot_info.fee]:return value
 return text(template)%[lot_info.units,payday.t(lot_info.cargo),lot_info.fee]

func results(history:=false) -> Array:
 if history and first_report.is_empty() and progress.decision!="complete":return []
 var record:Dictionary=first_report if history else {}
 var delivery:String=record.get("receipt",paid)
 var collected:String=record.get("sample",sample)
 var scan:String=record.get("reading",reading)
 var rows:=[]
 if delivery!="":rows.append(["cargo","DELIVERED",_receipt(delivery)])
 if collected!="":
  rows.append(["sample","COLLECTED",good(collected)])
  if record.get("recipe_seen",recipe_seen):
   var product:String=ship.kit.Catalogue.product(collected)
   rows.append(["cartridge","RECIPE PREVIEW",text("%s cartridge")%preload("shore_text.gd").product(ship,product)])
 elif scan!="":
  rows.append(["scan","DISCOVERY",good(scan)])
 return rows

# A temporary waypoint for the existing HUD. Dropping the guide reveals the
# captain's own journal pin again, without editing either it or the course.
func waypoint()->Dictionary:
 if not coach.voyage or not story.available() or _busy() or _booking_pending():return {}
 var pc=ship.computer
 var held:Dictionary=pc.freight.manifest()
 var pin:String=ship.store.tracked_job
 # Yield to an unrelated pin. Untracking a load must also hide its guide.
 if pin!="" and (held.is_empty() or pin!=ship.job_tracker.Entries.freight(ship,held).key):return {}
 if pin=="" and not held.is_empty():return {}
 var row:={"key":"guide/"+coach.lesson,"goal":-1}
 if coach.lesson=="finish" or can_finish_scan():
  if not ship.outside or pin!="":return {}
  row.station="dock_lift"
 elif service_stop>=0:
  row.goal=service_stop
 elif progress.field_only:
  if not held.is_empty() or target<0:return {}
  row.goal=target
  if target==ship.passage_site():
   var sku:=_patch(ship.visit_berth())
   if sku!="":row.sample=sku
 elif not ship.flight.avionics.world.devices.online() and held.get("stage")!=2:
  if _missing_board():return {}
  row.station="cargo-slot"
 elif not held.is_empty():
  row.goal=pc.freight.destination(held)
  row.lot=held.id
 else:
  if ship.flight.mode!=ship.flight.Mode.BERTH or ship.flight.avionics.route>=0 or pc.captain_freight.service.get("status")=="active":return {}
  row.station="pilot"
 return row
