# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Campaign earnings are spent first. Only the shortfall crosses the account
## boundary. No amount read from a campaign can become Sparks or a tradeable kit.
const YardParts=preload("res://scripts/yard_catalog.gd")
const Channel=preload("res://scripts/nearshore/channel.gd")
const Fleet=preload("fleet.gd")
const Armory=preload("armory/payment.gd")
const Shift=preload("port_pay/shift.gd")
const Repair=preload("port_pay/dock_repair.gd")
const ManifestMoney=preload("port_pay/manifest.gd")
const Money=preload("port_pay/settlement.gd")
const PaymentV2=preload("port_pay/protocol.gd")
const Checkout=preload("port_pay/checkout.gd")
const Fare=preload("port_pay/fare.gd")
const PENDING:="Confirming payment…"
var pc
var retry_at:=0
var armory:=Armory.new()
var checkout:=Checkout.new()

func _init(computer) -> void:
 pc=computer

func _order()->Dictionary:
 var w=pc.ship.flight.avionics.world
 return w.pending_debit if not w.pending_debit.is_empty() else Fare.active(w)

func pending() -> bool:
 return not _order().is_empty()

func protected_ticket()->bool:
 return Fare.protected(pc.ship.flight.avionics.world)

func ticket_hint()->String:
 return Shift.t("Finish your ferry trip first.")

func ticket_action(op:String,site:int,number:int)->String:
 return Fare.action(self,op,site,number)

func linked() -> bool:
 var feed=pc.captain_freight
 if not feed.account_enabled() or feed.account_id!=feed.host.dispatch_player or feed.profile!=pc.ship.profile or feed.account_id.is_empty():return false
 var pilot=Armory.Identity.pilot_of(pc.ship)
 return ManifestMoney.owner(pilot,feed.profile,feed.account_id)

func _confirmed() -> bool:
 var feed=pc.captain_freight
 return linked() and feed.ready_manifest and Money.whole(feed.balance)

func _spendable() -> bool:
 var feed=pc.captain_freight
 return not pending() and _confirmed() and feed.spending and Money.whole(feed.exchange_quote.get("cursor"))

func total() -> int:
 var cash:int=pc.ship.flight.avionics.world.captain_credits
 return cash+int(pc.captain_freight.balance) if _spendable() else cash

func caption() -> String:
 return readout().caption

func account_text(source:String) -> String:
 return preload("game_language.gd").t(source,"account-readout")

# Unknown is not zero. Never expose another pilot's cached balance. Only a
# fresh manifest can identify a gift, and only dispatch sets exchange rights.
func readout() -> Dictionary:
 var feed=pc.captain_freight
 var w=pc.ship.flight.avionics.world
 var order:=_order()
 var aboard:int=w.captain_credits
 var available:=aboard
 var state:="waiting"
 var refund:bool=order.get("refund",false)
 var held:=maxi(0,Money.escrow(order))
 if protected_ticket() and not w.passage.is_empty() and PaymentV2.external_hold(w.passage)>0:
  held=int(w.passage.payment.local)+maxi(0,Money.escrow(w.pending_debit))
 var due:=int(order.get("amount",0))
 var confirmed:Variant=null
 var starter:Variant=null
 var eligible:Variant=null
 if pending():
  state="pending"
  if refund and _confirmed():confirmed=int(feed.balance)
 elif not feed.account_enabled():
  state="offline"
  if is_instance_valid(feed.host) and not feed.host.dispatch_player.is_empty():
   state="unavailable"
   for request:Variant in feed.host.pending.values():
    if request is Dictionary and request.get("method")=="workshop.get" and request.get("pilot")==pc.ship.profile:
     state="waiting";break
 elif linked():
  if _confirmed():
   confirmed=int(feed.balance)
   var quote_data:Dictionary=feed.exchange_quote
   state="confirmed" if feed.spending and Money.whole(quote_data.get("cursor")) else "unavailable"
   if state=="confirmed":available+=int(confirmed)
   if "starter_remaining" in feed and Money.whole(feed.starter_remaining,0,confirmed):
    starter=int(feed.starter_remaining)
   if quote_data.get("policy")=="carrier-v1" and Money.whole(quote_data.get("eligible"),0,confirmed):
    eligible=int(quote_data.eligible)
  elif feed.read_required and feed.ticket.is_empty() and feed.next_poll>0:state="unavailable"
 var label:String
 var detail:String
 match state:
  "pending":
   label=Shift.t("Refund unconfirmed") if refund else account_text("Payment pending")
   detail=Shift.t("Account refund unconfirmed · %d cr")%due if refund else Shift.t("Payment pending · %d cr")%int(order.get("price",due))
   if order.get("phase")=="paid":detail=Checkout.owed(self,order)
   elif order.get("action")=="cancel":detail=Shift.t("Cancelling order…")
   elif order.get("purpose")=="ticket" and PaymentV2.tagged(order):detail=Shift.t("Checking your ticket…")
   elif _return_cash()>=0:detail+=" · "+str(Shift.R.CONTACTS[int(order.site)].name)
  "confirmed":
   label=account_text("%d cr")%available
   detail=account_text("Account confirmed · %d cr")%confirmed
  "offline":
   label=account_text("Offline · %d")%aboard
   detail=account_text("Offline · Ship funds only.")
  "unavailable":
   label=account_text("Ship only · %d")%aboard
   detail=Shift.t("Account unavailable · %d cr")%confirmed if confirmed!=null else account_text("Account unavailable · Ship funds only.")
  _:
   label=account_text("Checking…")
   detail=account_text("Waiting for the account balance…")
 var lines:=[account_text("Aboard · %d cr")%aboard,detail]
 if refund and confirmed!=null:lines.append(Shift.t("Account unavailable · %d cr")%confirmed)
 if starter!=null and starter>0:lines.append(Shift.t("Includes %d starter cr · Purchases only")%starter)
 return {"state":state,"caption":label,"aboard":aboard,"total":available,"detail":"\n".join(lines),
  "account":confirmed if state=="confirmed" else null,"confirmed":confirmed,"starter":starter,
  "eligible":eligible,"unavailable":0 if state=="confirmed" else confirmed,
  "held_local":held,"pending_account":due,"refund":refund}

