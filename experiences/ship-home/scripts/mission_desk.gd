# SPDX-License-Identifier: GPL-3.0-or-later
extends "mission_tickets.gd"
## The three offices route existing jobs. No extra ledger or reward currency.
const Tales=preload("signal_tales/words.gd")
const Rooms=preload("station_rooms.gd")
const Board=preload("drift_board.gd")
const Siskin=preload("siskin/radio.gd")
const DESKS=["All","Operations","Research","Logistics"]
# Office filters are archetypes, not the passenger or sender in a selected job.
const CAST=[{},{"id":"office/operations","model":"Kimono_Female"},
 {"id":"office/research","model":"Casual_Female"},{"id":"office/logistics","model":"OldClassy_Male"}]
var selected:=0
var counts:=[0,0,0,0]
var office_focus:Dictionary={}
var _dispatch:Dictionary={}

func filter(group:int) -> void:
 if group==selected or counts[group]==0:return
 if pc.index>=0 and pc.index<pc.items.size():
  var current:Dictionary=pc.items[pc.index]
  office_focus[selected]=[current.id,current.get("id_check"),current.get("lot"),pc.index]
 pc.freight.clear_result()
 selected=group;pc.index=0;pc.scroll.scroll_vertical=0;pc.confirmation.clear()
 pc.refresh()
 if pc.page!=pc.BOARD or pc.items.is_empty() or not office_focus.has(selected):return
 var saved:Array=office_focus[selected]
 var n:int=pc.items.find_custom(func(r):return r.id==saved[0] and r.get("id_check")==saved[1] and r.get("lot")==saved[2])
 pc.select(n if n>=0 else mini(saved[3],pc.items.size()-1))

func cycle(direction:int) -> void:
 for i in range(1,5):
  var group:=posmod(selected+i*direction,4)
  if counts[group]>0:filter(group);return

func has_contacts(computer,site:int) -> bool:
 return Rooms.STAFF.has(computer.ship.flight.avionics.CATALOG[site].site)

func contact(computer,site:int) -> void:
 if not has_contacts(computer,site):return
 var a=computer.ship.flight.avionics
 var port:int=a.CATALOG[site].site
 var staff:Dictionary=Rooms.STAFF[port]
 var vessel:String=a.CATALOG[staff.contact].name
 # Same identity, model and uniform as StationRooms' resident at this berth.
 var person:={"id":"station/%d/contact"%port,"model":staff.model,"uniform":staff.color}
 computer.add_entry(L.t(staff.name,"conversation"),vessel,
  L.t(staff.report,"contact-signs")+"\n"+a.world.transmission(staff.contact),"staff")
 computer.items.back().merge({"contact":staff.contact,"person":person,"symbol":"chat","cta":L.t("Track %s","insets-paper")%vessel})

func label_rows(start:int,group:int,icon:String) -> void:
 for i in range(start,pc.items.size()):
  var row:Dictionary=pc.items[i]
  row.office=group
  if not row.has("symbol"):row.symbol=icon

func biology(active_only:bool):
 var survey=pc.ship.survey
 for key in survey.JOBS:
  if survey.complete(key) or (active_only and not survey.accepted(key)):continue
  var job:Dictionary=survey.request(key)
  pc.add_entry(t(job.name),t("Dr. Neri")+"   ·   "+(t("Active") if job.active else "Echo Orchard"),t(job.tip if job.active else job.offer),key)
  pc.items.back().merge({"biology":true,"active":job.active,"symbol":job.symbol})

func research(site:int) -> void:
 var w=pc.ship.flight.avionics.world
 var start:int=pc.items.size()
 if not pc.visiting() and (w.survey.active<0 or w.survey.BRIEFS[w.survey.active][0]==site):pc.add_survey_offers()
 if site==w.Trip.LAB:
  biology(false)
  pc.add_expedition(w)
  if pc.page==pc.RESEARCH:preload("meridian_watch/study.gd").offer(pc)
 label_rows(start,2,"scan")

