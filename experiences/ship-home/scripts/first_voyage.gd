# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A guide through the live world. Every transaction and every course change
## belongs to the normal controls. Only the optional voyage checkpoint is ours.
const Progress=preload("voyage_progress.gd")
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
var sample:=""
var recipe_seen:=false
var target:=-1
var paid:=""
var settled:=0.

func setup(owner) -> void:
 coach=owner;ship=coach.ship;story.coach=owner
 progress.setup(owner,ship.avatar_client)
 payday.setup(owner)
 ship.computer.freight.delivered.connect(_paid)

func good(sku:String)->String:
 return L.t(sku.capitalize(),"goods") if ship.desktop_input else sku.capitalize()

func text(source:String) -> String:
 return L.t(source,"voyage") if ship.desktop_input else source

func font() -> Font:
 return L.font_for(L.current()) if ship.desktop_input else ThemeDB.fallback_font

func clear_receipts() -> void:
 lot="";sample="";recipe_seen=false;target=-1;paid=""

func reset(data:Dictionary) -> void:
 clear_receipts()
 progress.reset(data)
 if progress.decision=="started":
  if progress.chapter in ["shore","scanner","sample","hold","finish"] and data.get("receipt") is String:
   paid=data.receipt
  if progress.chapter in ["hold","finish"] and data.get("sample") is String and ship.kit.Catalogue.product(data.sample)!="":
   sample=data.sample
   recipe_seen=data.get("recipe_seen",progress.chapter=="finish")==true

func save(file:ConfigFile) -> void:
 if progress.decision=="unset":return
 # Local receipt text is for the debrief only. It is never sent as proof of delivery.
 var data:=progress.snapshot().merged({"dirty":progress.dirty})
 if paid!="":data.receipt=paid
 if sample!="":data.sample=sample;data.recipe_seen=recipe_seen
 file.set_value("training","voyage",data)

func safe_deck() -> bool:
 var f=ship.flight
 var a=f.avionics
 return ship._free_look() and not ship.outside and not ship.walker.seated and not ship.quick.visible and not ship.editing and not ship.riding and not ship.eva.active and not ship.fighter.active and not ship.crew.bridge.guest and not f.remote_helm and not ship.crew.panel.camera_view and not ship.harbour.active and not ship.comms.visible and not is_instance_valid(ship.leisure) and f.mode==f.Mode.BERTH and not f.autopilot.active() and a.incoming<=0 and not a.raid.active(a) and a.disabled_time<=0 and a.charge<=0 and a.transit<=0

func poll() -> void:
 progress.poll()
 # A late server welcome must not override an explicit choice at the receiver.
 # Leave the account decision and checkpoint untouched. Training remains open.
 if progress.welcome!="manual" and story.available() and story.record.get("phase") in ["later","free"]:
  progress.welcome="manual"
 if progress.welcome=="manual" or progress.decision!="unset" or coach.lesson!="" or not safe_deck():return
 var fresh:=progress.welcome=="new"
 progress.welcome="manual"
 coach.dismiss_intro()
 if fresh and ship.computer.freight.manifest().is_empty() and ship.flight.avionics.route<0:
  coach.begin_voyage()
 else:
  ship._pause(true);ship.menu.build("voyage_invite")

func caption() -> String:
 var verb:="First voyage"
 if progress.decision=="started":verb="Resume voyage"
 elif progress.decision=="complete":verb="Replay voyage"
 return "%s    ·    %d / %d   %s"%[text(verb),Progress.STAGES.find(progress.chapter)+1 if progress.decision=="started" else 1,Progress.STAGES.size(),text(TITLES[progress.chapter if progress.decision=="started" else "walk"][0])]

func start() -> void:
 if coach.voyage:return
 coach.dismiss_intro();coach.stop()
 coach.voyage=true
 var resume:=progress.decision=="started"
 if not resume:
  clear_receipts();progress.field_only=false
 var id:String=progress.chapter if resume else "walk"
 var n:int=progress.step if resume else 0
 var held:Dictionary=ship.computer.freight.manifest()
 # A loaded ship or an existing trip takes precedence over deck exercises.
 if id in ["walk","deck"] and (not held.is_empty() or ship.flight.mode!=ship.flight.Mode.BERTH or ship.outside):
  id="booking";n=0
 enter(id,n)

