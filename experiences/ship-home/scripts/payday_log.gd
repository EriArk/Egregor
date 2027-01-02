# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Chapter two observes the freight and discovery receipts. Nothing here can
## book a shipment, move stock, launch a ship or credit either wallet.
const Proceeds=preload("haul/proceeds.gd")
const L=preload("game_language.gd")
const STAFF={0:"Mina",2:"Runa",4:"Tess",6:"Iva",7:"Leo",8:"Vera"}
const CHAPTER:="First pay"
var coach
var ship:
 get:return coach.ship
var facts:Dictionary={}
var display:=preload("payday_display.gd").new()
var last_scan:=""
var deferred:Dictionary={}
var elapsed:=0.
var check_home:=false

func t(source:String)->String:
 if coach==null or not ship.desktop_input:return source
 return freight_text(source)

# Port labels follow the selected language even without desktop bindings.
func freight_text(source:String)->String:
 if source in ["Back","Local services","Close","%d cr","%d credits","Confirm","Services"]:return L.t(source,"ferries")
 var translated:=L.t(source,"payday")
 if translated==source:translated=L.t(source,"mission")
 if translated==source:translated=L.t(source,"goods")
 return L.t(source,"dock") if translated==source else translated

func setup(guide):
 coach=guide
 ship.store.saved.connect(discovered)

func owner_here()->bool:
 return coach!=null and coach.trip.story.available()

func reset(saved):
 facts={};deferred={};display.clear()
 check_home=true;elapsed=0.
 last_scan=ship.store.last_scan
 if not saved is Dictionary or saved.get("version")!=1:return
 if saved.get("visits") is Dictionary:
  for place in saved.visits:
   if place is String and place.is_valid_int() and saved.visits[place] in ["later","yes","met","thanks"]:
    if not facts.has("visits"):facts.visits={}
    facts.visits[place]=saved.visits[place]
 for key in ["delivery","study"]:
  var row=saved.get(key)
  if not row is Dictionary or not row.get("call") is String or row.call.length()>64:continue
  if not row.get("id") is String or row.id.is_empty() or row.id.length()>192:continue
  if key=="delivery":
   if not row.get("dest") is int or not row.get("source") is int:continue
   if not row.dest in ship.flight.Regions.PORT_CONTACT or not row.source in ship.flight.Regions.PORT_CONTACT:continue
   if not row.get("units") is int or row.units<1 or not row.get("cargo") is String:continue
   if not row.get("shared") is bool or not row.get("fee") is int or row.fee<0:continue
   if row.has("credited") and (not row.credited is int or row.credited<0 or row.credited>row.fee):continue
  else:
   if not row.get("sample") is bool:continue
   if not has_reading(row.id) and not (row.sample and recorded_sample(row.id)):continue
  facts[key]=row.duplicate(true)
 if saved.get("first") in ["study","delivery"] and facts.has(saved.first):facts.first=saved.first

func save(file:ConfigFile):
 if not facts.is_empty():file.set_value("training","payday",facts.merged({"version":1}))

func write(changes:Dictionary)->bool:
 if not owner_here() or not ship.store.writable:return false
 var old:=facts
 facts=facts.merged(changes,true)
 if coach._save():
  if changes.has("delivery") or changes.has("study"):display.clear()
  return true
 facts=old
 return false

func note(key:String,row:Dictionary):
 if not owner_here() or facts.has(key):return
 # A rejected write can be retried from the report while the ordinary
 # refresh loop is paused. Keep the original observation and first job.
 if not deferred.has(key):deferred[key]=row
 if not facts.has("first") and not deferred.has("first"):deferred.first=key
 if write(deferred):deferred={}

func received(pilot:String,lot:Dictionary):
 if pilot!=coach.pilot or not owner_here() or facts.has("delivery"):return
 if lot.get("stage")!=2 or lot.get("units",0)<1:return
 var w=ship.flight.avionics.world
 if not lot.shared and not w.deliveries.any(func(r):return r.family=="freight" and r.id==lot.id and r.dest==lot.dest):return
 var record:={"source":lot.source,"dest":lot.dest,"id":lot.id,"cargo":lot.cargo,"units":lot.units,
  "fee":lot.fee,"shared":lot.shared,"call":coach.trip.story.callsign()}
 var credited:=Proceeds.received(w,lot)
 if credited!=lot.fee:record.credited=credited
 note("delivery",record)

func has_reading(key:String)->bool:
 # Live reedhares have their own permanent log. Tracks alone are not a sighting.
 if key==ship.hare.SKU:return ship.store.hare_note in ["seen","filed"]
 return ship.store.field_scans.has(key)

func has_sample(key:String)->bool:
 if key not in ship.garden.PLANTS and key not in ship.mine.ORES:return false
 if not ship.store.field_cargo(key).get(key,{}).get("days",[]).is_empty():return true
 return ship.sample_player()!="" and key in coach.trip._stock()