# A private receipt on the pilot's own copy of the new card. Never
# allocate money, start a purchase or infer a grant from the total.
func handover() -> Dictionary:
 var funds:=readout()
 var note:=""
 if funds.state=="confirmed" and funds.starter!=null:
  if funds.starter==ManifestMoney.STARTER:
   note=Shift.t("Starter credit on account · %d cr")%int(funds.starter)
  else:
   note=Shift.t("Starter credit left · %d of %d cr")%[int(funds.starter),ManifestMoney.STARTER]
 elif funds.state=="offline" and funds.total==0:
  var shift:=port_shift_offer()
  if shift.get("id")==Shift.JOB and shift.pay>0:
   note=Shift.t("Dock inspection pays %d cr")%int(shift.get("expected",shift.pay))
 var line:String=funds.caption
 if funds.state=="confirmed":line=Shift.t("Available · %d cr")%int(funds.total)
 elif funds.state=="offline":line=account_text("Aboard · %d cr")%int(funds.aboard)
 return {"balance":line,"note":note}

func payment_split(cost:int) -> Dictionary:
 if cost<=0 or cost>total():return {}
 return Money.split(cost,pc.ship.flight.avionics.world.captain_credits)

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

static func _original_invoice(order:Dictionary)->bool:
 return not order.has("split_v") and (order.get("purpose") in Fleet.SELLABLE \
  or order.get("purpose") in YardParts.KITS or order.has("service_quote"))

# A pre-split purchase still needs its original local share on return.
# At another pump only later local earnings can fund the trip back.
func _return_cash()->int:
 var w=pc.ship.flight.avionics.world
 var order:Dictionary=w.pending_debit
 if not _original_invoice(order) or not w.valid_debit(order) or order.site==pc.freight_port():return -1
 if not ManifestMoney.owner(Armory.Identity.pilot_of(pc.ship),pc.ship.profile,order.pilot):return -1
 return maxi(0,w.captain_credits-(int(order.price)-int(order.amount)))

# Cap fuel by spendable cash. Keep the full service offer intact.
func quote(kind:String)->int:
 var cost:=service_price(kind)
 if kind!="fuel":return cost
 var spare:=_return_cash()
 return mini(cost,maxi(1,spare if spare>=0 else total()))