func enter(id:String,n:=0) -> void:
 settled=0.
 coach.lesson=id;coach.step=n;coach.destination=-1
 coach.origin=ship.flight.avionics.sector
 coach.cue=[];coach.hide();coach.seen_scan=""
 coach._checkpoint()
 checkpoint()

func checkpoint() -> void:
 if not coach.voyage:return
 var id:String=coach.lesson
 var n:int=clampi(coach.step,0,Progress.STEPS[Progress.STAGES.find(id)]-1)
 if progress.decision!="started" or progress.chapter!=id or progress.step!=n:
  progress.mark("started",id,n,progress.field_only)

func next() -> void:
 if coach.step<Progress.STEPS[Progress.STAGES.find(coach.lesson)]:
  coach._checkpoint();checkpoint();return
 if coach.lesson in ["walk","deck","flight","scanner"]:coach.certify(coach.lesson)
 enter(Progress.STAGES[Progress.STAGES.find(coach.lesson)+1])

func _paid(pilot:String,shipment:Dictionary) -> void:
 if pilot!=coach.pilot or pilot!=ship.profile or progress.decision!="started" or progress.field_only:return
 if progress.chapter not in ["booking","chart","flight","approach","receipt"]:return
 if lot!="" and lot!=shipment.id:return
 paid="%d × %s   ·   +%d credits"%[shipment.units,shipment.cargo,shipment.fee]
 lot="";target=-1
 if coach.voyage:enter("shore")
 else:progress.mark("started","shore")

func survey_allowed() -> bool:
 return coach.voyage and coach.lesson in ["walk","deck","booking","chart","flight","approach","receipt"] and not progress.field_only and ship.computer.freight.manifest().is_empty() and not ship.computer.captain_freight.writing

# Use the actual Training actions. A pending booking or a real load takes
# precedence, even if the player opened the guide before dispatch replied.
func alternative() -> String:
 if coach.lesson in ["walk","deck","booking"] and survey_allowed():return text(SURVEY)
 if coach.lesson in ["scanner","sample","shore"] and can_finish_scan():return text(READING)
 return ""

func survey_only() -> void:
 if not survey_allowed():return
 lot="";target=-1
 progress.mark("started","chart",0,true)
 enter("chart")

func _busy() -> bool:
 return ship.walker.helm_transfer.active or ship.eva.active or ship.fighter.active or ship.rover.driving or ship.editing or ship.fitting.active or ship.galley.visible or ship.riding or is_instance_valid(ship.leisure) or ship.survey.visible or ship.garden.active or ship.mine.active or ship.fishing.phase!=ship.fishing.Phase.AWAY or ship.crew.bridge.guest or ship.flight.remote_helm or ship.harbour.active or ship.comms.visible

func update(dt:float) -> void:
 if _busy():coach.hide();return
 var f=ship.flight
 var pc=ship.computer
 var w=ship.walker
 var id:String=coach.lesson
 if id=="finish":
  if coach._compact():
   coach._hint(coach._back(),"Close the recipe" if ship.fabricator.visible else "Return to the deck","You can make the cartridge later. No need to spend a sample.");return
  if ship.quick.visible or ship.instruments.page!="":coach._close_panel();return
  if not safe_deck():
   if not coach.practice._inside():return
   if w.seated:coach._stand_hint()
   else:coach._hint(coach._pause_key(),"Review your voyage","Open Training when you are safely back on deck.")
   return
  # Let the camera spring arm settle after closing the workstation.
  settled+=dt
  if settled<.3:coach.hide();return
  var reading:String=sample if sample!="" else ship.store.last_scan
  if reading=="" and not ship.store.field_scans.is_empty():reading=ship.store.field_scans.keys().back()
  payday.field(reading)
  story.finish()
  progress.mark("complete","finish")
  coach.stop();ship._pause(true);ship.menu.build("voyage_end");return
 if id=="hold":_hold();return
 if ship.fabricator.visible:coach.hide();return
 if id in ["walk","deck"]:
  if not pc.freight.manifest().is_empty() or f.mode!=f.Mode.BERTH:
   enter("booking");return
  _deck()
 elif id in ["booking","chart","flight","approach","receipt"]:_trip(dt)
 elif id in ["shore","scanner","sample"]:_field(dt)
 checkpoint()