# A priced recommendation is an actual offer. A link without a quoted lot
# still opens the exchange. Validate price, attempt and custody again on click.
func submit_freight(shown:Dictionary):
 var feed=pc.captain_freight
 if not pc.use_shared_freight() or not feed.ready_manifest or feed.writing or feed.site!=pc.freight_port():return
 var lot:Dictionary=pc.freight.manifest()
 if lot.is_empty():lot=pc.freight.shared_offer()
 var site:int=pc.freight_port()
 if shown!=lot or lot.is_empty() or site!=(pc.Quay.booking_site(lot,site) if lot.stage==0 else pc.freight.destination(lot)):
  pc.refresh();pc.notice.text=pc.Quay.t(pc,"Listing changed");return
 feed.submit({"freight_op":["reserve","load","deliver"][lot.stage],"lot":lot.id,"fee":lot.fee,"attempt":lot.attempt,"shipment":lot},pc.freight_port())

func _card(event:Dictionary)->bool:
 return event.code=="ready" and (pc.freight.starting() or pc.Quay.collection(event.lot,event.site))

func refresh_carrier():
 if pc.items.is_empty():return
 var row:Dictionary=pc.items[pc.index]
 var old_slot:int=pc.index
 # A pending command keeps its disabled button. Even with equal balances
 # and no active freight, the observed carrier or local lot may have changed.
 if pc.captain_freight.writing and row.has("shipment"):
  if row.id=="native-freight":pc.draw_selection()
  return
 var event:Dictionary=pc.Quay.describe(pc)
 if row.id=="orbit-job" and not row.active and _dispatch==event:return
 var held:Dictionary=pc.freight.manifest() if event.code=="held" else {}
 if _card(event):held=event.lot
 var carrier:int=pc.items.find_custom(func(item):return item.id=="native-freight")
 if _dispatch==event and pc.atlas_count.text==pc.wallet.caption() and (carrier<0 or pc.items[carrier].get("shipment",{})==held) and pc.freight.paid.is_empty():
  if row.id=="native-freight":pc.draw_selection()
  return
 pc.refresh()
 if not pc.freight.paid.is_empty():return
 if row.id=="native-freight" and row.get("shipment",{}).get("stage")==0 and event.code!="held":
  pc.Quay.restore_offer(pc,row,old_slot)
  return
 var slot:int=pc.items.find_custom(func(item):return item.id==row.id and item.get("id_check")==row.get("id_check") and item.get("lot")==row.get("lot"))
 if slot>=0:pc.select(slot)
 elif row.has("quay_op") and not pc.items.is_empty():pc.select(mini(old_slot,pc.items.size()-1))

static func _office(family:String) -> int:
 if family=="mining":return 3
 return 2 if family in ["assay","recorder"] else 1

func populate(site:int) -> void:
 var w=pc.ship.flight.avionics.world
 var book=w.orbital
 pc.order_watch=int(w.now/w.Orders.SHIFT)
 if book.job.is_empty():
  for offer in book.board_offers(w,site):
   Board.add_work(pc,offer,false)
   pc.items.back().office=_office(offer.family)
 elif book.job.port==site and not pc.visiting():
  Board.accepted(pc)
  label_rows(0,_office(book.job.family),"radio")
 research(site)
 var start:int=pc.items.size()
 _dispatch={}
 if pc.use_shared_freight() and not pc.visiting():
  _dispatch=pc.Quay.describe(pc)
  pc.add_entry(_dispatch.title,pc.Quay.label(pc,"freight"),_dispatch.reason,"native-freight")
  var cargo:Dictionary=pc.freight.manifest() if _dispatch.code=="held" else {}
  if _card(_dispatch):cargo=_dispatch.lot
  if not cargo.is_empty():
   pc.items.back().shipment=cargo
   pc.items.back().quay_scope=_dispatch.scope
   pc.items.back().name="Carrier · "+cargo.cargo
 elif not pc.use_shared_freight() and (not pc.visiting() or w.cargo_contract()==""):pc.add_freight_orders(w)
 if not pc.ship.crew.bridge.guest and site==(pc.local_port() if pc.visiting() else pc.freight_port()):
  if _dispatch.is_empty():_dispatch=pc.Quay.describe(pc)
  pc.items.append_array(pc.Quay.rows(pc,_dispatch))
 if w.Service.station(site) and not pc.visiting():
  pc.add_entry("Passenger lounge","Departures","Review groups waiting for a flight at this station.","lounge")
  pc.items.back().symbol="user"
 label_rows(start,3,"cargo")
 if not pc.ship.crew.bridge.guest and site in [w.Ticket.ORCHARD,w.Ticket.COUNCIL]:
  pc.PassageDesk.offer(pc,w)
 if site in w.Line.PORTS:pc.TransitDesk.offer(pc)
 if selected in [0,3]:
  # Surface paid work before blocked freight. The guide still has final priority.
  if _dispatch.get("code") not in ["ready","held"]:
   var shift:int=pc.items.find_custom(func(row):return row.get("quay_op")=="shift" and row.quay_terms.pay>0)
   if shift>0:pc.items.push_front(pc.items.pop_at(shift))
  pc.freight.promote(pc.items)
 var offered:Array=pc.items.duplicate()
 counts.fill(0);counts[0]=offered.size()
 for row in offered:counts[row.office]+=1
 if counts[selected]==0 and pc.desk_key!="ray_atlas":selected=0
 if selected:pc.items.assign(offered.filter(func(row):return row.office==selected))
 pc.atlas_count.text=pc.wallet.caption()
 pc.latest_label.text=pc.Quay.place(pc,site)+"   /   "+("All offices" if not selected else DESKS[selected])
 if selected:
  var known:=false
  for receipt in book.receipts.values():
   var office:=_office(receipt.family)
   if office==selected and receipt.port==site:known=true
  if selected==3:known=known or w.record.worked_at(site) or w.deliveries.any(func(r):return r.dest==site or r.source==site)
  pc.latest_label.text+="   ·   "+("Returning pilot" if known else "First contract")

