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
 "sample":["Gather a sample","bag"],"hold":["Cargo & recipes","work"],"finish":["Next stop","course"]}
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
var first_report:Dictionary={}
var settled:=0.
var service_stop:=-1

func setup(owner) -> void:
 coach=owner;ship=coach.ship;story.coach=owner
 progress.setup(owner)
 payday.setup(owner)
 ship.computer.freight.delivered.connect(_paid)

func good(sku:String)->String:
 return L.t(sku.capitalize(),"goods") if ship.desktop_input else sku.capitalize()

func text(source:String) -> String:
 return L.t(source,"voyage") if ship.desktop_input else source

func font() -> Font:
 return L.font_for(L.current()) if ship.desktop_input else ThemeDB.fallback_font

func clear_receipts() -> void:
 lot="";local_cargo="";sample="";reading="";recipe_seen=false;target=-1;paid="";service_stop=-1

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
  if not progress.field_only and progress.chapter in ["chart","approach","receipt"]:
   if data.get("lot") is String and data.get("local_cargo") is String:
    lot=data.lot;local_cargo=data.local_cargo
  if progress.chapter in ["shore","scanner","sample","hold","finish"] and data.get("receipt") is String:
   paid=data.receipt
  if progress.chapter in ["hold","finish"] and data.get("sample") is String and ship.kit.Catalogue.product(data.sample)!="":
   sample=data.sample
   recipe_seen=progress.chapter=="finish" and data.get("recipe_seen",not progress.field_only)==true
  if progress.chapter=="finish" and sample=="":
   # Only the actual selection can enter a completed report.
   if _has_scan(data.get("reading")):reading=data.reading

func _checkpoint_data() -> Dictionary:
 if progress.decision=="unset":return {}
 # Local receipt text is for the debrief only. It is never sent as proof of delivery.
 var data:=progress.snapshot()
 if lot!="" and local_cargo!="":data.lot=lot;data.local_cargo=local_cargo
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
 return "%s    ·    %d / %d   %s"%[text(verb),Progress.STAGES.find(id)+1,Progress.STAGES.size(),text(TITLES[id][0])]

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

func work_choice() -> bool:
 return story.available() and progress.decision=="unset" and not has_passage() and not payday.facts.has("delivery") \
  and not payday.facts.has("study") and not _booking_pending() and ship.computer.freight.manifest().is_empty()

func start(survey:=false) -> bool:
 if not story.available() or (coach.lesson!="" and not coach.voyage):return false
 if coach.voyage:return survey_only() if survey else true
 if survey and not work_choice():return false
 if not story.capture():return false
 var before:=_checkpoint_data()
 var previous:Dictionary=story.record
 var resume:=progress.decision=="started"
 if not resume:
  remember_completion()
  clear_receipts()
 var field:bool=progress.field_only if resume else survey
 var id:String=progress.chapter if resume else ("chart" if field else "booking")
 var n:int=progress.step if resume else 0
 var held:Dictionary=ship.computer.freight.manifest()
 if held.is_empty():
  if _recover_delivery():
   id="shore";n=0
  elif progress.decision=="unset":
   # Work done while the message was put aside is still the first job.
   # Only the original personal log can stand in for a delivery.
   var receipt_info:Dictionary=payday.facts.get("delivery",{})
   if not receipt_info.is_empty():
    paid="%d × %s   ·   +%d credits"%[receipt_info.units,receipt_info.cargo,receipt_info.fee]
    id="shore"
   elif payday.facts.has("study"):
    field=true;id="shore"
  if field and id=="chart" and _recorded_scan()!="":id="shore";n=0
 elif field and id!="finish":
  field=false;id="booking";n=0
 if id=="finish" and sample=="" and reading=="":
  id="shore" if field or _stock().is_empty() else "hold";n=0
 if previous.heard and previous.phase!="complete":story.record=previous.merged({"phase":"active"},true)
 if not progress.mark("started",id,n,field,true):
  story.record=previous
  reset(before)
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
 if id=="finish" and coach.lesson!="":
  # A recipe/return carries an actual sample. The explicit scan action
  # may follow a lost or transferred cargo selection on the same frame.
  if can_finish_scan():
   sample="";recipe_seen=false;reading=_recorded_scan()
  elif coach.lesson!="hold" or sample=="":return
 settled=0.
 coach.lesson=id;coach.step=n;coach.destination=-1
 coach.origin=ship.flight.avionics.sector
 coach.cue=[];coach.hide();coach.seen_scan=""
 coach._checkpoint()
 checkpoint()

