# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Campaign earnings are spent first. Only the shortfall crosses the account
## boundary. No amount read from a campaign can become Sparks or a tradeable kit.
const YardParts=preload("res://scripts/yard_catalog.gd")
const Channel=preload("res://scripts/nearshore/channel.gd")
const Fleet=preload("fleet.gd")
const Armory=preload("armory/payment.gd")
const PENDING:="Confirming payment…"
var pc
var retry_at:=0
var armory:=Armory.new()

func _init(computer) -> void:
 pc=computer

func pending() -> bool:
 return not pc.ship.flight.avionics.world.pending_debit.is_empty()

func linked() -> bool:
 var feed=pc.captain_freight
 return feed.account_enabled() and feed.account_id==feed.host.dispatch_player and feed.profile==pc.ship.profile and not feed.account_id.is_empty()

func total() -> int:
 var w=pc.ship.flight.avionics.world
 var feed=pc.captain_freight
 var available:int=w.captain_credits
 if linked() and feed.spending and feed.ready_manifest and not pending():available+=feed.balance
 return available

func caption() -> String:
 return readout().caption

func account_text(source:String) -> String:
 return preload("game_language.gd").t(source,"account-readout")

# The last manifest can outlive its connection or pilot. Only total() decides
# what can be spent. A pending debit takes precedence even after an offline load.
func readout() -> Dictionary:
 var feed=pc.captain_freight
 var aboard:int=pc.ship.flight.avionics.world.captain_credits
 var available:=total()
 var state:="waiting"
 if pending():state="pending"
 elif not feed.account_enabled():
  state="offline"
  if is_instance_valid(feed.host) and not feed.host.dispatch_player.is_empty():
   state="unavailable"
   for request:Variant in feed.host.pending.values():
    if request is Dictionary and request.get("method")=="workshop.get" and request.get("pilot")==pc.ship.profile:
     state="waiting";break
 elif linked():
  if feed.ready_manifest:state="confirmed" if feed.spending else "unavailable"
  elif feed.read_required and feed.ticket.is_empty() and feed.next_poll>0:state="unavailable"
 var label:String
 match state:
  "pending":label=account_text("Payment pending")
  "confirmed":label=account_text("%d cr")%available
  "offline":label=account_text("Offline · %d")%aboard
  "unavailable":label=account_text("Ship only · %d")%aboard
  _:label=account_text("Checking…")
 return {"state":state,"caption":label,"aboard":aboard,"total":available,
  "account":feed.balance if state=="confirmed" else null}

func armory_total() -> int:
 return armory.available(self)

func pay_armory(offer:Dictionary,at_counter:Callable) -> String:
 return armory.buy(self,offer,at_counter)

const Bill=preload("ship_service/bill.gd")
const Labels=preload("ship_service/labels.gd")
const SERVICES:=Bill.KINDS
const FUEL_PRICE:=Bill.FUEL_PRICE
const FUEL_PER_CREDIT:=1./FUEL_PRICE
const MISSILE_PRICE:=Bill.MISSILE_PRICE
const SERVICE_NAMES:=["Full service","Refuel","Repair","Restock missiles"]
const ICONS:=["tune","fuel","modules","launch"]

static func text(source:String)->String:
 return Labels.L.t(source,"ship-receipts")

static func number(value:float)->String:
 var label:="%.2f"%value
 if label.ends_with("0"):label=label.left(-1)
 return label.replace(".",",") if Labels.L.current() in ["ru","es","pt_BR"] else label

static func fuel_price(in_tank:float,requested:float)->int:
 return Bill.fuel_price(in_tank,requested)

func service_bill(kind:String,limit:=-1)->Dictionary:
 return Bill.quote(pc.ship.flight.avionics,pc.ship.store.model,kind,limit)

func service_price(kind:="service")->int:
 return Bill.total(service_bill(kind))

# The money due, quantity and starting state are all visible before a
# debit. Full service cannot silently become a partial refuel.
func quote(kind:String)->int:
 var cost:=service_price(kind)
 return mini(cost,maxi(1,total())) if kind=="fuel" else cost

func terms(row:Dictionary)->Dictionary:
 if pending() or row.id not in SERVICES or row.get("shift",false):return {}
 var due:=quote(row.id)
 if due<=0 or row.price!=due or due>total() or not pc.ship.store.writable:return {}
 var site:int=pc.freight_port()
 if blocked(row.id,site)!="":return {}
 var current:=service_bill(row.id,due)
 if row.get("bill")!=current:return {}
 var cash:int=pc.ship.flight.avionics.world.captain_credits
 return {"bill":current,"site":site,"credits":total(),"cash":cash,
  "account":pc.captain_freight.account_id if cash<due else ""}