func recorded_sample(key:String)->bool:
 # Only for an already filed report. Harvest records outlive spent samples.
 return ship.store.botany.has(key) or ship.store.ore.has(key) or has_sample(key)

func matches_delivery(w,row:Dictionary,lot:Dictionary)->bool:
 return lot.get("carrier")==w.CAPTAIN and lot.source==row.source and lot.dest==row.dest and lot.at==row.at and lot.units==row.units

func restore_home():
 # The home is committed before the training file. A crash between those
 # writes, or an older pilot, can leave the summary missing. Read only real
 # local evidence, never a live order, the tutorial's receipt text or a fee.
 var w=ship.flight.avionics.world
 var call_sign:String=coach.trip.story.record.get("call",coach.trip.story.callsign())
 if not facts.has("delivery"):
  for row:Dictionary in w.deliveries:
   if row.family!="freight" or row.get("paid",0)<=0:continue
   var lot:Dictionary=w.supply.lots.get(row.id,{})
   if lot.is_empty():
    var receipts:Array=w.freight_receipts.filter(func(item):return matches_delivery(w,row,item))
    if receipts.size()!=1:continue
    lot=receipts[0]
   elif not matches_delivery(w,row,lot):continue
   note("delivery",{"source":row.source,"dest":row.dest,"id":row.id,"cargo":w.product_name(row.source,lot.good),
    "units":row.units,"fee":row.paid,"shared":false,"call":call_sign})
   break
 if not facts.has("study"):restore_study(call_sign)

func restore_study(call_sign:String):
 var trip=coach.trip
 var finished:bool=trip.progress.decision=="complete" and trip.progress.chapter=="finish"
 if finished and trip.sample!="":
  if recorded_sample(trip.sample):note("study",{"id":trip.sample,"sample":true,"call":call_sign})
  return
 var key=trip.get("reading") if finished else null
 if not key is String or key=="":
  # Earlier survey reports saved no specimen ID. An unrelated later scan
  # must not replace the original. Only a single reading is unambiguous.
  if trip.story.record.get("outcome")!="survey" and not (finished and trip.progress.field_only):return
  var readings:Array=ship.store.field_scans.keys()
  if has_reading(ship.hare.SKU):readings.append(ship.hare.SKU)
  if readings.size()!=1:return
  key=readings[0]
 if has_reading(key):note("study",{"id":key,"sample":false,"call":call_sign})

func discovered():
 if not owner_here():return
 var key:String=ship.store.last_scan
 if last_scan==key:return
 last_scan=key
 if not ship.outside or not has_reading(key) or coach.trip.progress.decision!="started":return
 if not coach.trip.progress.field_only and coach.trip.progress.chapter not in ["shore","scanner","sample","hold"]:return
 field(key)

func field(key:String):
 if not owner_here() or key=="":return
 var sample:=has_sample(key)
 if not sample and not has_reading(key):return
 var record:Dictionary=facts.get("study",{})
 if record.is_empty():
  note("study",{"id":key,"sample":sample,"call":coach.trip.story.callsign()})
 elif record.id==key and sample and not record.sample:
  write({"study":record.merged({"sample":true},true)})

func refresh(dt:float):
 elapsed-=dt
 if elapsed>0.:return
 elapsed=.25
 if not owner_here():
  display.clear();return
 if check_home and ship.store.writable:
  check_home=false
  restore_home()
 if not deferred.is_empty() and ship.store.writable:
  if write(deferred):deferred={}
  else:elapsed=8.
 display.update(self)

func name_for(site:int)->String:
 if site not in ship.flight.Regions.PORT_CONTACT:return ""
 var berth:int=ship.flight.Regions.CONTACTS[site].site
 if not preload("station_rooms.gd").PORTS.has(berth):return ""
 return t(STAFF.get(berth,"Mara" if berth%2 else "Sena"))

func cargo_label(row:Dictionary)->String:
 return "%s × %d"%[freight_text(row.cargo),row.units]

func freight_port_name(site:int)->String:
 return preload("quay_jobs/availability.gd").port_name(site,ship.flight.Regions.CONTACTS[site].name,true)

func route_label(row:Dictionary)->String:
 return cargo_label(row)+" → "+freight_port_name(row.dest)

func study_name(row:Dictionary)->String:
 var entry:Array=ship.kit.Catalogue.entry(row.id)
 if entry.is_empty():return t(row.id.capitalize())
 return t(ship.kit.scan_name(entry[1]))

func study_label(row:Dictionary)->String:
 return t("Sample record" if row.sample else "Field reading")

func shipment_here(site:int)->bool:
 return owner_here() and facts.get("delivery",{}).get("dest")==site