func _deck() -> void:
 var w=ship.walker
 var pc=ship.computer
 var slots=ship.flight.avionics.world.devices
 if pc.visible:
  if coach.lesson=="deck" and coach.step==0 and not ship.outside and ship._station()=="computer":coach._next()
  if not slots.online() and slots.blocked(ship)!="":
   coach.practice._fit_cargo()
  elif slots.online():
   coach._hint(coach._back(),"Cargo ready","The shelf and computer show the same items. Freight travels in a separate bay.")
  else:
   coach._hint(coach._back(),"Choose your first trip","Fit a compression module downstairs for deliveries, or survey an island without cargo.")
  return
 if ship.dock.visible and coach.lesson=="walk":
  coach._hint(coach._back(),"Leave port services","Return to the deck to try movement.");return
 if not coach.practice._inside():return
 if coach.lesson=="walk":
  if w.seated:coach._stand_hint()
  elif ship.quick.visible:coach._hint(coach._back(),"Close Stations","Try moving around on foot.")
  else:coach._move(w)
  return
 if w.seated:
  # The pilot may have gone straight to the helm, even without a computer.
  if coach.step==1:coach._next()
  else:enter("booking")
  return
 var near_hold:bool=w.position.y<ship.Art.LOWER_Y+.6 or ship._station()=="lift"
 if coach.step==0 and slots.online("computer") and not near_hold:
  coach._visit("computer","Ship computer","Check ship systems and cargo. The boarding lift is on the deck below.")
 elif not slots.online():
  coach.practice._fit_cargo()
 elif not ship.quick.visible and ship._station() in ["cargo","cargo-slot"]:
  coach.practice._cargo_ready()
 else:
  coach._visit("pilot","Cockpit","Take the helm. While docked you can use port services.")

func course_selected(id:int) -> void:
 if coach.lesson=="chart" and id==target and ship.instruments.page=="Local":
  enter("flight")

