# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Compact instruments on the actual units. They own only a selection and an
## uncommitted price. Inventory, power and flight state always belong to the ship.
const L=preload("game_language.gd")
const Parts=preload("yard_catalog.gd")
const Face=preload("device_face.gd")

var selected:=0
var offer:={}
var press_time:=0.
var frame:=Face.new()
var last_actions:Array=[]
var cradle_guard:=0.

static func trd(s:String)->String:return L.t(s,"devices")

func reset():
 selected=0;offer.clear();last_actions.clear();press_time=0.;cradle_guard=0.

static func lock_reason(c)->String:
 var ship=c.ship
 if not ship.computer.access.valid(ship):return "Return to the device"
 if ship.flight.remote_helm:return "Helm in use on another device."
 if ship.profile.is_empty() or not ship.store.writable:return "Save unavailable"
 return ""

static func primary_fault(c)->String:
 var a=c.ship.flight.avionics
 var id:String=c.station
 var fault:=preload("deck_labels.gd").power_fault(a,id)
 if fault!="":return fault
 if a.plant.bypass==id:return trd("Bypass · %d s")%ceili(a.plant.boost_left)
 if a.supply()<1.:return "Reactor overloaded · Reduce load at Power distribution"
 if id=="shield-core" and a.pips[0]==0:return "Assign power to SYS at Power distribution"
 if id in ["shield-core","shift-core"] and a.heat>72.:return "High heat · Charging more slowly"
 if a.plant.health.get(id,100.)<a.plant.FIELD_LIMIT:return "Patch here. Full repair at a station or on EVA."
 if a.plant.health.get(id,100.)<100.:return "Full repair at a station or on EVA."
 return ""

static func buggy_block(ship)->String:
 if not ship.rover.island():return "Land on an island to deploy"
 if not ship.rover.berthed() and not ship.rover.surveying():return "The buggy is deployed with the survey team."
 if ship.rover.touring():return "Buggy already deployed"
 return ""

static func fuel_offer(c)->Dictionary:
 if not c.can_service():return {}
 var pc=c.ship.computer
 return {"site":pc.freight_port(),"cost":pc.wallet.quote("fuel"),"fuel":c.ship.flight.avionics.fuel,"model":c.ship.store.model}

func actions(c)->Array:
 var rows:Array=[]
 if lock_reason(c)!="":return rows
 var h=c.ship
 match c.station:
  "fighter-bay":
   if h.fighter.blocker()=="":rows.append(["fighter","launch","Launch Kite"])
   if h.store.drift.blocker(h,"spares")=="":rows.append(["spares","work",trd("Use 1 spare · +%d%%")%ceili(minf(25.,100.-h.flight.avionics.plant.fighter))])
  "buggy-bay":
   if buggy_block(h)=="" and h.rover.at_bay():rows.append(["buggy","launch","Deploy buggy"])
  "fuel-loop":
   var q:=fuel_offer(c)
   if not q.is_empty():
    rows.append(["fuel","fuel",trd("Pay %d cr" if not offer.is_empty() else "Refuel · %d cr")%q.cost])
  _:
   if c.can_patch():rows.append(["patch","work",trd("Repair to %d%%")%int(h.flight.avionics.plant.FIELD_LIMIT)])
 return rows

func activate(c,which:int):
 var h=c.ship
 if not h.computer.access.valid(h):h.computer.close();return
 var options:=actions(c)
 # If a command disappeared underneath the pointer, do not execute its neighbour.
 if which<0 or which>=options.size() or (not last_actions.is_empty() and
  (which>=last_actions.size() or last_actions[which][0]!=options[which][0])):
  offer.clear();selected=0;c.queue_redraw();return
 selected=which
 var op:String=options[which][0]
 if op=="fighter" and cradle_guard>0.:return
 press_time=.15
 c.note="";c.queue_redraw()
 h.sound.cue("toggle",-11.)
 match op:
  "patch":h.eva.work(c.station)
  "fighter":c.note=h.bay.text(h.fighter.deploy())
  "buggy":c.note=h.bay.text(h.rover.dispatch())
  "spares":
   c.note=h.store.drift.use(h,"spares")
   if c.note=="":
    c.note="Kite repaired";h._sync_service_deck()
    # Finishing a repair must not turn a double tap into an accidental launch.
    cradle_guard=.45
   selected=mini(which,maxi(0,actions(c).size()-1))
  "fuel":
   var q:=fuel_offer(c)
   if q.is_empty():offer.clear();return
   if offer!=q:
    if not offer.is_empty():c.note="Quote changed · Check again"
    offer=q
    return
   offer={}
   c.note=payment_note(h.computer.wallet.pay("fuel",q.site))
   if h.computer.wallet.pending():h.sound.cue("relay",-11.)