func lab_site()->int:
 return ship.flight.Regions.BERTH_CONTACT[ship.flight.lab.SITE]

func research_done()->bool:
 return owner_here() and (facts.has("study") or ship.survey.complete(ship.survey.FISH) or ship.survey.complete(ship.survey.HARE))

func referral_here(site:int)->bool:
 return shipment_here(site) or (site==lab_site() and research_done())

func worker(room):
 if not room or not is_instance_valid(room.workbench):return null
 var clerk=room.workbench.worker
 if not is_instance_valid(clerk) or not is_instance_valid(clerk.person) or not clerk.person.is_visible_in_tree():return null
 return clerk.person

func nearby(room,foot:Vector3)->bool:
 if foot.x> -1.1 or foot.z<20.8 or not owner_here() or ship.visit_berth()!=ship.flight.berth:return false
 var person=worker(room)
 if not person:return false
 # Keep both established freight touch points. Talk just beside the clerk.
 if foot.distance_to(room.freight_point(foot))<1.72:return false
 return person.global_position.distance_to(ship.walker.global_position)<1.88

func forecast(lot:Dictionary,spoken:=false)->String:
 var clerk:=name_for(lot.dest)
 var port:String=freight_port_name(lot.dest)
 if clerk=="":return t("This shipment’s bound for %s.")%port+"\n"+cargo_label(lot) if spoken else port
 # Freight.local only names a service when this good is one of its inputs.
 # A request may replenish reserves. It does not prove a stalled shift.
 var request:="%s will sign for the shipment."
 var requester:String="" if lot.get("shared",false) else lot.get("requester","")
 match requester:
  "Life sciences lab":request="%s signs for the lab. They label the culture dishes underneath. Lids get mixed up."
  "Materials lab":request="%s needs it for the lab. They test how much a cable can take."
  "Shipyard production":request="%s will take it for the yard crew. They make spare parts."
  "Wayfinders’ chart office":request="%s is expecting it. The chart office has survey data to process."
  "Mineral assay office":request="%s will sign for it. The lab needs it to test minerals."
  "Hydrography workshop":request="%s signs for the hydrographers. Time to calibrate the instruments."
 var line:=t(request)%clerk
 if spoken:return line+"\n"+route_label(lot)
 return port+"\n"+line

func received_note(site:int,compact:=false)->String:
 if not shipment_here(site):return ""
 var row:Dictionary=facts.delivery
 var w=ship.flight.avionics.world
 var receipt:=t("Received" if compact or name_for(site)=="" else "Your crate’s right by the freight counter.")
 if row.shared:return receipt
 var lot:Dictionary=w.supply.lots.get(row.id,{})
 if lot.get("carrier")!=w.CAPTAIN or lot.source!=row.source or lot.dest!=site or lot.units!=row.units:return receipt
 if w.product_name(lot.source,lot.good)!=row.cargo:return receipt
 var recipe:Dictionary=w.port_service(site)
 # One pallet can span shifts. Only the last draw describes its latest use.
 if not lot.runs.is_empty():
  var run:Dictionary=lot.runs.back()
  if w.supply.pending(lot):
   return t("In use · %d")%run.used if compact else t("We’re using %d from your shipment on this shift.")%run.used
  if compact:return t("Produced · %d")%run.made
  var product:String=recipe.get("product",w.districts.get(site,{}).get("product",""))
  if product=="":return t("We’ve used your shipment in production.")
  var label:=t(product)
  if label==product and ship.desktop_input:label=L.t(product,"quilt-signs")
  return t("We used %d from your shipment. That shift made %d × %s in all.")%[run.used,run.made,label]
 if lot.left<=0 or not recipe.get("inputs",{}).has(lot.good):return receipt
 var port:Dictionary=w.ports[str(site)]
 var missing:=PackedStringArray()
 for kind:int in recipe.inputs:
  var gap:int=recipe.inputs[kind]+w.reserved_exports(site,kind)-port.stock[kind]
  if gap<=0:continue
  if compact:return t("Awaiting supplies")
  missing.append("%d × %s"%[gap,t(w.GOODS[kind].capitalize())])
 if not missing.is_empty():return t("We’re still short of %s.")%" · ".join(missing)
 if w.Yard.output_slots(port,w.MAX_STOCK,recipe)==0:return t("Awaiting storage space")
 return t("Supplied" if compact else "We’ve got enough in stock for a whole shift.")

func visit(site:int,answer:String)->bool:
 var history:Dictionary=facts.get("visits",{}).duplicate()
 history[str(site)]=answer
 return write({"visits":history})