func _trip(dt:float) -> void:
 var pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 var feed=pc.captain_freight
 var held:Dictionary=pc.freight.manifest()
 var stage:=int(held.get("stage",0))
 var port:int=pc.freight_port()
 if pc.use_shared_freight() and feed.writing:
  coach._hint("…","Checking dispatch","Wait for the station to confirm your request.");return
 if pc.use_shared_freight() and not feed.ready_manifest and stage==0 and not progress.field_only:
  if f.mode==f.Mode.BERTH and not a.world.devices.online():
   coach.practice._fit_cargo();return
  coach._hint("…","Checking dispatch","Waiting for your freight list. You can start a survey while you wait.");return
 if stage>0:
  if progress.field_only:progress.mark("started","booking")
  if stage==1:
   if coach.lesson!="booking":enter("booking")
   coach.practice._contracts();return
  if lot!="" and lot!=held.id:enter("chart")
  lot=held.id;target=held.dest
  if port==target:
   if coach.lesson!="receipt":enter("receipt")
   coach.practice._contracts();return
  if coach.lesson in ["booking","receipt"]:enter("chart")
 elif progress.field_only:
  # Follow the pilot to any usable landing site, including an island
  # chosen instead of the suggested destination.
  if f.mode==f.Mode.BERTH and _patch(f.berth)!="":
   target=f.Regions.BERTH_CONTACT[f.berth];enter("shore");return
  if target<0 or (f.mode==f.Mode.BERTH and (_patch(a.CATALOG[target].site)=="" or pc.freight.cost_to(target)>a.fuel)):
   target=_island()
  if target<0:_no_patch();return
 else:
  if coach.lesson!="booking":enter("booking")
  if port<0 or a.route>=0 or f.autopilot.active() or feed.service.get("status")=="active":
   coach._hint(coach._pause_key(),"Keep your current trip","Finish your trip or use Training → Academy to practise without changing your route.");return
  coach.practice._contracts();return
 if pc.visible or ship.dock.visible:
  if pc.visible and pc.page==pc.BOARD and pc.desk.has_shipment and pc.freight.journal_action(pc.items[pc.index]):
   coach._hint(coach._accept(),"Open journal",ship.beacons.text("Choose Route to plot a course to %s.")%str(a.CATALOG[target].name));return
  coach._hint(coach._back(),"Return to the helm",text("Next stop · %s. Check fuel in the atlas before launch.")%str(a.CATALOG[target].name));return
 if not coach.practice._inside():return
 if not ship.walker.seated:coach._visit("pilot","Cockpit","Take the helm to check fuel and destination.");return
 var plotted:bool=(a.arrival_target if a.route>=0 else a.target)==target and f.autopilot.mark_sector<0
 if f.mode==f.Mode.LANDING or f.autopilot.active() or (f.mode==f.Mode.FLYING and f.guiding_to_pad() and plotted):
  if coach.lesson!="approach":enter("approach")
 if coach.lesson=="chart":
  if f.mode!=f.Mode.BERTH and plotted:enter("flight" if f.mode==f.Mode.DEPARTING else "approach");return
  var needed:int=pc.freight.cost_to(target)
  var fuel:=text("%.0f fuel aboard · %d needed")%[a.fuel,needed]
  if a.fuel<needed and f.autopilot.service_port(f,target):
   fuel=text("Local station · Autopilot can use normal thrust")
  elif a.fuel<needed:
   coach._hint(coach._stations() if coach.pad else coach._key(1,16,"M"),"Review port services",text("%s. Choose Refuel, or Dock shift if you have no credits.")%fuel);return
  var hud=ship.instruments
  if hud.page=="":coach._hint(coach._chart(),text("Check %s")%str(a.CATALOG[target].name),text("%s. Open the atlas and verify your landing site.")%fuel)
  elif hud.page=="Local" and hud.chart.focus==target and hud.chart.region==a.CATALOG[target].sector and not hud.chart.editing and plotted:
   enter("flight")
  else:coach._plot(target)
  return
 if not plotted and f.mode!=f.Mode.LANDING:coach._plot(target);return
 if coach.lesson=="flight":
  coach._fly(dt);return
 if f.autopilot.active() and coach.step==0 and f.mode==f.Mode.FLYING and not f.in_approach(a.CATALOG[target].site) and a.charge<=0 and a.transit<=0:
  coach.step=1
 if coach.step==1:
  if f.autopilot.active() and a.charge<=0 and a.transit<=0 and ship.instruments.page=="":
   coach._hint(coach._pilot(),"Take control once","Cancel autopilot. Your course stays set, so you can engage it again.");return
  if not f.autopilot.active():coach.step=2
 coach._passage(target)

func _stock() -> Array:
 var held:=[]
 for group:Dictionary in [ship.store.botany,ship.store.ore]:
  for sku in group:
   if not group[sku].days.is_empty():held.append(sku)
 var host=ship.avatar_client
 if host.profile_id==ship.profile:
  for row in host.inventory.get("stock",[]):
   if row.kind in ["ore","botanical"] and int(row.units)>0 and (row.sku in ship.mine.ORES or row.sku in ship.garden.PLANTS):held.append(row.sku)
 return held

func _patch(site:int) -> String:
 var today:int=ship.garden.today()
 for device in [ship.garden,ship.mine]:
  if site not in device.SITES:continue
  var flora:bool=device==ship.garden
  var sku:String=(device.PLANTS if flora else device.ORES)[device.SITES[site]]
  var stock:Dictionary=(ship.store.botany if flora else ship.store.ore).get(sku,{})
  if int(stock.get("last",-1))!=today and not stock.get("days",[]).has(today):return sku
 return ""

