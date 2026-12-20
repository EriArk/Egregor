# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Chapter two observes the freight and discovery receipts. Nothing here can
## book a shipment, move stock, launch a ship or credit either wallet.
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

func t(source:String)->String:
 if coach==null or not ship.desktop_input:return source
 if source in ["Back","Local services","Close","%d cr","%d credits","Confirm","Services"]:return L.t(source,"ferries")
 var translated:=L.t(source,"payday")
 if translated==source:translated=L.t(source,"mission")
 return L.t(source,"goods") if translated==source else translated

func setup(guide):
 coach=guide
 ship.computer.freight.delivered.connect(received)
 ship.store.saved.connect(discovered)

func owner_here()->bool:
 return coach!=null and coach.trip.story.available()

func reset(saved):
 facts={};deferred={};display.clear()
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
  else:
   if not ship.store.field_scans.has(row.id) or not row.get("sample") is bool:continue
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
 if not owner_here() or facts.has(key) or deferred.has(key):return
 deferred[key]=row
 if not facts.has("first") and not deferred.has("first"):deferred.first=key
 if write(deferred):deferred={}

func received(pilot:String,lot:Dictionary):
 if pilot!=coach.pilot or not owner_here() or facts.has("delivery"):return
 if lot.get("stage")!=2 or lot.get("units",0)<1:return
 var w=ship.flight.avionics.world
 if not lot.shared and not w.deliveries.any(func(r):return r.family=="freight" and r.id==lot.id and r.dest==lot.dest):return
 note("delivery",{"source":lot.source,"dest":lot.dest,"id":lot.id,"cargo":lot.cargo,"units":lot.units,
  "fee":lot.fee,"shared":lot.shared,"call":coach.trip.story.callsign()})

func discovered():
 if not owner_here():return
 var key:String=ship.store.last_scan
 if last_scan==key:return
 last_scan=key
 if not ship.outside or not ship.store.field_scans.has(key) or coach.trip.progress.decision!="started":return
 if not coach.trip.progress.field_only and coach.trip.progress.chapter not in ["shore","scanner","sample","hold"]:return
 field(key)

func field(key:String):
 if not owner_here() or key=="" or not ship.store.field_scans.has(key):return
 var sample:bool=not ship.store.field_cargo(key).get(key,{}).get("days",[]).is_empty()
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
 if not deferred.is_empty() and ship.store.writable:
  if write(deferred):deferred={}
  else:elapsed=8.
 display.update(self)

func name_for(site:int)->String:
 var berth:int=ship.flight.Regions.CONTACTS[site].site
 if not preload("station_rooms.gd").PORTS.has(berth):return ""
 return t(STAFF.get(berth,"Mara" if berth%2 else "Sena"))

func shipment_here(site:int)->bool:
 return owner_here() and facts.get("delivery",{}).get("dest")==site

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

func forecast(lot:Dictionary)->String:
 var clerk:=name_for(lot.dest)
 if clerk=="":return ""
 var name:String=ship.flight.Regions.CONTACTS[lot.dest].name
 var quote:=t("We need this shipment on the next shift.")
 if lot.dest==ship.flight.Regions.BERTH_CONTACT[ship.flight.lab.SITE]:quote=t("We need supplies for the sample lab.")
 return "%s  ·  %s\n%s"%[clerk,name,quote]