func checkpoint() -> void:
 if not coach.voyage or not story.available():return
 var id:String=coach.lesson
 var n:int=clampi(coach.step,0,Progress.STEPS[Progress.STAGES.find(id)]-1)
 if progress.decision!="started" or progress.chapter!=id or progress.step!=n:
  progress.mark("started",id,n,progress.field_only)

func next() -> void:
 if coach.step<Progress.STEPS[Progress.STAGES.find(coach.lesson)]:
  coach._checkpoint();checkpoint();return
 enter(Progress.STAGES[Progress.STAGES.find(coach.lesson)+1])

func _recover_delivery() -> bool:
 # Local freight commits the world before emitting delivered. An interruption
 # between the two saves leaves the exact loaded lot in the old checkpoint.
 # A missing network manifest or an unrelated old receipt proves nothing.
 if lot=="" or local_cargo=="":return false
 for row:Dictionary in ship.flight.avionics.world.deliveries:
  if row.family=="freight" and row.id==lot and row.get("paid",0)>0:
   paid="%d × %s   ·   +%d credits"%[row.units,local_cargo,row.paid]
   lot="";local_cargo="";target=-1
   return true
 return false

func _paid(pilot:String,shipment:Dictionary) -> void:
 if pilot!=coach.pilot or not story.available() or progress.decision!="started" or progress.field_only:return
 if progress.chapter not in ["booking","chart","approach","receipt"]:return
 if shipment.get("stage")!=2 or shipment.get("units",0)<1:return
 if lot!="" and lot!=shipment.id:return
 paid="%d × %s   ·   +%d credits"%[shipment.units,shipment.cargo,shipment.fee]
 lot="";local_cargo="";target=-1
 if coach.voyage:enter("shore")
 else:progress.mark("started","shore")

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
 if not story.available() or _busy():coach.hide();return
 var f=ship.flight
 var pc=ship.computer
 var w=ship.walker
 var id:String=coach.lesson
 service_stop=-1
 if pc.visible and pc.splitter.visible:
  coach.hide();return
 # A real booking can arrive after a survey was chosen while waiting for
 # the initial manifest, even after the pilot has already gone ashore.
 if progress.field_only and id in ["shore","scanner","sample","hold"]:
  if _booking_pending():
   coach._hint("…","Checking dispatch","Wait for the station to confirm your request.");return
  if not pc.freight.manifest().is_empty():
   clear_receipts();progress.field_only=false;enter("booking");return
 if id=="finish":
  if coach._compact():
   coach._hint(coach._back(),"Close the recipe" if ship.fabricator.visible else "Return to the deck","You can make the cartridge later. No need to spend a sample.");return
  if ship.quick.visible or ship.instruments.page!="":coach._close_panel();return
  if not safe_deck():
   if not coach.practice._inside():return
   if f.mode!=f.Mode.BERTH and _return_to_port():return
   if w.seated:coach._stand_hint()
   else:coach._hint(coach._pause_key(),"Review your voyage","Open the Journal when you are safely back on deck.")
   return
  # Let the camera spring arm settle after closing the workstation.
  settled+=dt
  if settled<.3:coach.hide();return
  payday.field(sample if sample!="" else reading)
  var previous:Dictionary=story.record.duplicate()
  story.finish()
  if not progress.mark("complete","finish",0,progress.field_only):
   story.record=previous;settled=-2.;return
  coach.stop();ship._pause(true);ship.menu.build("voyage_end");return
 if id=="hold":
  var selected:=sample
  var step:int=coach.step
  _hold()
  if coach.lesson=="hold":
   if selected!=sample and step==coach.step:coach._save()
   else:checkpoint()
  return
 if ship.fabricator.visible:coach.hide();return
 if id in ["booking","chart","approach","receipt"]:_trip()
 elif id in ["shore","scanner","sample"]:_field()
 checkpoint()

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
 if service_only:service_stop=dock
 coach.practice._travel(dock)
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
 if coach.practice._inside():_refuel(pc.freight.cost_to(id))
 return true