func _island() -> int:
 var f=ship.flight
 var a=f.avionics
 var best:=-1
 var nearest:=INF
 var site:int=ship.visit_berth()
 if f.mode==f.Mode.BERTH and site>=0 and _patch(site)!="":return f.Regions.BERTH_CONTACT[site]
 for berth in ship.garden.SITES.keys()+ship.mine.SITES.keys():
  var id:int=f.Regions.BERTH_CONTACT[berth]
  if a.CATALOG[id].sector!=a.sector or _patch(berth)=="":continue
  if ship.computer.freight.cost_to(id)>a.fuel:continue
  var distance:float=a.range_to(id)
  if id==a.target:return id
  if distance<nearest:nearest=distance;best=id
 return best

func _no_patch() -> void:
 if not _stock().is_empty():enter("hold");return
 if ship.outside and ship.store.field_scans.is_empty():
  if coach.lesson!="scanner":enter("scanner")
  coach._scanner(.067);return
 if ship.store.field_scans.is_empty():
  coach._hint(coach._pause_key(),"No local samples in range","Check fuel or visit another region. You can also go ashore and scan a specimen.");return
 # The scan option belongs to the field chapters. A resumed survey can
 # run out of reachable patches while it is still on the chart.
 if coach.lesson not in ["shore","scanner","sample"]:enter("shore")
 coach._hint("","No local samples in range","Use your recorded discovery or visit another region for a sample.")

func _field(dt:float) -> void:
 var pc=ship.computer
 var f=ship.flight
 var id:String=coach.lesson
 if pc.visible or ship.dock.visible:
  if not paid.is_empty() and pc.visible and not pc.freight.paid.is_empty():
   coach._hint(coach._back(),"Delivery paid",text("%s. Close the receipt to explore.")%receipt())
  else:coach._hint(coach._back(),"Island fieldwork","Back to the helm. Find a specimen, then bring a sample home.")
  return
 var site:int=ship.visit_berth()
 if id=="sample" and not _stock().is_empty():enter("hold");return
 if f.mode==f.Mode.BERTH and _patch(site)!="":target=f.Regions.BERTH_CONTACT[site]
 if target<0 or _patch(f.avionics.CATALOG[target].site)=="":
  target=_island()
  if target<0:_no_patch();return
 if f.mode!=f.Mode.BERTH or site!=f.avionics.CATALOG[target].site:
  coach.practice._travel(target);return
 if id=="shore":enter("scanner");return
 if ship.walker.seated:coach._stand_hint();return
 if not ship.outside:
  coach._visit("dock_lift","Disembark","Ride the lift to the island. A scan records a discovery without removing it.");return
 var sku:=_patch(site)
 if id=="scanner":
  if ship.kit.known(sku):enter("sample")
  else:coach._scanner(dt)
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

func can_finish_scan() -> bool:
 if not coach.voyage or coach.lesson not in ["scanner","sample","shore","hold"] or ship.store.field_scans.is_empty():return false
 return _stock().is_empty() and (_offline() or _island()<0)

func _hold() -> void:
 var pc=ship.computer
 var fab=ship.fabricator
 var stock:=_stock()
 if fab.visible:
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
 if stock.is_empty():enter("sample");return
 if ship.dock.visible:coach._hint(coach._back(),"Leave port services","Open Cargo from Stations.");return
 if not coach.practice._inside():return
 if ship.walker.seated:coach._stand_hint();return
 if progress.field_only or _offline():
  sample=ship.store.last_scan if ship.store.last_scan in stock else stock[0]
  recipe_seen=false;enter("finish");return
 # Account sync can move this sample out of Cargo while the player
 # walks home. The same recipe is available from the upper-deck refinery.
 var recent:String=ship.store.last_scan if ship.store.last_scan in stock else stock[0]
 var kind:="ore" if recent in ship.mine.ORES else "botanical"
 if ship.store.locker.carried(ship,kind,recent)>0 and (sample=="" or sample==recent or not sample in stock):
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