func brief()->String:
 if not owner_here():return ""
 var survey:=""
 if facts.has("study"):
  var entry:Dictionary=facts.study
  var lab:=lab_site()
  survey=t("At %s, Dr. Neri put my report by the aquarium. %s · %s.")%[ship.flight.Regions.CONTACTS[lab].name,study_name(entry),entry.call]
 if facts.has("delivery"):
  var entry:Dictionary=facts.delivery
  var person:=name_for(entry.dest)
  var port:String=freight_port_name(entry.dest)
  var receipt:=t("Delivery complete")+"  ·  "+port
  if person!="":receipt=t("Delivered to %s. Signed for by %s.")%[port,person]
  receipt+="\n"+cargo_label(entry)+" · "+entry.call
  var result:=received_note(entry.dest,true)
  if result!="" and result!=t("Received"):receipt+="\n"+result
  if survey=="":
   if person!="":receipt+="\n"+t("For another lead, try the freight counter or Dr. Neri.")
   return receipt
  return survey+"\n"+receipt if facts.get("first")=="study" else receipt+"\n"+survey
 if survey!="" and preload("orchard_passage.gd").can_refer(ship):
  var person:=name_for(lab_site())
  if person!="":survey+="\n"+t("%s knows someone at the pier who needs a ride.")%person
 return survey

func first_order(lot:Dictionary)->bool:
 if not owner_here() or not lot.has_all(["id","source","dest","units","fee","stage","shared"]):return false
 if facts.has("delivery"):return facts.delivery.id==lot.id and facts.delivery.shared==lot.shared
 return true

func route_note(lot:Dictionary)->String:
 if ship.computer.freight.destination(lot)==ship.computer.freight_port():
  return freight_text("Unload here to receive payment." if lot.stage==2 else "Your cargo’s reserved. Load it here before you fly.")
 if lot.stage==2:return freight_text("Freight for %s. You’ll be paid when you unload.")%freight_port_name(lot.dest)
 return freight_text("Your cargo’s waiting at %s. Load it there.")%freight_port_name(lot.source)

func board_note(row:Dictionary,fallback:String)->String:
 var lot:Dictionary=row.shipment
 if not first_order(lot):return fallback
 if lot.stage==0:
  var quote:=forecast(lot)
  var here:bool=ship.computer.freight_port()==lot.source and not lot.shared
  var action:=t("Take the job and we’ll load up here. You get paid on delivery.") if here else t("Accept and we’ll hold the cargo. Load at the port of origin.")
  if ship.computer.needs_local_ship(row):
   action=L.t("Call your ship to accept","station") if ship.desktop_input else "Call your ship to accept"
  elif row.get("mark_only",false):action=ship.computer.description.text
  elif lot.shared and ship.computer.Quay.collection(lot,ship.computer.freight_port()):return fallback
  return quote+"\n"+action if quote!="" else action
 if lot.stage==3:
  if not shipment_here(lot.dest):return fallback
  var name:=name_for(lot.dest)
  var row_label:String=cargo_label(facts.delivery)+" · "+facts.delivery.call
  if name=="":return row_label+"\n"+received_note(lot.dest)
  var signed:=t("Received")+" · "+name+" · "+row_label
  return signed+"\n"+received_note(lot.dest)+"\n"+t("For another lead, try the freight counter or Dr. Neri.")
 return route_note(lot)

func offer_status(row:Dictionary)->String:
 var lot:Dictionary=row.shipment
 var value:=Proceeds.quote(ship.computer,lot,row.get("haul_estimate",{}))
 if lot.stage==3:return t("Paid  ·  +%d cr")%value
 if value!=lot.fee and (lot.stage!=2 or ship.computer.freight_port()!=lot.dest):
  return Proceeds.Sheet.label("After loan payment ≈%s")%Proceeds.Sheet.cash(value)
 return t("Delivery pays %d credits")%value

# Translate only the display value. All job names, keys and actions are kept
# unchanged in the board and freight model.
func heading(value:String)->String:
 for prefix:String in ["To ","From "]:
  if value.begins_with(prefix):return t(prefix+"%s")%value.trim_prefix(prefix)
 return t(value)

func stock_label(value:String)->String:
 var fields:=value.split("   ·   ")
 if fields.size()==2 and fields[0].ends_with(" incoming") and fields[1].ends_with(" outgoing"):
  return t("%d incoming   ·   %d outgoing")%[fields[0].to_int(),fields[1].to_int()]
 return value

func action(row:Dictionary):
 var pc=ship.computer
 # The narrow counter button has a fixed icon and clips longer labels.
 pc.close_button.text=freight_text("Leave" if L.current()=="ru" and pc.close_button.text=="Close" else pc.close_button.text)
 pc.services_button.text=freight_text("Local services")
 if not row.has("shipment"):return
 var lot:Dictionary=row.shipment
 if pc.action.text=="Unload freight   ·   +%d cr"%lot.fee:
  pc.action.text=freight_text("Unload freight   ·   +%d cr")%Proceeds.quote(pc,lot)
 else:pc.action.text=freight_text(pc.action.text)