func _refuel(needed:int) -> void:
 var pc=ship.computer
 if pc.visible and pc.page==pc.MAINTENANCE:
  # The service desk owns the gauge sequence and the actual fuel quote.
  coach.hide();return
 if not ship.walker.seated and not coach._compact():
  coach._hint(coach._stations(),story.text("Refuel at the helm or use the splitter below."),story.text("The splitter uses your supplies. Check the yield before confirming."));return
 var fuel:=text("%.0f fuel aboard · %d needed")%[ship.flight.avionics.fuel,needed]
 var hint:=text("%s. Choose Refuel, or Dock shift if you have no credits.")%fuel
 var panel=pc.portal if pc.visible and pc.page==pc.SERVICES else ship.dock
 if panel.visible and "repair" in panel.keys:
  coach._hint(coach._accept() if panel.keys[panel.cursor]=="repair" else coach.practice._arrows(),panel._directory("Repair & refuel"),hint)
 elif pc.visible or ship.dock.visible:coach._hint(coach._back(),"Review port services",hint)
 elif ship.instruments.page!="":coach._close_panel()
 else:coach._hint(coach._stations() if coach.pad else coach._key(1,16,"M"),"Review port services",hint)

func _trip() -> void:
 var pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 var feed=pc.captain_freight
 var held:Dictionary=pc.freight.manifest()
 var stage:=int(held.get("stage",0))
 var port:int=pc.freight_port()
 if _booking_pending():
  coach._hint("…","Checking dispatch","Wait for the station to confirm your request.");return
 if pc.use_shared_freight() and not feed.ready_manifest and stage==0 and not progress.field_only:
  if f.mode==f.Mode.BERTH and not a.world.devices.online():
   coach.practice._fit_cargo();return
  coach._hint("…","Checking dispatch","Waiting for your freight list. You can start a survey while you wait.");return
 if stage>0:
  if progress.field_only:progress.mark("started","booking")
  if stage==1:
   lot="";local_cargo="";target=held.source
   if coach.lesson!="booking":enter("booking")
   if _missing_board():
    # Never release the reservation on the player's behalf. The local
    # journal and the carrier network have different confirmation paths.
    var key:String=coach._back() if pc.visible or ship.dock.visible else coach._pause_key()
    if held.shared and pc.visible and pc.page==pc.SHARED_FREIGHT:key=coach.practice._arrows()
    coach._hint(key,"Cargo offline",_reservation_hint(held));return
   coach.practice._contracts();return
  var changed:bool=lot!="" and lot!=held.id
  lot=held.id;local_cargo="" if held.shared else held.cargo;target=held.dest
  if port==target:
   if coach.lesson!="receipt":enter("receipt")
   # Only loading and reserving need a board. A returning captain with
   # a sealed pallet can use the regular dock handover even without it.
   if not a.world.devices.online():
    _unload(held);return
   coach.practice._contracts();return
  if changed or coach.lesson in ["booking","receipt"]:enter("chart")
 elif progress.field_only:
  # Follow the pilot to any usable landing site, including an island
  # chosen instead of the suggested destination.
  var site:int=ship.visit_berth()
  if f.mode==f.Mode.BERTH and not _specimens(site).is_empty():
   target=f.Regions.BERTH_CONTACT[site];enter("shore");return
  if target<0 or f.mode==f.Mode.BERTH:target=_island()
  if target<0:_no_patch();return
 else:
  lot="";local_cargo="";target=-1
  if coach.lesson!="booking":enter("booking")
  if (port<0 and f.mode!=f.Mode.BERTH) or a.route>=0 or f.autopilot.active() or feed.service.get("status")=="active":
   coach._hint(coach._pause_key(),"Keep your current trip","Finish your trip or use Training → Academy to practise without changing your route.");return
  coach.practice._contracts();return
 if _fuel_help(target):return
 if pc.visible or ship.dock.visible:
  if pc.visible and pc.page==pc.BOARD and pc.desk.has_shipment and pc.index>=0 and pc.index<pc.items.size() and pc.freight.journal_action(pc.items[pc.index]):
   coach._hint(coach._accept(),"Open journal",ship.beacons.text("Choose Route to plot a course to %s.")%str(a.CATALOG[target].name));return
  coach._hint(coach._back(),"Return to the helm",text("Next stop · %s. Check fuel in the atlas before launch.")%str(a.CATALOG[target].name));return
 if not coach.practice._inside():return
 if not ship.walker.seated:coach._visit("pilot","Cockpit","Take the helm to check fuel and destination.");return
 var plotted:bool=(a.arrival_target if a.route>=0 else a.target)==target and f.autopilot.mark_sector<0
 if f.mode==f.Mode.LANDING or f.autopilot.active() or (f.mode==f.Mode.FLYING and f.guiding_to_pad() and plotted):
  if coach.lesson!="approach":enter("approach")
 if coach.lesson=="chart":
  if plotted:enter("approach");return
  var needed:int=pc.freight.cost_to(target)
  var fuel:=text("%.0f fuel aboard · %d needed")%[a.fuel,needed]
  if a.fuel<needed and f.autopilot.service_port(f,target):
   fuel=text("Local station · Autopilot can use normal thrust")
  var hud=ship.instruments
  if hud.page=="":coach._hint(coach._chart(),text("Check %s")%str(a.CATALOG[target].name),text("%s. Open the atlas and verify your landing site.")%fuel)
  else:coach._plot(target)
  return
 if not plotted and f.mode!=f.Mode.LANDING:
  if a.transit>0. or a.charge>0. or f.autopilot.active():coach.hide();return
  coach._plot(target);return
 # Flight controls, docking and assistance were demonstrated in the trial.
 # Follow the actual passage without requiring manual takeover or a brake drill.
 coach._passage(target)