func received_note(site:int)->String:
 if not shipment_here(site):return ""
 var row:Dictionary=facts.delivery
 var w=ship.flight.avionics.world
 if not row.shared:
  var lot:Dictionary=w.supply.lots.get(row.id,{})
  if not lot.is_empty() and lot.carrier==w.CAPTAIN:
   for run:Dictionary in lot.runs:
    if run.done>=0:
     var product:String=w.port_service(site).get("product","")
     return t("Your share: %d. The crew made %d × %s.")%[run.used,run.made,t(product)] if product!="" else t("Your shipment went into production.")
   if w.supply.pending(lot):return t("The crew is using your shipment now.")
   var recipe:Dictionary=w.port_service(site)
   if recipe.get("inputs",{}).has(lot.good):
    var stock:Array=w.ports[str(site)].stock
    for kind:int in recipe.inputs:
     var gap:int=recipe.inputs[kind]+w.reserved_exports(site,kind)-stock[kind]
     if gap>0:return t("Still needed: %d × %s.")%[gap,t(w.GOODS[kind].capitalize())]
    return t("Enough supplies for a shift.")
 return t("Your crate is at the freight counter.")

func visit(site:int,answer:String)->bool:
 var history:Dictionary=facts.get("visits",{}).duplicate()
 history[str(site)]=answer
 return write({"visits":history})

func brief()->String:
 if not owner_here():return ""
 var survey:=""
 if facts.has("study"):
  var entry:Dictionary=facts.study
  var lab:int=ship.flight.Regions.BERTH_CONTACT[ship.flight.lab.SITE]
  survey=t("Dr. Neri has your report by the aquarium at %s. %s · %s.")%[ship.flight.Regions.CONTACTS[lab].name,t(entry.id.capitalize()),entry.call]
 if facts.has("delivery"):
  var entry:Dictionary=facts.delivery
  var person:=name_for(entry.dest)
  if person!="":
   var port:String=ship.flight.Regions.CONTACTS[entry.dest].name
   if survey=="":return t("%s received your delivery at %s. Meet at the freight counter or visit Dr. Neri.")%[person,port]
   var receipt:=t("Shipment received at %s by %s.")%[port,person]
   return survey+"\n"+receipt if facts.get("first")=="study" else receipt+"\n"+survey
 return survey

func first_order(lot:Dictionary)->bool:
 if not owner_here() or not lot.has_all(["id","source","dest","units","fee","stage","shared"]):return false
 if facts.has("delivery"):return facts.delivery.id==lot.id and facts.delivery.shared==lot.shared
 return true

func board_note(row:Dictionary,fallback:String)->String:
 var lot:Dictionary=row.shipment
 if not first_order(lot):return fallback
 var target:int=ship.computer.freight.destination(lot)
 var port:int=ship.computer.freight_port()
 if lot.stage==0:
  var quote:=forecast(lot)
  var action:=t("Accept to load here. Payment on delivery.") if port==lot.source and not lot.shared else t("Accept to reserve. Load at the pickup port.")
  if quote!="":return quote+"\n"+action
  return action
 if lot.stage==3:
  if not shipment_here(lot.dest):return fallback
  var name:=name_for(lot.dest)
  return t("%s signed for your shipment.")%name+"\n"+received_note(lot.dest)+"\n"+t("Meet at the freight counter or visit Dr. Neri.") if name!="" else fallback
 if target==port:
  return t("Unload here to receive payment.") if lot.stage==2 else t("Load your reservation before departure.")
 return t("Deliver to %s. Unload there to get paid.")%ship.flight.Regions.CONTACTS[lot.dest].name if lot.stage==2 else t("Collect your shipment at %s.")%ship.flight.Regions.CONTACTS[lot.source].name

func offer_status(row:Dictionary)->String:
 var lot:Dictionary=row.shipment
 if lot.stage==3:return t("Paid  ·  +%d cr")%lot.fee
 return t("Delivery pays %d credits")%lot.fee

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
 pc.close_button.text=t("Leave") if ship.desktop_input and L.current()=="ru" and pc.close_button.text=="Close" else t(pc.close_button.text)
 pc.services_button.text=t("Local services")
 if not row.has("shipment"):return
 var lot:Dictionary=row.shipment
 if pc.action.text=="Unload freight   ·   +%d cr"%lot.fee:
  pc.action.text=t("Unload freight   ·   +%d cr")%lot.fee
 else:pc.action.text=t(pc.action.text)