func logbook() -> void:
 var w=pc.ship.flight.avionics.world
 # Only settled work belongs in Reports. The source of truth for the
 # current assignment, route, or withdrawal is the personal journal.
 pc.PassageDesk.logbook(pc,w)
 pc.add_delivery_log(w)
 Board.history(pc)
 if w.rescue_story=="delivered":pc.add_entry(Tales.t("The Lark"),Tales.t(w.Rescue.LABEL["delivered"]),Tales.t(w.Rescue.JOURNAL["delivered"]),"lark")
 if w.cat_story=="returned":pc.add_entry(Tales.t("Black Cat"),Tales.t(w.Cat.LABEL["returned"]),Tales.t(w.Cat.JOURNAL["returned"]),"black-cat")
 for i in range(w.record.maintenance.size()-1,-1,-1):
  var receipt:Dictionary=w.record.maintenance[i]
  var kind:int=pc.wallet.SERVICES.find(receipt.kind)
  pc.add_entry(pc.wallet.SERVICE_NAMES[kind],"%s   ·   −%d cr"%[w.R.CONTACTS[receipt.site].name,receipt.cost],
   "%s   ·   Flight clock  %02d:%02d:%02d"%[receipt.ship,receipt.at/3600,receipt.at/60%60,receipt.at%60],"service-receipt-"+str(i))
  pc.items.back().service_receipt=true

func signals() -> void:
 var a=pc.ship.flight.avionics
 var w=a.world
 for packet in w.calls.inbox(w):
  Board.add_work(pc,packet.plan,false,packet)
 if Siskin.recorded(w):pc.items.append(Siskin.entry())
 if a.received_from>=0 and a.received_waypoint>=0 and w.FLEET.has(a.received_from):
  var sos:bool=w.phase_of(a.received_from)=="distress"
  pc.add_entry(a.CATALOG[a.received_from].name,("Distress call" if sos else "Flight plan received"),w.transmission(a.received_from),"transmission")
  pc.items.back().merge({"symbol":"sos" if sos else "radio","source":a.received_from,"waypoint":a.received_waypoint,
   "contact":a.received_from if sos else a.received_waypoint,"cta":"Track ship" if sos else "Track destination"})
 if w.lark_phase()=="answered":pc.add_entry("Distress call · The Lark",Tales.t(w.Rescue.LABEL[w.lark_phase()]),Tales.t(w.Rescue.JOURNAL[w.lark_phase()]),"lark")
 if w.cat_phase() in ["found","called"]:pc.add_entry("Unknown transmission",Tales.t(w.Cat.LABEL[w.cat_phase()]),Tales.t(w.Cat.JOURNAL[w.cat_phase()]),"black-cat")
 pc.add_entry("Radio scanner","Tune manually","","quiet")