func _unload(held:Dictionary) -> void:
 var pc=ship.computer
 var dock=ship.dock
 var hint:String=ship.beacons.text("Open port services for freight.")
 if pc.visible:
  var row:Dictionary=pc.items[pc.index] if pc.index>=0 and pc.index<pc.items.size() else {}
  if row.get("shipment")==held and pc.action.visible and not pc.action.disabled:
   coach._hint(coach._accept(),pc.action.text,hint)
  else:coach._hint(coach._back(),"Return to the helm",hint)
 elif dock.visible and "freight" in dock.keys:
  coach._hint(coach._accept() if dock.keys[dock.cursor]=="freight" else coach.practice._arrows(),payday.t("Unload freight"),hint)
 elif dock.visible:coach._hint(coach._back(),"Checking dispatch","Wait for the station to confirm your request.")
 elif coach.practice._inside():
  if ship.walker.seated:coach._hint(coach._stations() if coach.pad else coach._key(1,16,"M"),"Open port services",hint)
  else:coach._visit("pilot","Cockpit","Port services are available from the pilot seat.")

func _stock() -> Array:
 var held:=[]
 for group:Dictionary in [ship.store.botany,ship.store.ore]:
  for sku in group:
   if not group[sku].days.is_empty():held.append(sku)
 # The connection can switch pilots before the workshop cache is replaced.
 # Use the same ownership check as the locker and the refinery.
 if ship.sample_player()!="":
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
 if not _stock().is_empty() and (coach.lesson in ["scanner","sample"] or (coach.lesson=="shore" and not progress.field_only)):
  enter("hold");return
 if _recorded_scan()=="":
  # Picking removes the yield for the day, not the scanner target.
  # Exhausted beds and seams can still teach the scanner without a grant.
  target=_island(true,true)
  if target>=0 and ship.passage_site()==target:
   if coach.lesson!="scanner":enter("scanner")
   _scan_here();return
  if target>=0:coach.practice._travel(target);return
  var island:=_island(false,true)
  if island>=0 and _fuel_help(island):return
  coach._hint(coach._pause_key(),"No local samples in range","Check fuel or visit another region. You can also go ashore and scan a specimen.");return
 # The scan option belongs to the field chapters. A resumed survey can
 # run out of reachable patches while it is still on the chart.
 if coach.lesson not in ["shore","scanner","sample"]:enter("shore")
 coach._hint("","No local samples in range","Use your recorded discovery or visit another region for a sample.")