func description() -> String:
 match progress.chapter:
  "walk","deck","booking":
   if not ship.computer.freight.manifest().is_empty():return text("Your freight is booked. Follow the shipment in the journal.")
   if ship.computer.captain_freight.writing:return text("Wait for the station to confirm your request.")
   var slots=ship.flight.avionics.world.devices
   if slots.online():return text("Cargo is ready. Take a delivery at the mission board or survey an island.")
   var reason:String=slots.blocked(ship)
   if reason!="":return text(reason)
   return text("Fit a compression module at Cargo Hold downstairs for deliveries. You can also survey an island without it.")
  "chart","flight","approach","receipt":
   var held:Dictionary=ship.computer.freight.manifest()
   if held.get("stage")==2:return text("Deliver %s to %s for %d credits.")%[payday.t(held.cargo),ship.flight.avionics.CATALOG[held.dest].name,held.fee]
   return text("Check your course and fuel in the atlas, then fly to the landing pad.")
  "shore","scanner","sample","hold":
   if can_finish_scan():return text("Bring a sample aboard or finish with your recorded discovery.")
   if progress.field_only or _offline():return text("Scan a specimen, gather a flower or ore and return aboard.")
   if progress.chapter=="hold":return text("Review your sample in Cargo and see what it can make at the refinery.")
   return text("Take the boarding lift, scan a specimen and gather a flower or ore for the refinery.")
  _:return text("Return aboard for your voyage report.")

# The original English receipt remains the save value. Rebuild the displayed
# line only from matching signed freight data, never from simulated stock.
func receipt()->String:
 var lot_info:Dictionary=payday.facts.get("delivery",{})
 if lot_info.is_empty():return paid
 var template:="%d × %s   ·   +%d credits"
 if paid!=template%[lot_info.units,lot_info.cargo,lot_info.fee]:return paid
 return text(template)%[lot_info.units,payday.t(lot_info.cargo),lot_info.fee]

func results() -> Array:
 var rows:=[]
 if paid!="":rows.append(["cargo","DELIVERED",receipt()])
 if sample!="":
  rows.append(["sample","COLLECTED",good(sample)])
  if recipe_seen:rows.append(["cartridge","RECIPE PREVIEW",text("%s cartridge")%good(ship.kit.Catalogue.product(sample))])
 elif not ship.store.field_scans.is_empty():
  # Older logs can have a real reading but no last-scan pointer.
  var reading:String=ship.store.last_scan if ship.store.field_scans.has(ship.store.last_scan) else ship.store.field_scans.keys().back()
  rows.append(["scan","DISCOVERY",good(reading)])
 if rows.is_empty():rows.append(["assigned","TRAINING","First voyage"])
 return rows

# A temporary waypoint for the existing HUD. Dropping the guide reveals the
# captain's own journal pin again, without editing either it or the course.
func waypoint()->Dictionary:
 if not coach.voyage or coach.pilot!=ship.profile or coach.lesson=="walk" or _busy():return {}
 var here:=int(ship.passage_site())
 var slots=ship.flight.avionics.world.devices
 var row:={"key":"guide/"+coach.lesson,"goal":-1}
 match coach.lesson:
  "deck":
   var near_hold:bool=ship.walker.position.y<ship.Art.LOWER_Y+.6 or ship._station()=="lift"
   if coach.step==0 and slots.online("computer") and not near_hold:row.station="computer"
   elif not slots.online():row.station="cargo-slot"
   else:row.station="pilot"
  "booking","chart","flight","approach","receipt":
   var held:Dictionary=ship.computer.freight.manifest()
   if not slots.online() and not progress.field_only:row.station="cargo-slot"
   elif not held.is_empty():
    # The delivery is a real job. Respect Untrack and any earlier job.
    if ship.store.tracked_job!=ship.job_tracker.Entries.freight(ship,held).key:return {}
    row.goal=ship.computer.freight.destination(held)
    row.lot=held.id
   elif progress.field_only:row.goal=target
   else:row.station="pilot"
  "shore","scanner","sample":
   row.goal=target
   if here>=0:
    var sku:=_patch(ship.visit_berth())
    if sku!="":
     row.goal=here
     row.sample=sku
    elif target<0 and ship.outside:row.station="dock_lift"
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