# A short watch at the dock is paid by the local port. Three readings
# still earn a single wage. Use the real flight plan to cover a longer
# return leg when one jump and its reserve would leave the ship stranded.
const SHIFT_PAY:=24*FUEL_PRICE
const CHECKS:=["repair","rearm","fuel"]
var shift_step:=-1
var shift_port:=-1
var shift_pilot:=""
var shift_wage:=0

func cancel_shift()->void:
 shift_step=-1;shift_port=-1;shift_pilot="";shift_wage=0

func shift_target()->float:
 var f=pc.ship.flight
 var a=f.avionics
 var need:float=a.JUMP_COST+f.autopilot.RESERVE
 var day=pc.ship.day
 if day.ready() and day.pilot.course.graduated and not day.parked():
  var goal:Vector3=f.autopilot.contact_goal(f,Channel.HOME)
  var home:int=f.autopilot.fuel_needed(f,Channel.SECTOR,goal)
  if home<=a.TANK:need=maxf(need,home)
  if a.itinerary.active():
   var plan:Dictionary=a.itinerary.forecast(f,a.itinerary.pending)
   if not plan.is_empty() and plan.legs[0].minimum<=a.TANK:
    need=maxf(need,plan.legs[0].minimum)
  elif a.target in a.Regions.BERTH_CONTACT and a.target!=pc.freight_port() and a.itinerary.known(a,a.target):
   var target:int=f.autopilot.fuel_needed(f,a.CATALOG[a.target].sector,f.autopilot.contact_goal(f,a.target))
   if target<=a.TANK:need=maxf(need,target)
 return need

func shift_pay()->int:
 var a=pc.ship.flight.avionics
 return mini(fuel_price(a.fuel,a.TANK),maxi(SHIFT_PAY,fuel_price(a.fuel,shift_target())))

func shift_units()->float:
 var a=pc.ship.flight.avionics
 return Bill.tank_after(a.fuel,shift_pay())-a.fuel

func needs_shift()->bool:
 if pending() or total()!=0:return false
 var a=pc.ship.flight.avionics
 return a.fuel<a.TANK and blocked("fuel",pc.freight_port())=="" and a.fuel<shift_target()

func shift_valid()->bool:
 return needs_shift() and pc.ship.store.writable and pc.ship.profile==shift_pilot and pc.freight_port()==shift_port and shift_wage==shift_pay()

func check_gauge(row:Dictionary)->String:
 if shift_step<0:
  if not row.get("shift",false) or not needs_shift() or not pc.ship.store.writable:return text("Review the new quote.")
  var wage:=shift_pay()
  if row.get("shift_pay",wage)!=wage:return text("Review the new quote.")
  shift_port=pc.freight_port();shift_pilot=pc.ship.profile;shift_step=0;shift_wage=wage
  return ""
 if not shift_valid():
  cancel_shift();return text("Shift cancelled · Check port and balance.")
 if row.id!=CHECKS[shift_step]:return ""
 shift_step+=1
 if shift_step<CHECKS.size():return ""
 var site:=shift_port
 var wage:=shift_wage
 cancel_shift()
 var ship=pc.ship
 var a=ship.flight.avionics
 var w=a.world
 var paid:int=w.pay_local(site,wage)
 var before:float=a.fuel
 # Never draw on a port's reserved freight payments.
 if paid==0:a.fuel=Bill.tank_after(before,wage)
 if not ship.store.save(ship.rows):
  w.undo_local_payment(site,paid);a.fuel=before
  return text("Save failed · Repeat the shift.")
 return text("Dock shift · +%d cr · Select Refuel")%paid if paid else text("Dock shift · +%s fuel")%number(a.fuel-before)

func _repair_label(price_value:int)->String:
 if price_value==0:return Labels.t("Repair")
 if price_value<=500:return text("Minor repairs")
 return text("Overhaul" if price_value>=5000 else "Component repairs")