# Respond to the tool in hand. Never run the four-step scanner lesson or
# grant a certificate for watching a hint. Only the field log is evidence.
func _scan_here() -> void:
 if ship.walker.seated:coach._stand_hint();return
 if not ship.outside:
  coach._visit("dock_lift","Disembark","Ride the lift to the island. A scan records a discovery without removing it.");return
 var kit=ship.kit
 if not kit.available():coach.hide();return
 if kit.slot!=1:
  coach.step=1
  var swap:String=ship.prompts.glyph("field_swap") if coach.pad else coach._key(0,13,"E")
  coach._hint(swap,"Equip the scanner","Choose Scanner to study a sample without collecting it.")
 elif kit.locked=="":
  coach.step=2
  coach._hint(ship.prompts.trigger(true) if coach.pad else coach._key(0,11,"RMB"),"Hold to focus","Look closely at a plant, creature or survey marker to identify it.")
 elif kit.known(kit.locked):
  coach._hint("","Discoveries","Bring a sample aboard or finish with your recorded discovery." if can_finish_scan() else "Centre a specimen")
 else:
  coach.step=3
  coach._hint(ship.prompts.trigger(false) if coach.pad else coach._key(0,10,"LMB"),"Hold to scan","Keep the object centred. A complete reading is saved in the library.")

func _field() -> void:
 var pc=ship.computer
 var f=ship.flight
 var id:String=coach.lesson
 if pc.visible or ship.dock.visible:
  if not paid.is_empty() and pc.visible and not pc.freight.paid.is_empty():
   coach._hint(coach._back(),"Delivery paid",text("%s. Close the receipt to explore.")%receipt())
  else:coach._hint(coach._back(),"Island fieldwork","Back to the helm. Find a specimen, then bring a sample home.")
  return
 var site:int=ship.visit_berth()
 var stock:=_stock()
 if not stock.is_empty():
  # Gathering may precede the scanner, or finish while the guide is hidden.
  # Check the real harvest before looking for the next unpicked patch.
  for sku:String in _specimens(site):
   if sku in stock and _harvested(sku):
    sample=sku;enter("hold");return
  if id=="sample" and (ship.store.last_scan in stock or _patch(site)==""):
   enter("hold");return
 # Returning with a reading, including a scan made while the guide was
 # hidden, never requires a second flight to the same plant.
 if (progress.field_only or not ship.outside or _specimens(site).is_empty()) and can_finish_scan():
  target=-1
  coach._hint(coach._pause_key(),"Discoveries","Bring a sample aboard or finish with your recorded discovery.")
  return
 if f.mode==f.Mode.BERTH and not _specimens(site).is_empty():
  if _patch(site)!="":target=f.Regions.BERTH_CONTACT[site]
  elif progress.field_only and stock.is_empty():
   # The pilot is already on a survey island. A harvested bed can still
   # be scanned here, even if another island has fresh flowers.
   if _recorded_scan()=="":_no_patch()
   else:
    target=-1
    coach._hint(coach._pause_key(),"Discoveries","Bring a sample aboard or finish with your recorded discovery.")
   return
 if target<0 or (f.mode==f.Mode.BERTH and site!=f.avionics.CATALOG[target].site) or _patch(f.avionics.CATALOG[target].site)=="":
  target=_island()
  if target<0:_no_patch();return
 if f.mode!=f.Mode.BERTH or site!=f.avionics.CATALOG[target].site:
  if _fuel_help(target):return
  coach.practice._travel(target);return
 if id=="shore" or (id=="sample" and _recorded_scan()==""):enter("scanner");return
 if ship.walker.seated:coach._stand_hint();return
 if not ship.outside:
  coach._visit("dock_lift","Disembark","Ride the lift to the island. A scan records a discovery without removing it.");return
 var sku:=_patch(site)
 if id=="scanner":
  if ship.kit.known(sku):enter("sample")
  else:_scan_here()
  return
 var plant:bool=sku in ship.garden.PLANTS
 var node=ship.garden if plant else ship.mine
 var station:="garden" if plant else "mine"
 if ship._station()==station:
  coach.step=2
  coach._hint(ship.prompts.action_symbol(),text("Gather %s")%good(sku),"Your reading is saved. Gathering a sample is optional." if can_finish_scan() else ("Pick two open flowers. Scanning alone only records a discovery." if plant else "Cut the seam three times. A reading alone gives no ore."))
 elif not plant and f.kiln and site==f.kiln_berth:
  coach.practice._field()
 else:
  var local:Vector3=ship.walker.camera.to_local(node.global_position)
  var turn:="Behind" if local.z>0 else ("Ahead" if absf(local.x)<-local.z*.25 else ("Left" if local.x<0 else "Right"))
  coach.step=1
  coach._hint("LS" if coach.pad else coach._key(0,0,"W"),text("Find %s")%good(sku),text("%s · %d m. The reading is in your library. Gather the actual sample here.")%[text(turn),ceili(ship.walker.global_position.distance_to(node.global_position))])