static func payment_note(result:String)->String:
 return "Refuel complete" if result.begins_with("Tank  ") else result

func back(c):
 if not offer.is_empty():offer.clear();c.note="";c.queue_redraw()
 else:c.back.emit()

func handle(c,e:InputEvent):
 if e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"):back(c);return
 var options:=actions(c)
 if options.is_empty():return
 if e.is_action_pressed("ui_down") or e.is_action_pressed("ui_up"):
  if options.size()>1:
   selected=posmod(selected+1,options.size());c.note="";c.ship.sound.cue("toggle",-14.);c.queue_redraw()
 elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):activate(c,selected)
 elif e.is_action_pressed("next_item") and options[0][0] in ["patch","fuel"]:activate(c,0)

func pointer(c,p:Vector2):
 if frame.back.has_point(p):back(c);return
 for i in frame.buttons.size():
  if frame.buttons[i].has_point(p):activate(c,i);return

func hints(c)->Array:
 var rows:Array=[]
 var opts:=actions(c)
 if opts.size()>1:rows.append(["vertical",trd("Select")])
 if not opts.is_empty():rows.append(["interact",trd("Confirm" if not offer.is_empty() else "Use")])
 rows.append(["cancel_ship",trd("Back" if offer.is_empty() else "Cancel")])
 return rows

static func meter(label:String,value:String,fraction:=-1.,warn:=false)->Array:
 return [trd(label),value,fraction,warn]

static func fitting(c,view:Dictionary):
 var h=c.ship
 var a=h.flight.avionics
 var id:String=c.station
 var def:Dictionary=Parts.FITTINGS[id]
 view.name=def.name;view.icon=def.icon
 if id not in a.installed:
  view.note="Empty socket · Fit this module at a shipyard"
  view.empty=true
  return
 view.note=def.effect
 match id:
  "economiser":view.stats=[meter("Full cruise",trd("%.3f / s")%a.cruise_burn(1.))]
  "capacitor":view.stats=[meter("Drive charge","%d%%"%floori(a.engine),a.engine/100.,a.engine<a.boost_cost())]
  "radiator":view.stats=[meter("Cooling",trd("%.1f / s")%a.radiators()),meter("Heat","%d%%"%roundi(a.heat),a.heat/100.,a.heat>=80)]
  "inductor":view.stats=[meter("Drive recharge","+"+trd("%.1f / s")%(a.engine_rate()*a.power_rate()))]
  "regulator":view.stats=[meter("Shield recharge","+"+trd("%.1f / s")%(a.shield_rate()*a.power_rate()))]

