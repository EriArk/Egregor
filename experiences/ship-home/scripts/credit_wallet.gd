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
 return PENDING if pending() else "%d credits"%total()

func armory_total() -> int:
 return armory.available(self)

func pay_armory(offer:Dictionary,at_counter:Callable) -> String:
 return armory.buy(self,offer,at_counter)

const SERVICES:=["service","fuel","repair","rearm"]
const FUEL_PER_CREDIT:=4.
const SERVICE_NAMES:=["Full service","Refuel","Repair","Restock missiles"]
const ICONS:=["tune","fuel","modules","launch"]

static func fuel_price(in_tank:float,requested:float)->int:
 return ceili(maxf(0.,requested-in_tank)/FUEL_PER_CREDIT)

func service_price(kind:="service") -> int:
 var a=pc.ship.flight.avionics
 var damage:float=100.-a.hull+(100.-a.plant.fighter)*0.5
 for condition in a.plant.health.values():damage+=(100.-condition)*0.25
 var repair:=ceili(damage*.4)
 var fuel:=fuel_price(a.fuel,a.TANK)
 var rack:int=2*(a.RACK_SIZE-a.missiles)
 match kind:
  "fuel":return fuel
  "repair":return repair
  "rearm":return rack
 return repair+fuel+rack

# With a small balance, sell just the fuel the pilot can afford. Keep the
# quoted quantity on the order while waiting for an account receipt.
func quote(kind:String) -> int:
 var cost:=service_price(kind)
 return mini(cost,maxi(1,total())) if kind=="fuel" else cost

# Temporary dock work until the onboard fuel splitter (#297). No account
# operations, no cargo dependency and no payout for a partially checked ship.
const SHIFT_PAY:=6
const CHECKS:=["repair","rearm","fuel"]
const CHECK_NAMES:=["Hull","Missiles","Fuel"]
var shift_step:=-1
var shift_port:=-1
var shift_pilot:=""

func cancel_shift() -> void:
 shift_step=-1;shift_port=-1;shift_pilot=""

func needs_shift() -> bool:
 if pending() or total()!=0:return false
 var f=pc.ship.flight
 var a=f.avionics
 if a.fuel>=a.TANK or blocked("fuel",pc.freight_port())!="":return false
 if a.fuel<a.JUMP_COST+f.autopilot.RESERVE:return true
 # A gate crossing does not cover the cruise from the exit to the home pad.
 # Price the real return from this berth even before the pilot sets a course.
 var day=pc.ship.day
 if not day.ready() or not day.pilot.course.graduated or day.parked():return false
 var goal:Vector3=f.autopilot.contact_goal(f,Channel.HOME)
 var need:int=f.autopilot.fuel_needed(f,Channel.SECTOR,goal)
 return need<=a.TANK and a.fuel<need

func shift_valid() -> bool:
 return needs_shift() and pc.ship.store.writable and pc.ship.profile==shift_pilot and pc.freight_port()==shift_port

func check_gauge(row:Dictionary) -> String:
 if shift_step<0:
  if not row.get("shift",false) or not needs_shift() or not pc.ship.store.writable:return "Check fuel and balance again."
  shift_port=pc.freight_port();shift_pilot=pc.ship.profile;shift_step=0
  return ""
 if not shift_valid():
  cancel_shift();return "Shift cancelled · Check port and balance."
 if row.id!=CHECKS[shift_step]:return ""
 shift_step+=1
 if shift_step<CHECKS.size():return ""
 var site:=shift_port
 cancel_shift()
 var ship=pc.ship
 var a=ship.flight.avionics
 var w=a.world
 var paid:int=w.pay_local(site,SHIFT_PAY)
 var before:float=a.fuel
 # If the port has only escrow left, settle in kind without drawing on it.
 if paid==0:a.fuel=minf(a.TANK,before+SHIFT_PAY*FUEL_PER_CREDIT)
 if not ship.store.save(ship.rows):
  w.undo_local_payment(site,paid);a.fuel=before
  return "Save failed · Repeat the shift."
 return "Dock shift · +%d cr · Choose Refuel"%paid if paid else "Dock shift · +%d fuel in kind"%int(a.fuel-before)