func _offline() -> bool:
 var devices=ship.flight.avionics.world.devices
 return not devices.online() or not devices.online("refinery")

func _has_scan(key:Variant) -> bool:
 return key is String and (ship.store.field_scans.has(key) or (key==ship.hare.SKU and ship.store.hare_note in ["seen","filed"]))

func _recorded_scan() -> String:
 var store=ship.store
 var filed:Dictionary=payday.facts.get("study",{})
 if first_report.is_empty() and _has_scan(filed.get("id")):return filed.id
 # The hare has its own saved observation. Legacy logs may lack last_scan.
 if _has_scan(store.last_scan):return store.last_scan
 if not store.field_scans.is_empty():return store.field_scans.keys().back()
 return ship.hare.SKU if _has_scan(ship.hare.SKU) else ""

func can_finish_scan() -> bool:
 if not coach.voyage or not story.available() or coach.lesson not in ["scanner","sample","shore","hold"]:return false
 var key:=_recorded_scan()
 if key=="":return false
 if progress.field_only:
  if _booking_pending() or not ship.computer.freight.manifest().is_empty():return false
  return coach.lesson!="hold" or _stock().is_empty()
 return _stock().is_empty() and (_offline() or _harvested(key) or _island()<0)

func _hold() -> void:
 var pc=ship.computer
 var fab=ship.fabricator
 var stock:=_stock()
 if sample not in stock:sample="";recipe_seen=false
 if stock.is_empty():enter("scanner" if _recorded_scan()=="" else "sample");return
 if fab.visible:
  # The computer can open a sample between two coach ticks. Check what
  # the refinery actually displays; queue pages are not recipe previews.
  if fab.processor and fab.page in [0,1] and fab.sample_sku() in stock and (pc.return_to_computer or sample==""):
   sample=fab.sample_sku()
  if fab.processor and sample in stock:coach.step=2
  var plant:bool=sample in ship.garden.PLANTS
  if coach.step!=2 or not fab.processor or sample not in stock:
   coach._hint(coach._back(),"Return to Cargo","Choose a flower or ore in Cargo to preview its recipe.")
  elif fab.page!=int(plant):
   coach._hint(ship.prompts.glyph("tab_pair"),"Select Plants" if plant else "Select Ore",text("Find %s. Previewing a recipe costs nothing.")%good(sample))
  elif fab.sample_sku()!=sample:
   coach._hint(ship.prompts.glyph("horizontal"),text("Select %s")%good(sample),"Check the output without starting a batch.")
  else:
   recipe_seen=true;enter("finish")
  return
 if ship.dock.visible:coach._hint(coach._back(),"Leave port services","Open Cargo from Stations.");return
 if not coach.practice._inside():return
 if ship.walker.seated:coach._stand_hint();return
 if progress.field_only or _offline():
  if sample=="":sample=ship.store.last_scan if ship.store.last_scan in stock else stock[0]
  recipe_seen=false;enter("finish");return
 # Account sync can move this sample out of Cargo while the player
 # walks home. The same recipe is available from the upper-deck refinery.
 var recent:String=sample if sample!="" else (ship.store.last_scan if ship.store.last_scan in stock else stock[0])
 var kind:="ore" if recent in ship.mine.ORES else "botanical"
 if ship.store.locker.carried(ship,kind,recent)>0:
  sample=recent;coach.step=2
  if pc.visible:
   coach._hint(coach._back(),ship.beacons.text("Sample in Inventory"),text("Go upstairs or use %s → Refinery to preview the recipe.")%coach._stations())
   return
 if not pc.visible:
  if coach.step==2 and sample in stock:
   coach._visit("refinery","Refinery",text("Find %s. Previewing a recipe costs nothing.")%good(sample))
  else:
   coach.step=0;coach._visit("cargo","Cargo","Find your sample and check what you could make with it.")
  return
 if pc.page!=1:
  coach._hint(coach._back(),"Find Cargo","Close this screen and select Cargo from Stations.");return
 coach.step=1
 var row:Dictionary=pc.items[pc.index] if pc.index>=0 and pc.index<pc.items.size() else {}
 if row.get("id","") in stock and row.get("group")=="Samples":
  sample=row.id;coach.step=2
  if pc.access.device=="cargo":
   coach._hint(coach._back(),"Close Cargo",text("Go upstairs or use %s → Refinery to preview the recipe.")%coach._stations())
  else:
   coach._hint(coach._accept(),text("View %s recipe")%good(sample),"Inspect the output at the refinery. Nothing is consumed by looking.")
 elif pc.cargo_filter not in ["All","Samples"]:
  coach._hint(ship.prompts.glyph("tab_pair"),"Select Samples","Flowers and ore are sorted together under Samples.")
 else:coach._hint(coach.practice._arrows(),text("Choose %s")%good(stock[0]),"Select a flower or ore from Cargo to see the recipe.")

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
  return story.text("%s · %s. Scan a specimen and return aboard. No cargo module needed.")%[a.CATALOG[goal].name,f.autopilot.cost_line(f,goal)]
 return story.text("Scan a specimen and bring back the reading. You can leave the sample on the island.")