func terms(row:Dictionary)->Dictionary:
 if _waiting_debit(row.id) or row.id not in SERVICES or row.get("shift",false):return {}
 var due:=quote(row.id)
 if due<=0 or row.price!=due or due>total() or not pc.ship.store.writable:return {}
 var site:int=pc.freight_port()
 if blocked(row.id,site)!="":return {}
 var current:=service_bill(row.id,due)
 if row.get("bill")!=current:return {}
 var cash:int=pc.ship.flight.avionics.world.captain_credits
 var split:=payment_split(due)
 if row.has("split") and row.split!=split:return {}
 return {"bill":current,"site":site,"credits":total(),"cash":cash,"split":split,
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
var _opening_port:=false
var _inspection:Dictionary={}
var _readings:Array=[]
var _shift_world:int=0
var _shift_cash:=false

# An inspection does not require a cargo slot, a pump, an empty wallet or
# permission to debit the account. The old emergency watch remains in Repair.
func _inspection_card(raw:Dictionary)->Dictionary:
 var card:=Shift.describe(raw)
 if card.is_empty():return card
 # Never replace the signed wage. A view may quote the amount that
 # reaches this captain after a voluntary loan payment.
 var view:=preload("yard_finance/additional.gd").inspection_preview(pc,raw)
 if view.has("expected") and view.expected!=card.pay:
  card.expected=view.expected
  card.measure=Shift.Outcome.cash(view.expected)
 return card

func port_shift_offer()->Dictionary:
 if pc.access.local_only() or not pc.ship.day.ready() or not pc.ship.day.pilot.course.graduated:return {}
 # A passenger can work at this bench, never inspect or refuel the parked ship.
 if pc.visiting():
  if pc.page!=pc.BOARD or pc.ship.riding or pc.local_port()<0:return {}
  var bench:=Repair.offer(pc)
  return bench if bench.get("site")==pc.local_port() else {}
 var offer:=_inspection_card(Shift.offer(pc))
 if not offer.is_empty():return offer
 if pc.ship.store.writable and needs_shift():
  var wage:=shift_pay()
  var site:int=pc.freight_port()
  var cash:=_emergency_cash(site,wage)
  # Keep fuel relief in Maintenance. Prefer a funded job on the board.
  if not cash and pc.page==pc.BOARD:
   var repair:=Repair.offer(pc)
   if not repair.is_empty():return repair
  return {"name":Labels.t("Dock shift"),"site":site,"payer":site,"price":0,"pay":wage if cash else 0,
   "measure":text("Shift pay · %d cr")%wage if cash else text("Paid in fuel · %s units")%number(shift_units()),
   "body":text("Check the hull, the rack and the fuel gauge."),"emergency":true}
 return Repair.offer(pc)

func port_shift_receipt(site:int=-1,first:=false)->Dictionary:
 if site<0:site=pc.freight_port()
 var w=pc.ship.flight.avionics.world
 var port:Dictionary=w.ports.get(str(site),{})
 if not Shift.valid(port,site,w.now) or not Repair.valid(port,site,w.now):return {}
 var bench:=Repair.receipt(port,site,first)
 if not port.has(Shift.KEY):return bench
 var receipt:Dictionary=port[Shift.KEY].first if first else port[Shift.KEY].last
 if not bench.is_empty() and (bench.at<receipt.at if first else bench.at>=receipt.at):return bench
 return {"site":site,"at":int(receipt.at),"pay":Shift.take_home(receipt),"payer":int(receipt.payer),
  "name":Shift.t("Dock inspection"),"measure":Shift.paid(receipt)}

func inspecting_port()->bool:
 return _opening_port or (not _inspection.is_empty() and pc.visible and pc.page==pc.MAINTENANCE)

func port_shift_available()->bool:
 return not port_shift_offer().is_empty()

func open_port_shift()->bool:
 # A journal or conversation closes just before this call. Retain its
 # payer through open(), which resets the old page and redraws the desk.
 _opening_port=true
 var opened:=_open_port_shift()
 _opening_port=false
 if not opened:Shift.release(pc)
 return opened

func _open_port_shift()->bool:
 var offer:=port_shift_offer()
 if offer.is_empty():return false
 if offer.get("id")==Repair.WORK:
  if not pc.visible or pc.page!=pc.BOARD:
   pc.remember_service(pc.BOARD)
   pc.open(pc.BOARD,0)
  return pc.dock_rig.begin(offer)
 pc.remember_service(pc.MAINTENANCE)
 pc.open(pc.MAINTENANCE,1)
 if not pc.visible or pc.page!=pc.MAINTENANCE:return false
 if offer.get("emergency",false):return true
 var current:=Shift.offer(pc)
 if _inspection_card(current)!=offer:
  pc.notice.text=Shift.t("Inspection changed. Check the offer again.")
  return false
 _inspection=current
 _shift_world=pc.ship.flight.avionics.world.get_instance_id()
 shift_step=0;shift_port=current.site;shift_pilot=current.pilot;shift_wage=current.pay
 pc.index=2
 pc.refresh()
 return true

func cancel_shift()->void:
 if not _inspection.is_empty() and not _opening_port:Shift.release(pc)
 shift_step=-1;shift_port=-1;shift_pilot="";shift_wage=0
 _inspection={};_readings=[];_shift_world=0;_shift_cash=false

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

func _emergency_cash(site:int,wage:int)->bool:
 # After a full inspection, a second emergency can supply the missing
 # fuel but cannot pay a second cash wage for the same rotation.
 var w=pc.ship.flight.avionics.world
 if _waiting_debit() or w.new_work_budget(site)<wage:return false
 var book:Dictionary=w.ports[str(site)].get(Shift.KEY,{})
 return book.is_empty() or w.now-int(book.last.at)>=w.Service.SHIFT

func needs_shift()->bool:
 if total()!=0:return false
 if _waiting_debit() and not _order().has("split_v"):return false
 var a=pc.ship.flight.avionics
 return a.fuel<a.TANK and blocked("fuel",pc.freight_port())=="" and a.fuel<shift_target()

func shift_valid()->bool:
 if not _inspection.is_empty():
  return _shift_world==pc.ship.flight.avionics.world.get_instance_id() and _inspection==Shift.offer(pc)
 return needs_shift() and pc.ship.store.writable and pc.ship.profile==shift_pilot and pc.freight_port()==shift_port and shift_wage==shift_pay()

func check_gauge(row:Dictionary)->String:
 if shift_step<0:
  if row.get("inspection",false) or not row.get("shift",false) or not needs_shift() or not pc.ship.store.writable:return text("Review the new quote.")
  var wage:=shift_pay()
  var cash:=_emergency_cash(pc.freight_port(),wage)
  if row.get("shift_pay",wage)!=wage or row.get("cash",cash)!=cash:return text("Review the new quote.")
  _shift_cash=cash
  shift_port=pc.freight_port();shift_pilot=pc.ship.profile;shift_step=0;shift_wage=wage
  return ""
 if not shift_valid():
  cancel_shift();return text("Shift cancelled · Check port and balance.")
 if row.id!=CHECKS[shift_step]:return ""
 if not _inspection.is_empty():
  var gauges=pc.ship.flight.avionics
  _readings.append([floori(gauges.hull),gauges.missiles,Bill.reading(gauges.fuel)][shift_step])
  shift_step+=1
  if shift_step<CHECKS.size():return ""
  var receipt:=Shift.finish(pc,_inspection,_readings)
  cancel_shift()
  return receipt
 shift_step+=1
 if shift_step<CHECKS.size():return ""
 var site:=shift_port
 var wage:=shift_wage
 var cash:=_shift_cash
 cancel_shift()
 var ship=pc.ship
 var a=ship.flight.avionics
 var w=a.world
 var paid:int=w.pay_local(site,wage) if cash else 0
 var before:float=a.fuel
 # Never draw on a port's reserved freight payments.
 if paid==0:a.fuel=Bill.tank_after(before,wage)
 if not _save():
  w.undo_local_payment(site,paid);a.fuel=before
  return text("Save failed · Repeat the shift.")
 return text("Dock shift · +%d cr · Select Refuel")%paid if paid else text("Dock shift · +%s fuel")%number(a.fuel-before)

func _repair_label(price_value:int)->String:
 if price_value==0:return Labels.t("Repair")
 if price_value<=500:return text("Minor repairs")
 return text("Overhaul" if price_value>=5000 else "Component repairs")

func list_services()->void:
 var a=pc.ship.flight.avionics
 if shift_step>=0 and not shift_valid():cancel_shift()
 if not _inspection.is_empty():
  var job:=_inspection_card(_inspection)
  var values:=[Labels.t("%d cr")%int(job.get("expected",shift_wage)),number(a.fuel)+" / "+str(a.TANK),
   "%d%%"%floori(a.hull),"%d / %d"%[a.missiles,a.RACK_SIZE]]
  for i in SERVICES.size():
   var gauge:String=[job.name,Labels.t("Fuel"),Labels.t("Hull"),Labels.t("Missiles")][i]
   pc.add_entry(gauge,values[i],job.measure,SERVICES[i])
   pc.items.back().merge({"symbol":ICONS[i],"price":0,"verb":gauge,"shift":true,"inspection":true})
  return
 var offer:=needs_shift()
 var fuel:=quote("fuel")
 var repair:=service_price("repair")
 var after:=Bill.tank_after(a.fuel,fuel)
 var units:=number(after-a.fuel)
 var missiles:int=a.RACK_SIZE-a.missiles
 var summaries:=[
  Shift.t("Refuel, repair and restock"),
  text("Tank %s / %d")%[number(after),a.TANK],
  Shift.t("Restore the ship and fighter"),
  "%d / %d  →  %d / %d"%[a.missiles,a.RACK_SIZE,a.RACK_SIZE,a.RACK_SIZE]]
 var notes:=[summaries[0],"%s +%s · %s"%[Labels.t("Fuel"),units,summaries[1]],summaries[2],
  "%s +%d"%[Labels.t("Missiles"),missiles]]
 for i in SERVICES.size():
  var cost:=quote(SERVICES[i])
  var label:=Labels.t(SERVICE_NAMES[i])
  if i==1 and fuel<service_price("fuel"):label=Labels.t("Partial refuel")
  if i==2:label=_repair_label(repair)
  if offer and i==1:
   var wage:=shift_pay()
   var cash:=_emergency_cash(pc.freight_port(),wage)
   var measure:=text("Shift pay · %d cr")%wage if cash else text("Paid in fuel · %s units")%number(shift_units())
   pc.add_entry(Labels.t("Dock shift"),measure,text("Check the hull, the rack and the fuel gauge."),"fuel")
   pc.items.back().merge({"symbol":"fuel","price":0,"verb":Labels.t("Dock shift"),"shift":true,"shift_pay":wage,"cash":cash})
   continue
  var amount:=Labels.t("%d cr")%cost if cost else Labels.t("Ready")
  var split:=payment_split(cost)
  pc.add_entry(label+"  ·  "+amount,summaries[i],notes[i],SERVICES[i])
  pc.items.back().merge({"symbol":ICONS[i],"price":cost,"verb":label,"bill":service_bill(SERVICES[i],cost),"split":split})

func select_service(row:Dictionary)->void:
 if shift_step>=0:
  pc.action.show();pc.action.text=text("Inspect")
  pc.action.disabled=not shift_valid() or row.id!=CHECKS[shift_step]
  var gauge:=Labels.t(["Hull","Missiles","Fuel"][shift_step])
  pc.notice.text=text("Dock shift %d/3 · %s")%[shift_step+1,gauge]
  if not _inspection.is_empty():pc.notice.text+="\n"+_inspection_card(_inspection).measure
  return
 if row.get("shift",false):
  pc.action.show();pc.action.text=text("Start dock shift")
  pc.action.disabled=not pc.ship.store.writable or not needs_shift()
  pc.notice.text=row.measure+"\n"+row.body if not pc.action.disabled else text("Review the new quote.")
  return
 var reason:=blocked(row.id,pc.freight_port())
 if _waiting_debit(row.id):reason=PENDING
 elif reason=="" and row.price==0:reason=text("Already serviced.")
 elif reason=="" and not pc.ship.store.writable:reason="Save unavailable · No payment taken"
 elif reason=="" and row.price>total():reason=text("Need %d more credits.")%(row.price-total())
 elif reason=="" and row.has("split") and row.split!=payment_split(row.price):reason=text("Review the new quote.")
 pc.action.show();pc.action.text=row.verb+" · "+Labels.t("%d cr")%row.price
 pc.action.disabled=reason!=""
 pc.notice.text=reason if reason!="" else row.body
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
 return "outfitting" if kind==Armory.KIND else PaymentV2.purpose(kind)

func pay(kind:String,site:int,dest:=-1,fuel_limit:=-1) -> String:
 if _waiting_debit(kind):return PENDING
 if kind=="ticket" and dest==-1 and site in PaymentV2.Line.PORTS:
  dest=PaymentV2.Line.other(site,PaymentV2.Line.pier_for(site))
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
 elif kind in YardParts.KITS or kind in Fleet.SELLABLE:
  order.yard_quote=YardParts.Rates.quote(kind)
  if not YardParts.Rates.matches_debit_price(order):return text("Review the new quote.")
 if order.amount==0:return _deliver(order)
 return _start_debit(order)

# A saved refund request no longer holds local money. Local purchases are
# safe while it waits, but only one account operation can be in flight.
func _waiting_debit(kind:="")->bool:
 var order:=_order()
 if order.is_empty() or order.get("refund",false):return false
 # A stranded ship can buy fuel from unreserved local earnings while a
 # different order is pending. Never duplicate a fill at the same pump.
 if kind=="fuel" and _return_cash()>0:return false
 if kind=="fuel" and PaymentV2.tagged(order):
  return order.purpose in ["fuel","service"] and order.site==pc.freight_port()
 return true

var _attempt:Dictionary={}
var _unsent:=""
var _declined:=""

# Home's saving signal also refreshes these two caches before disk I/O.
func _save()->bool:
 var ship=pc.ship
 var store=ship.store
 var systems:Dictionary=store.systems if "systems" in store else {}
 var region:Dictionary=store.get("region_state") if "region_state" in store else {}
 if store.save(ship.rows):return true
 if "systems" in store:store.systems=systems
 if "region_state" in store:store.region_state=region
 return false

func _dispatch_busy(feed)->bool:
 return not feed.ticket.is_empty() or not feed.host.pending.is_empty()

func _start_debit(order:Dictionary) -> String:
 var ship=pc.ship
 var w=ship.flight.avionics.world
 var kind:String=order.purpose
 var feed=pc.captain_freight
 if pending() or not _spendable():return "Checking balance…"
 # A background read must not strand cash in an order we cannot submit.
 # Never silently replace the confirmed split with a smaller local sale.
 if _dispatch_busy(feed):return Shift.t("Station busy. Nothing charged.")
 if kind!=Armory.KIND and feed.payment_version!=PaymentV2.VERSION:return Shift.t("Account purchases need an update.")
 if kind not in [Armory.KIND,"ticket"] and not ship.store.pilot.course.graduated:
  return text("Payment refused · The ship has not been issued.")
 if (kind in Fleet.SELLABLE and not feed.vessels) or (purpose_for(kind)=="outfitting" and not feed.outfitting):return "Update the station service to use account credits."
 if not Money.whole(feed.exchange_quote.cursor,0,Money.MAX_SAFE-int(order.amount)) or order.amount>feed.balance or w.bank_inflow>Money.MAX_INFLOW-order.amount-PaymentV2.external_hold(w.passage):
  return "Balance changed · Review the price again."
 order.merge({"cursor":int(feed.exchange_quote.cursor),"pilot":feed.account_id,
  "operation_id":Crypto.new().generate_random_bytes(16).hex_encode()})
 if kind==Armory.KIND:
  if not Armory.valid_debit(order):return "Balance changed · Review the price again."
 else:
  order.merge({"split_v":Money.VERSION,"profile":ship.profile,"model":ship.store.model,
   "local":int(order.price)-int(order.amount)})
  PaymentV2.begin(order,w.corridor)
  if not PaymentV2.valid_pending(order) or not Checkout.owns(self,order):return text("Review the new quote.")
  if not w.valid_debit(order) or Money.escrow(order)!=w.captain_credits:return text("Review the new quote.")
 # Take the local share out of circulation in the same save as the order.
 # The armory has its own reservation and settlement protocol.
 var reserved:=Money.escrow(order)
 w.captain_credits-=reserved
 w.pending_debit=order
 if not _save():
  w.captain_credits+=reserved
  w.pending_debit={}
  return "Save failed · No payment taken"
 _unsent=order.operation_id
 retry_at=0
 # Saving can also trigger a refresh. The sender clears _unsent before
 # dispatch. No timeout or missing reply may release a submitted debit.
 if not retry() and _unsent==order.operation_id and cancel_pending():
  return Shift.t("Station busy. Nothing charged.")
 return PENDING

func _owned(order:Dictionary,writing:=true)->bool:
 var h=pc.ship
 return not order.is_empty() and linked() and order.pilot==pc.captain_freight.account_id \
  and order.get("profile",h.profile)==h.profile and (not writing or h.store.writable) \
  and not h.crew.bridge.guest and not h.flight.remote_helm and Money.escrow(order)>=0

func retry() -> bool:
 var feed=pc.captain_freight
 if not pending() or not linked() or Time.get_ticks_msec()<retry_at:return false
 if _dispatch_busy(feed) or not pc.ship.store.writable:return false
 var w=pc.ship.flight.avionics.world
 var order:=_order()
 if PaymentV2.tagged(order):
  if _declined==order.operation_id and order.get("phase")=="new":
   if Checkout.owns(self,order):_release(order,false)
   return false
  return checkout.send(self,order,w.pending_debit.is_empty())
 if order.get("purpose")==Armory.KIND:
  if not armory.before_send(self,order):return false
 else:
  if not _owned(order) or order.get("refund",false) or not w.valid_debit(order):return false
  # 86/88 saved the intent before sending. Re-establish the berth first.
  # The receipt lookup uses the original cursor even after a newer manifest.
  if not order.has("split_v") and feed.read_required:return false
  if _original_invoice(order) and (not feed.ready_manifest or order.site!=pc.freight_port()):return false
  if _declined==order.operation_id:
   _release(order,false)
   return false
  _attempt={"id":order.operation_id,"world":w.get_instance_id(),"profile":pc.ship.profile}
 if order.pilot!=feed.account_id:return false
 _unsent=""
 feed._send("spend",{"cursor":int(order.cursor),"operation_id":order.operation_id,
  "purpose":purpose_for(order.purpose),"amount":int(order.amount)})
 return true

# An unsent order can be withdrawn locally. After a send, an absent reply
# is not evidence of refusal. Keep the same ID until dispatch resolves it.
func cancel_pending()->bool:
 var order:Dictionary=pc.ship.flight.avionics.world.pending_debit
 if order.get("purpose")==Armory.KIND or _unsent=="" or order.get("operation_id")!=_unsent:return false
 if not pc.ship.store.writable or pc.ship.flight.remote_helm or pc.ship.crew.bridge.guest:return false
 if order.get("profile")!=pc.ship.profile or Money.escrow(order)<0:return false
 if not ManifestMoney.owner(Armory.Identity.pilot_of(pc.ship),order.profile,order.pilot):return false
 _declined=_unsent
 return _release(order,false)

func _release(order:Dictionary,refund:bool)->bool:
 var w=pc.ship.flight.avionics.world
 var held:=Money.escrow(order)
 w.captain_credits+=held
 w.pending_debit=_priced_order(order).merged({"refund":true}) if refund else {}
 if not _save():
  w.pending_debit=order
  w.captain_credits-=held
  return false
 _attempt={};_declined="";_unsent=""
 return true

func _confirmed_receipt(data:Dictionary)->void:
 var feed=pc.captain_freight
 if feed.has_method("require_manifest_cursor"):feed.require_manifest_cursor(int(data.cursor))
 feed.balance=int(data.balance)

func settle(data:Dictionary,issue:String) -> void:
 var w=pc.ship.flight.avionics.world
 var order:=_order()
 if PaymentV2.tagged(order):
  checkout.settle(self,order,w.pending_debit.is_empty(),data,issue)
  return
 # A v2 hold has the same amount and ID fields as a legacy receipt.
 # Never treat a reservation as proof that an old order was paid.
 if data.has("phase") or not Money.whole(data.get("payment_version",1),1,1):
  retry_at=Time.get_ticks_msec()+Checkout.AGAIN_MS
  return
 if order.get("purpose")==Armory.KIND:
  armory.settle(self,order,data,issue)
  return
 if not _owned(order,false) or order.get("refund",false) or not w.valid_debit(order):return
 if _attempt!={"id":order.operation_id,"world":w.get_instance_id(),"profile":pc.ship.profile}:return
 if data.get("operation_id",order.operation_id)!=order.operation_id or data.get("player_id",order.pilot)!=order.pilot:return
 retry_at=Time.get_ticks_msec()+5000
 # Unsupported transport and conflicting terms cannot disprove an earlier debit.
 if data.is_empty() and issue in ["insufficient_credits","credit_quote_changed","ship_not_issued"]:
  _declined=order.operation_id
  if not pc.ship.store.writable:return
  var refusal:="Balance changed · Review the price again."
  if issue=="ship_not_issued":refusal=text("Payment refused · The ship has not been issued.")
  pc.payment_notice(refusal if _release(order,false) else "Save failed · Payment pending")
 elif issue=="" and pc.ship.store.writable and _declined!=order.operation_id and Money.receipt(order,data):
  _confirmed_receipt(data)
  pc.payment_notice(_deliver(order))
 else:pc.payment_notice("Payment pending · Reconnecting to dispatch.")

# Called in the same Home transaction as Line.cancel. Subtract only the
# original account share from the ticket escrow and regional supply.
func cancel_ticket(site:int)->bool:
 var w=pc.ship.flight.avionics.world
 if pc.ship.crew.bridge.guest or pc.ship.flight.remote_helm or not pc.ship.store.writable:return false
 if not w.passage.has("payment"):return w.Line.cancel(w,site)
 if not w.passage.payment is Dictionary:return false
 var order:Dictionary=w.passage.payment
 if PaymentV2.tagged(order):return false
 if not order.has("split_v") or not Money.whole(order.get("dest"),-1) or int(order.dest) not in [-1,int(w.passage.get("dest",-1))]:return false
 if pending() or not w.valid_debit(order) or order.get("purpose")!="ticket" \
  or Money.escrow(order)<0 or order.get("refund",false) or order.get("profile")!=pc.ship.profile \
  or order.site!=site or w.Line.escrow(w.passage)!=order.price or w.bank_inflow<order.amount:return false
 if not ManifestMoney.owner(Armory.Identity.pilot_of(pc.ship),order.profile,order.pilot):return false
 if not w.Line.cancel(w,site):return false
 w.captain_credits-=int(order.amount)
 w.bank_inflow-=int(order.amount)
 w.pending_debit=order.merged({"refund":true})
 return true

# Only dispatch can restore the original starter/earned shares. Do not
# send a second spend, invent an account balance or issue local change.
func refund_request()->Dictionary:
 var order:Dictionary=pc.ship.flight.avionics.world.pending_debit
 if not order.get("refund",false) or not _owned(order):return {}
 return {"operation_id":order.operation_id,"cursor":int(order.cursor),
  "amount":int(order.amount),"purpose":purpose_for(order.purpose)}

func settle_refund(data:Dictionary,issue:String)->bool:
 var order:Dictionary=pc.ship.flight.avionics.world.pending_debit
 if issue!="" or refund_request().is_empty() or not Money.receipt(order,data,true):return false
 if not _release(order,false):return false
 _confirmed_receipt(data)
 pc.payment_notice(Shift.t("Returned %d cr to account")%int(order.amount))
 return true

func _priced_order(order:Dictionary)->Dictionary:
 # Legacy debits held no local funds. Preserve their original price/amount
 # when a booked ticket or a refund must carry both shares forward.
 return order.merged({"split_v":Money.VERSION,"profile":pc.ship.profile,
  "model":pc.ship.store.model,"local":int(order.price)-int(order.amount)})

func _changed_order(order:Dictionary)->String:
 if order.amount==0:return text("Review the new quote.")
 # An original 86/88 invoice has no local hold. Keep its valid, durable
 # identity for replay. Adding split_v invalidates legacy yard prices.
 if _original_invoice(order):
  var model:String=order.get("service_quote",{}).get("model",pc.ship.store.model)
  return Checkout.owed(self,order.merged({"model":model},true))
 if not _release(order,true):return "Save failed · Payment pending"
 return Shift.t("Account refund unconfirmed · %d cr")%int(order.amount)

func _deliver(order:Dictionary,paid_v2:=false) -> String:
 const Turnover=preload("haul/turnover.gd")
 if PaymentV2.tagged(order)!=paid_v2:return text("Review the new quote.")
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
 var transient:=[a.heat,a.shield_delay,a.plant.bypass,a.plant.boost_left,a.plant.cooldown,a.plant.deployed]
 var old_systems:Dictionary=ship.store.systems
 var old_passage:Dictionary=w.passage
 var old_pending:Dictionary=w.pending_debit
 var credits:int=w.captain_credits
 var reserve:int=w.ports[str(site)].credits
 var held:=Money.escrow(order)
 var result:=""
 var prior_log:Array=w.record.maintenance
 var serviced:=false
 var metered:=paid_v2
 var valid_price:bool
 if paid_v2:
  valid_price=Checkout._deliverable(self,order) and w.pending_debit==order and kind!="ticket"
 elif kind in SERVICES:
  if order.has("service_quote"):
   var valid_bill:=Bill.valid(order.service_quote,kind,cost)
   valid_price=valid_bill and Bill.normalize(order.service_quote)==service_bill(kind,cost)
   if valid_bill and not valid_price and paid>0 and not order.has("split_v"):
    # Reuse the original metered grant if the gauges changed after debit.
    # Neither a larger fill nor a new price belongs to this old receipt.
    metered=Checkout._deliverable(self,order.merged({"model":order.service_quote.model},true))
    valid_price=metered
  else:valid_price=paid>0 and Bill.legacy_matches(a,kind,cost)
 elif kind in YardParts.KITS or kind in Fleet.SELLABLE:
  valid_price=YardParts.Rates.matches_debit_price(order)
 else:valid_price=cost==price(kind,site,dest)
 if not valid_price or blocked(kind,site,dest)!="" or order.get("model",ship.store.model)!=ship.store.model \
   or credits+held+paid<cost or w.bank_inflow>Money.MAX_INFLOW-paid:
  return Checkout.owed(self,order) if paid_v2 else _changed_order(order)
 if paid>0:w.pending_debit={}
 w.bank_inflow+=paid
 w.captain_credits+=held+paid
 if kind=="ticket":
  if not w.Line.buy(w,site,dest):
   w.pending_debit=old_pending;w.captain_credits=credits;w.bank_inflow-=paid
   return _changed_order(order)
  if paid>0:w.passage.payment=_priced_order(order)
  ship.store.shore_berth=-1
  result="Ticket issued · Pier "+ship.ferry.Line.PIERS[ship.ferry.line_id]
 else:
  w.captain_credits-=cost
  w.ports[str(site)].credits+=cost
  if kind in SERVICES:
   serviced=true
   w.record.maintenance=prior_log.slice(maxi(0,prior_log.size()-w.record.HISTORY+1))
   w.record.maintenance.append({"kind":kind,"cost":cost,"site":site,"at":w.now,"ship":Fleet.MODELS[ship.store.model].title,
    "local":cost-paid,"account":paid,"operation_id":order.get("operation_id",""),"v":order.get("service_quote",{}).get("v",0)})
   if metered:Checkout.service(a,order.service_quote)
   match kind:
    "fuel":
     if not metered:a.fuel=Bill.tank_after(a.fuel,cost) if order.has("service_quote") else minf(a.TANK,a.fuel+4.*cost)
     result=text("Tank %s / %d")%[number(a.fuel),a.TANK]
    "repair":
     if not metered:a.repair_plant()
     result=text("Ship and fighter repaired")
    "rearm":
     if not metered:a.missiles=a.RACK_SIZE
     result=text("Missiles restocked")
    _:
     if not metered:a.restore_plant()
     result=text("Service complete · Tank full") if a.fuel==a.TANK else text("Tank %s / %d")%[number(a.fuel),a.TANK]
  elif kind in Fleet.SELLABLE:
   ship.store.parked[kind]=Fleet.build_order(ship.store,ship.flight.berth)
   result=Fleet.MODELS[kind].title+" ready · Select Board to change ships"
  else:
   a.fittings.append(kind);a.installed.append(kind)
   result=YardParts.FITTINGS[kind].name+" fitted"
 # Only a new local sale or a confirmed v2 delivery can share proceeds.
 # A legacy debit still settles at its original price and in full at the port.
 var prior_fund:Dictionary={}
 if kind!="ticket" and (order.has("service_quote") or order.has("yard_quote")):
  if paid==0 or (paid_v2 and held==cost-paid):
   prior_fund=Turnover.sale(w,site,reserve,cost,cost-paid)
 if cost>0:result+=" · −"+(Labels.t("%d cr")%cost if serviced else "%d cr"%cost)
 ship.store.systems=a.snapshot()
 if _save():
  if paid>0:_attempt={}
  if kind in YardParts.FITTINGS:ship._sync_service_deck()
  return result
 Turnover.rollback(w,prior_fund)
 w.bank_inflow-=paid
 w.captain_credits=credits;w.ports[str(site)].credits=reserve
 w.passage=old_passage;w.pending_debit=old_pending
 ship.store.shore_berth=shore
 if kind in Fleet.SELLABLE:ship.store.parked.erase(kind)
 ship.store.systems=old_systems
 a.fittings=before.fittings;a.installed=before.installed
 if serviced:
  w.record.maintenance=prior_log
  a.plant.restore(before.plant);a.hull=before.hull;a.shield=before.shield
  a.fuel=before.fuel;a.missiles=before.missiles
  a.heat=transient[0];a.shield_delay=transient[1];a.plant.bypass=transient[2]
  a.plant.boost_left=transient[3];a.plant.cooldown=transient[4];a.plant.deployed=transient[5]
 return "Save failed · Payment pending" if paid else "Save failed · No payment taken"