func list_services() -> void:
 var a=pc.ship.flight.avionics
 var offer:=needs_shift()
 if shift_step>=0 and not shift_valid():cancel_shift()
 var fuel:int=quote("fuel")
 var units:float=minf(a.TANK-a.fuel,fuel*FUEL_PER_CREDIT)
 var summaries:=[
  "Fuel  %d cr      Repairs  %d cr      Missiles  %d cr"%[service_price("fuel"),service_price("repair"),service_price("rearm")],
  "Tank  %.1f / %d     →     %.1f / %d"%[a.fuel,a.TANK,a.fuel+units,a.TANK],
  "Hull  %d%%      Fighter  %d%%"%[floori(a.hull),floori(a.plant.fighter)],
  "Rack  %d / %d     →     %d / %d"%[a.missiles,a.RACK_SIZE,a.RACK_SIZE,a.RACK_SIZE]]
 var notes:=[
  "Fill the tank, restore the ship and fighter, and replace missing missiles.",
  "Buy %.1f fuel with your available credits. Up to 4 units per credit. No repairs or ammunition."%units,
  "Restore the hull, onboard systems and fighter. Keep the fuel and missiles you have.",
  "Replace missing missiles for 2 credits each. Keep current fuel and damage."]
 for i in SERVICES.size():
  var cost:=quote(SERVICES[i])
  var label:String=SERVICE_NAMES[i]
  if i==1 and fuel<service_price("fuel"):label="Partial refuel"
  if offer and i==1:
   pc.add_entry("Dock shift","Earn 6 cr for fuel","Check the hull, missile rack and fuel gauge.","fuel")
   pc.items.back().merge({"symbol":"fuel","price":0,"verb":"Dock shift","shift":true})
   continue
  pc.add_entry(label+("    ·    %d cr"%cost if cost else "    ·    Ready"),summaries[i],notes[i],SERVICES[i])
  pc.items.back().merge({"symbol":ICONS[i],"price":cost,"verb":label})

func select_service(row:Dictionary) -> void:
 if shift_step>=0:
  var next:String=CHECK_NAMES[shift_step]
  pc.action.show();pc.action.text="Check "+next
  pc.action.disabled=not shift_valid() or row.id!=CHECKS[shift_step]
  var tile:String=pc.items[SERVICES.find(CHECKS[shift_step])].verb
  pc.notice.text="Dock shift %d/3 · Select %s and confirm."%[shift_step+1,tile]
  return
 if row.get("shift",false):
  pc.action.show();pc.action.text="Start dock shift"
  pc.action.disabled=not pc.ship.store.writable or not needs_shift()
  pc.notice.text="Check three gauges for 6 cr or 24 fuel." if not pc.action.disabled else "Check save and fuel availability."
  return
 var reason:=blocked(row.id,pc.freight_port())
 if pending():reason=PENDING
 elif reason=="" and row.price==0:reason="Already serviced."
 elif reason=="" and row.price>total():reason="Need %d more credits."%(row.price-total())
 pc.action.show();pc.action.text=row.verb+" · %d cr"%row.price
 pc.action.disabled=reason!=""
 pc.notice.text=reason if reason!="" else "Balance after service · %d cr"%(total()-row.price)
 if needs_shift():pc.notice.text="Select Dock shift to earn fuel."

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
 if issue in ["insufficient_credits","credit_quote_changed","payment_changed","unsupported_method"]:
  w.pending_debit={}
  if not ship.store.save(ship.rows):w.pending_debit=order
  pc.payment_notice("Update the game host to use account credits." if issue=="unsupported_method" else "Balance changed · Review the price again.")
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
 var result:="Order changed · %d cr kept in wallet"%paid
 var prior_log:Array=w.record.maintenance
 var serviced:=false
 var valid_price:bool=cost<=service_price("fuel") if kind=="fuel" else cost==price(kind,site,dest)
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
      a.fuel=minf(a.TANK,a.fuel+cost*FUEL_PER_CREDIT)
      result="Tank  %.1f / %d"%[a.fuel,a.TANK]
     "repair":
      a.repair_plant()
      result="Ship and fighter repaired"
     "rearm":
      a.missiles=a.RACK_SIZE
      result="Missiles restocked"
     _:
      a.restore_plant()
      result="Service complete · Tank full"
   elif kind in Fleet.SELLABLE:
    ship.store.parked[kind]=Fleet.build_order(ship.store,ship.flight.berth)
    result=Fleet.MODELS[kind].title+" ready · Select Board to change ships"
   else:
    a.fittings.append(kind);a.installed.append(kind)
    result=YardParts.FITTINGS[kind].name+" fitted"
  if cost>0:result+=" · −%d cr"%cost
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