func description() -> String:
 if progress.decision=="unset" and ship.computer.freight.manifest().is_empty():
  if has_passage():return next_chapter()
  if payday.facts.has("study") or payday.facts.has("delivery"):return story.text("Your first job is on file. Continue the survey or follow the lead in the journal.")
 match progress.chapter:
  "booking":
   var held:Dictionary=ship.computer.freight.manifest()
   if held.get("stage")==1 and _missing_board():return _reservation_hint(held)
   if not held.is_empty():return text("Your freight is booked. Follow the shipment in the journal.")
   if _booking_pending():return text("Wait for the station to confirm your request.")
   var slots=ship.flight.avionics.world.devices
   if slots.online():return text("Cargo is ready. Take a delivery at the mission board or survey an island.")
   var reason:String=slots.blocked(ship)
   if reason!="":return text(reason)
   return text("Fit a compression module at Cargo Hold downstairs for deliveries. You can also survey an island without it.")
  "chart","approach","receipt":
   var held:Dictionary=ship.computer.freight.manifest()
   if held.get("stage")==2:return text("Deliver %s to %s for %d credits.")%[payday.t(held.cargo),ship.flight.avionics.CATALOG[held.dest].name,held.fee]
   if progress.field_only:return _survey_description()
   return text("Check your course and fuel in the atlas, then fly to the landing pad.")
  "shore","scanner","sample","hold":
   if can_finish_scan():return text("Bring a sample aboard or finish with your recorded discovery.")
   if progress.chapter=="hold" and not _stock().is_empty():
    if progress.field_only or _offline():return text("Return aboard for your voyage report.")
    if progress.step==2 and sample!="":return text("Find %s. Previewing a recipe costs nothing.")%good(sample)
    return text("Review your sample in Cargo and see what it can make at the refinery.")
   if progress.field_only:return _survey_description()
   if _offline():return text("Scan a specimen, gather a flower or ore and return aboard.")
   return text("Take the boarding lift, scan a specimen and gather a flower or ore for the refinery.")
  _:return text("Return aboard for your voyage report.")