func list_services()->void:
 var a=pc.ship.flight.avionics
 var offer:=needs_shift()
 if shift_step>=0 and not shift_valid():cancel_shift()
 var fuel:=quote("fuel")
 var repair:=service_price("repair")
 var after:=Bill.tank_after(a.fuel,fuel)
 var units:=number(after-a.fuel)
 var missiles:int=a.RACK_SIZE-a.missiles
 var summaries:=[
  text("Fuel %d · Repairs %d · Missiles %d cr")%[service_price("fuel"),repair,service_price("rearm")],
  text("Tank %s / %d")%[number(after),a.TANK],
  text("Hull %d%% · Fighter %d%%")%[floori(a.hull),floori(a.plant.fighter)],
  "%d / %d  →  %d / %d"%[a.missiles,a.RACK_SIZE,a.RACK_SIZE,a.RACK_SIZE]]
 var notes:=[summaries[0],text("%s fuel · %d cr per unit")%[units,FUEL_PRICE],summaries[2],
  text("%d missiles · %d cr each")%[missiles,MISSILE_PRICE]]
 for i in SERVICES.size():
  var cost:=quote(SERVICES[i])
  var label:=Labels.t(SERVICE_NAMES[i])
  if i==1 and fuel<service_price("fuel"):label=Labels.t("Partial refuel")
  if i==2:label=_repair_label(repair)
  if offer and i==1:
   var wage:=shift_pay()
   var cash:bool=a.world.available_credits(pc.freight_port())>=wage
   var measure:=text("Shift pay · %d cr")%wage if cash else text("Paid in fuel · %s units")%number(shift_units())
   pc.add_entry(Labels.t("Dock shift"),measure,text("Check the hull, the rack and the fuel gauge."),"fuel")
   pc.items.back().merge({"symbol":"fuel","price":0,"verb":Labels.t("Dock shift"),"shift":true,"shift_pay":wage,"cash":cash})
   continue
  var amount:=Labels.t("%d cr")%cost if cost else Labels.t("Ready")
  pc.add_entry(label+"  ·  "+amount,summaries[i],notes[i],SERVICES[i])
  pc.items.back().merge({"symbol":ICONS[i],"price":cost,"verb":label,"bill":service_bill(SERVICES[i],cost)})

func select_service(row:Dictionary)->void:
 if shift_step>=0:
  pc.action.show();pc.action.text=text("Inspect")
  pc.action.disabled=not shift_valid() or row.id!=CHECKS[shift_step]
  var gauge:=Labels.t(["Hull","Missiles","Fuel"][shift_step])
  pc.notice.text=text("Dock shift %d/3 · %s")%[shift_step+1,gauge]
  return
 if row.get("shift",false):
  pc.action.show();pc.action.text=text("Start dock shift")
  pc.action.disabled=not pc.ship.store.writable or not needs_shift()
  pc.notice.text=row.measure+"\n"+row.body if not pc.action.disabled else text("Review the new quote.")
  return
 var reason:=blocked(row.id,pc.freight_port())
 if pending():reason=PENDING
 elif reason=="" and row.price==0:reason=text("Already serviced.")
 elif reason=="" and not pc.ship.store.writable:reason="Save unavailable · No payment taken"
 elif reason=="" and row.price>total():reason=text("Need %d more credits.")%(row.price-total())
 pc.action.show();pc.action.text=row.verb+" · "+Labels.t("%d cr")%row.price
 pc.action.disabled=reason!=""
 pc.notice.text=reason if reason!="" else text("After payment · %d cr")%(total()-row.price)
 if pc.desk.themed and reason=="" and row.id in ["fuel","rearm"]:
  pc.notice.text=row.body+"\n"+pc.notice.text
 if needs_shift():pc.notice.text=text("Take a dock shift to earn fuel.")

func ticket_price(site:int,dest:int) -> int:
 var line=pc.ship.flight.avionics.world.Line
 if site not in line.PORTS:return 0
 if dest<0:dest=line.other(site,line.pier_for(site))
 return maxi(0,2*line.FARE*(line.path_between(site,dest,pc.ship.flight.avionics.world.corridor).size()-1))

func blocked(kind:String,site:int,dest:=-1) -> String:
 var ship=pc.ship
 var a=ship.flight.avionics
 if ship.crew.bridge.guest or ship.flight.remote_helm:return "Return to your own ship."
 if site<0 or site!=pc.freight_port() or pc.visiting():return "Dock your ship here first."
 if kind in ["fuel","service"] and not a.world.devices.online("fuel-loop"):return a.world.devices.hint("fuel-loop")
 if kind=="ticket":
  if not ship.outside or site!=ship.passage_site() or not ship.store.recall.is_empty() or not a.world.passage.is_empty() or ticket_price(site,dest)==0:
   return "Check your passage and departure point."
 elif kind in SERVICES:
  return a.blocker("service")
 elif kind in Fleet.SELLABLE:return Fleet.purchase_block(pc,kind)
 elif kind not in YardParts.FITTINGS or kind in a.installed:return "Module unavailable."
 return ""