func snapshot(c)->Dictionary:
 var h=c.ship
 var a=h.flight.avionics
 var p=a.plant
 var id:String=c.station
 var view:={"name":"","icon":"modules","note":"","alert":false,"empty":false,"stats":[],"amount":-1.,"detail":"","bins":[]}
 if p.health.has(id):
  view.name=p.TITLES[p.PARTS.find(id)]
  var integrity:float=p.health[id]
  view.stats.append(meter("Integrity","%d%%"%floori(integrity),integrity/100.,integrity<p.FIELD_LIMIT))
  view.note=primary_fault(c)
  view.alert=a.world.devices.fault(a,id)!="" or integrity<p.FIELD_LIMIT or a.supply()<1.
  if id.ends_with("-drive"):
   var output:float=a.motor_output(id)
   view.amount=output
   view.stats.push_front(meter("Available thrust","%d%%"%roundi(100.*output),-1.,output<.75))
   if view.note=="":view.note="Controller online"
  elif id==p.SHIELD:
   var maximum:float=a.shield_capacity()
   view.amount=a.shield/maxf(maximum,1.)
   view.stats.push_front(meter("Charge","%d / %d"%[floori(a.shield),floori(maximum)],-1.,a.shield<=0.))
   if a.shield_delay>0.:view.detail=trd("Recharge in %.1f s")%a.shield_delay
   elif a.shield<maximum and a.enabled[1] and a.shield_rate()>0.:view.detail=trd("Recharging · +%.1f / s")%(a.shield_rate()*a.power_rate())
  elif id==p.SHIFT:
   if a.transit>0.:view.detail=trd("Shift in transit")
   elif a.charge>0.:
    view.amount=a.charge/a.SHIFT_CHARGE_SECONDS
    view.detail=trd("Charging · %d%%")%floori(view.amount*100.)
   else:
    var reason:String=a.blocker("jump")
    if reason.begins_with("Refuel · need "):view.detail=trd("Refuel · need %d")%int(a.JUMP_COST)
    elif a.world.devices.fault(a,id)=="":view.detail=trd(reason if reason!="" else "Ready to jump")
   view.stats.push_front(meter("Jump fuel","%.1f / %d"%[a.fuel,int(a.JUMP_COST)],-1.,a.fuel<a.JUMP_COST))
 elif id in Parts.KITS:fitting(c,view)
 elif id=="fuel-loop":
  view.name="Fuel system";view.icon="fuel";view.amount=a.fuel/a.TANK
  view.stats=[meter("Tank","%.1f / %d"%[a.fuel,int(a.TANK)],-1.,a.fuel<a.JUMP_COST)]
  var q:=fuel_offer(c)
  if q.is_empty():
   offer.clear()
   view.note=c.fuel_blocker()
   if view.note=="Tank full":view.note=""
  else:
   view.stats.append(meter("After refuelling","%.1f"%minf(a.TANK,a.fuel+q.cost*h.computer.wallet.FUEL_PER_CREDIT)))
   view.note=a.CATALOG[q.site].name
   if not offer.is_empty() and offer!=q:view.note="Quote changed · Check again";offer.clear()
 elif id=="buggy-bay":
  view.name="Surface buggy";view.icon="island"
  view.note=buggy_block(h)
  if view.note=="":view.note="Deliver the survey instruments" if h.rover.surveying() else "Drive out and return to the landing pad"
 elif id=="fighter-bay":
  view.name="Kite";view.icon="launch"
  view.stats=[meter("Hull","%d%%"%floori(p.fighter),p.fighter/100.,p.fighter<=5.),meter("Cell","%d%%"%floori(p.cell),p.cell/100.,p.cell<10.)]
  view.note=h.fighter.blocker()
  if view.note=="" and p.fighter<100. and h.store.drift.blocker(h,"spares")!="":
   view.note="Repair with drive spares from Cargo"
 elif id=="guest-seats":
  var w=a.world
  view.name="Passenger cabin";view.icon="friends"
  view.stats=[meter("Seats","%d / %d"%[w.passengers(),w.seat_limit],float(w.passengers())/maxi(1,w.seat_limit))]
  if w.lark_phase()=="aboard":view.bins.append(["Lark crew",w.Deck.LARK_CREW])
  for party:Dictionary in w.guest_parties.values():view.bins.append([party.title,party.seats])
 elif id=="sorter":
  var hold=h.store.drift
  view.name="Ore sorter";view.icon="ore"
  if not a.world.devices.online():
   view.alert=true;view.note="Fit the compression module at Cargo Hold"
  else:
   var yield_count:int=hold.amount(h,{"sku":h.store.Fleet.MINERALS[0]})
   view.stats=[meter("Yield","×%d"%yield_count)]
   view.note="Automatic · Sorted ore goes to Cargo"
   for sku in h.store.Fleet.MINERALS:view.bins.append([Parts.NAMES[sku],hold.stock.get(sku,0),Parts.COLORS[sku]])
 var lock:=lock_reason(c)
 if lock!="" and id not in Parts.KITS and id not in ["guest-seats","sorter"]:view.note=lock;view.alert=true
 if c.note!="" and lock=="":view.note=c.note
 view.name=trd(view.name);view.note=trd(view.note)
 return view

func draw(c):
 var view:=snapshot(c)
 last_actions=actions(c)
 selected=clampi(selected,0,maxi(0,last_actions.size()-1))
 frame.draw(c,view,last_actions,selected,not offer.is_empty(),press_time)