# The original English receipt remains the save value. Rebuild the displayed
# line only from matching signed freight data, never from simulated stock.
func receipt()->String:
 return _receipt(paid)

func _receipt(value:String)->String:
 var lot_info:Dictionary=payday.facts.get("delivery",{})
 if lot_info.is_empty():return value
 var template:="%d × %s   ·   +%d credits"
 if value!=template%[lot_info.units,lot_info.cargo,lot_info.fee]:return value
 return text(template)%[lot_info.units,payday.t(lot_info.cargo),lot_info.fee]

func results(history:=false) -> Array:
 var record:Dictionary=first_report if history else {}
 var delivery:String=record.get("receipt",paid)
 var collected:String=record.get("sample",sample)
 var scan:String=record.get("reading",reading)
 var rows:=[]
 if delivery!="":rows.append(["cargo","DELIVERED",_receipt(delivery)])
 if collected!="":
  rows.append(["sample","COLLECTED",good(collected)])
  if record.get("recipe_seen",recipe_seen):rows.append(["cartridge","RECIPE PREVIEW",text("%s cartridge")%good(ship.kit.Catalogue.product(collected))])
 elif scan!="":
  rows.append(["scan","DISCOVERY",good(scan)])
 if rows.is_empty():rows.append(["assigned","TRAINING","First voyage"])
 return rows

# A temporary waypoint for the existing HUD. Dropping the guide reveals the
# captain's own journal pin again, without editing either it or the course.
func waypoint()->Dictionary:
 if not coach.voyage or not story.available() or _busy():return {}
 var here:=int(ship.passage_site())
 var slots=ship.flight.avionics.world.devices
 var row:={"key":"guide/"+coach.lesson,"goal":-1}
 if service_stop>=0:
  row.goal=service_stop
  return row
 match coach.lesson:
  "booking","chart","approach","receipt":
   var held:Dictionary=ship.computer.freight.manifest()
   if not slots.online() and not progress.field_only and held.get("stage")!=2:
    if _missing_board():return {}
    row.station="cargo-slot"
   elif not held.is_empty():
    # The delivery is a real job. Respect Untrack and any earlier job.
    if ship.store.tracked_job!=ship.job_tracker.Entries.freight(ship,held).key:return {}
    row.goal=ship.computer.freight.destination(held)
    row.lot=held.id
   elif progress.field_only and target>=0:row.goal=target
   else:row.station="pilot"
  "shore","scanner","sample":
   if progress.field_only and can_finish_scan():
    if not ship.outside:return {}
    row.station="dock_lift"
    return row
   row.goal=target
   if here>=0:
    var sku:=_patch(ship.visit_berth())
    if sku!="":
     row.goal=here
     row.sample=sku
    elif target<0 and ship.outside and can_finish_scan():row.station="dock_lift"
    elif target<0 and not ship.outside:row.station="pilot"
  "hold":
   if progress.field_only or _offline():
    if not ship.outside:return {}
    row.station="dock_lift"
   elif coach.step==2 and sample!="":row.station="refinery"
   else:row.station="cargo"
  "finish":
   if not ship.outside:return {}
   row.station="dock_lift"
  _:return {}
 return row