func price(kind:String,site:int,dest:int) -> int:
 if kind in Fleet.SELLABLE:return Fleet.MODELS[kind].price
 if kind in SERVICES:return service_price(kind)
 if kind=="ticket":return ticket_price(site,dest)
 return YardParts.FITTINGS[kind].cr

# Keep the original operation names for pre-existing receipts.
static func purpose_for(kind:String) -> String:
 if kind==Armory.KIND:return "outfitting"
 if kind in SERVICES:return "service"
 if kind in Fleet.SELLABLE:return "vessel"
 if kind in ["scanner","economiser","capacitor"]:return kind
 return "outfitting" if kind in YardParts.KITS else kind

func pay(kind:String,site:int,dest:=-1,fuel_limit:=-1) -> String:
 if pending():return PENDING
 var reason:=blocked(kind,site,dest)
 if reason!="":return reason
 var ship=pc.ship
 var w=ship.flight.avionics.world
 var cost:=quote(kind) if kind in SERVICES else price(kind,site,dest)
 # Route previews may request the exact fuel needed. Deliver only a fresh,
 # affordable quote through the normal local/account receipt transaction.
 if kind=="fuel" and fuel_limit>=0:
  if fuel_limit==0 or fuel_limit>cost:return "Balance changed · Review the price again."
  cost=fuel_limit
 if not ship.store.writable:return "Save unavailable · No payment taken"
 if cost>total():return "Need %d more credits."%(cost-total())
 var order:={"purpose":kind,"site":site,"dest":dest,"price":cost,"amount":maxi(0,cost-w.captain_credits)}
 if kind in SERVICES:
  if cost<=0:return text("Already serviced.")
  order.service_quote=service_bill(kind,cost)
  if not Bill.valid(order.service_quote,kind,cost):return text("Review the new quote.")
 if order.amount==0:return deliver(order)
 return _start_debit(order)

# One durable order and one dispatch path for every account shortfall.
func _start_debit(order:Dictionary) -> String:
 var ship=pc.ship
 var w=ship.flight.avionics.world
 var kind:String=order.purpose
 var feed=pc.captain_freight
 if (kind in Fleet.SELLABLE and not feed.vessels) or (purpose_for(kind)=="outfitting" and not feed.outfitting):return "Update the station service to use account credits."
 if not feed.exchange_quote.has("cursor"):return "Checking balance…"
 order.merge({"cursor":int(feed.exchange_quote.cursor),"pilot":feed.account_id,
  "operation_id":Crypto.new().generate_random_bytes(16).hex_encode()})
 if kind==Armory.KIND and not Armory.valid_debit(order):return "Balance changed · Review the price again."
 if kind in SERVICES and not w.valid_debit(order):return text("Review the new quote.")
 # Durably record the exact order first. The next session can retrieve the
 # same receipt even if the game closed between the debit and local delivery.
 w.pending_debit=order
 if not ship.store.save(ship.rows):
  w.pending_debit={}
  return "Save failed · No payment taken"
 retry_at=0
 retry()
 return PENDING

func retry() -> bool:
 var feed=pc.captain_freight
 if not pending() or not linked() or Time.get_ticks_msec()<retry_at:return false
 if not feed.ticket.is_empty() or not feed.host.pending.is_empty() or not pc.ship.store.writable:return false
 var order:Dictionary=pc.ship.flight.avionics.world.pending_debit
 if order.get("purpose")==Armory.KIND and not armory.before_send(self,order):return false
 if order.pilot!=feed.account_id:return false
 feed._send("spend",{"cursor":int(order.cursor),"operation_id":order.operation_id,
  "purpose":purpose_for(order.purpose),"amount":int(order.amount)})
 return true

func settle(data:Dictionary,issue:String) -> void:
 var ship=pc.ship
 var w=ship.flight.avionics.world
 var order:Dictionary=w.pending_debit
 if order.get("purpose")==Armory.KIND:
  armory.settle(self,order,data,issue)
  return
 if order.is_empty() or not linked() or order.pilot!=pc.captain_freight.account_id:return
 retry_at=Time.get_ticks_msec()+5000
 if issue in ["insufficient_credits","credit_quote_changed","payment_changed","unsupported_method","ship_not_issued"]:
  w.pending_debit={}
  if not ship.store.save(ship.rows):w.pending_debit=order
  var refusal:="Balance changed · Review the price again."
  if issue=="unsupported_method":refusal="Update the game host to use account credits."
  elif issue=="ship_not_issued":refusal=text("Payment refused · The ship has not been issued.")
  pc.payment_notice(refusal if w.pending_debit.is_empty() else "Save failed · Payment pending")
 elif issue=="" and data.get("player_id")==order.pilot and data.get("operation_id")==order.operation_id and data.get("amount")==order.amount and data.has("balance"):
  pc.captain_freight.balance=int(data.balance)
  pc.payment_notice(deliver(order))
 else:pc.payment_notice("Payment pending · Reconnecting to dispatch.")

func deliver(order:Dictionary) -> String:
 var ship=pc.ship
 var a=ship.flight.avionics
 var w=a.world
 var kind:String=order.purpose
 var site:=int(order.site)
 var dest:=int(order.dest)
 var cost:=int(order.price)
 var paid:=int(order.amount)
 var before:Dictionary=a.snapshot()
 var shore:int=ship.store.shore_berth
 var transient:=[a.heat,a.shield_delay,a.plant.bypass,a.plant.boost_left,a.plant.cooldown]
 var old_passage:Dictionary=w.passage
 var old_pending:Dictionary=w.pending_debit
 var credits:int=w.captain_credits
 var reserve:int=w.ports[str(site)].credits
 w.pending_debit={}
 w.bank_inflow+=paid
 w.captain_credits+=paid
 # If a traveler moved or the quote changed in transit, the confirmed
 # shortfall remains spendable here. Never force a new ticket or a new price.
 var result:=text("Order changed · %d cr kept in wallet")%paid
 var prior_log:Array=w.record.maintenance
 var serviced:=false
 var valid_price:bool
 if kind in SERVICES:
  if order.has("service_quote"):
   valid_price=Bill.valid(order.service_quote,kind,cost) and Bill.normalize(order.service_quote)==service_bill(kind,cost)
  else:valid_price=paid>0 and Bill.legacy_matches(a,kind,cost)
 else:valid_price=cost==price(kind,site,dest)
 var fulfilled:bool=blocked(kind,site,dest)=="" and valid_price and w.captain_credits>=cost
 if fulfilled:
  if kind=="ticket":
   if w.Line.buy(w,site,dest):
    ship.store.shore_berth=-1
    result="Ticket issued · Pier "+ship.ferry.Line.PIERS[ship.ferry.line_id]
  else:
   w.captain_credits-=cost
   w.ports[str(site)].credits+=cost
   if kind in SERVICES:
    serviced=true
    w.record.maintenance=prior_log.slice(maxi(0,prior_log.size()-w.record.HISTORY+1))
    w.record.maintenance.append({"kind":kind,"cost":cost,"site":site,"at":w.now,"ship":Fleet.MODELS[ship.store.model].title})
    match kind:
     "fuel":
      a.fuel=Bill.tank_after(a.fuel,cost) if order.has("service_quote") else minf(a.TANK,a.fuel+4.*cost)
      result=text("Tank %s / %d")%[number(a.fuel),a.TANK]
     "repair":
      a.repair_plant()
      result=text("Ship and fighter repaired")
     "rearm":
      a.missiles=a.RACK_SIZE
      result=text("Missiles restocked")
     _:
      a.restore_plant()
      result=text("Service complete · Tank full")
   elif kind in Fleet.SELLABLE:
    ship.store.parked[kind]=Fleet.build_order(ship.store,ship.flight.berth)
    result=Fleet.MODELS[kind].title+" ready · Select Board to change ships"
   else:
    a.fittings.append(kind);a.installed.append(kind)
    result=YardParts.FITTINGS[kind].name+" fitted"
  if cost>0:result+=" · −"+(Labels.t("%d cr")%cost if serviced else "%d cr"%cost)
  ship.store.systems=a.snapshot()
 if ship.store.save(ship.rows):
  if fulfilled and kind in YardParts.FITTINGS:ship._sync_service_deck()
  return result
 w.bank_inflow-=paid
 w.captain_credits=credits;w.ports[str(site)].credits=reserve
 w.passage=old_passage;w.pending_debit=old_pending
 ship.store.shore_berth=shore
 if fulfilled:
  if kind in Fleet.SELLABLE:ship.store.parked.erase(kind)
  ship.store.systems=before
  a.fittings=before.fittings;a.installed=before.installed
 if serviced:
  w.record.maintenance=prior_log
  a.plant.restore(before.plant);a.hull=before.hull;a.shield=before.shield
  a.fuel=before.fuel;a.missiles=before.missiles
  a.heat=transient[0];a.shield_delay=transient[1];a.plant.bypass=transient[2]
  a.plant.boost_left=transient[3];a.plant.cooldown=transient[4]
 return "Save failed · Payment pending" if paid else "Save failed · No payment taken"
