# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The lab and regional authority fund one case before the team leaves.
const Fee=preload("field_fee/rate.gd")
const Plan=preload("expedition_duty/plan.gd")
const Orders=preload("expedition_duty/orders.gd")
const Recall=preload("expedition_duty/recall.gd")
const Life=preload("district_life.gd")
const LAB:=Plan.LAB
const ISLAND:=1
const PEOPLE:=2
const TRAVERSE_FEE:=Fee.V1.traverse
const PILOT_FEE:=Fee.V1.pilot
const RESEARCH_FEE:=Fee.V1.researcher
const TITLE:="Orchard field team"
const KEYS:=Plan.KEYS
const LABELS:=["Lagoon water","Beach sand","Orchard pollen"]
const MASKS:=[3,5,6]
const SHIFT:=Plan.SHIFT
const Line=preload("res://scripts/public_line.gd")

static func team_id(e:Dictionary) -> String:return Plan.team_id(e)
static func open_samples(e:Dictionary) -> int:return Plan.open_samples(e)
static func reward(e:Dictionary) -> int:return Fee.reward(e)
static func aboard(e:Dictionary) -> bool:return e.get("phase") in ["out","back"]
static func on_reed(e:Dictionary) -> bool:
 return e.get("carrier")=="reed" and e.get("phase") in ["out","field","packed","back"]

static func grant(e:Dictionary) -> int:
 if e.is_empty() or e.phase=="done":return 0
 var fare:=0
 if e.carrier=="reed":
  if e.phase=="ready":fare=2*(PEOPLE+1)*Line.FARE
  elif e.phase in ["out","field","packed"]:fare=PEOPLE*Line.FARE
 return reward(e)+fare

static func requested(w) -> int:
 var order:=Plan.priority(w)
 return (1<<int(order[0]))|(1<<int(order[1]))

static func budget(w) -> int:return Fee.budget(w)

static func funding_problem(w,kind:String) -> String:
 var fare:=0 if kind in ["pilot","traverse"] else 2*(PEOPLE+1)*Line.FARE
 return Fee.problem(w,kind,fare)

static func duty_offer(w,kind:String,choice:int) -> Dictionary:
 var e:=Plan.offer(w,kind,choice)
 if not e.is_empty():e.field_fee=Fee.terms_v1(e)
 return e

static func wait_for_team(site:int,now:int) -> int:
 # Two scientists travel together and seat 01 belongs to the captain.
 var wait:=Line.wait_at(site,now,1)
 while Line.service(now+wait,1).riders>Line.CAPACITY-1-PEOPLE:
  wait=(Line.service(now+wait,1).number+2)*Line.LEG-now
 return wait

static func brief(mask:int) -> String:
 var names:=PackedStringArray()
 for i in KEYS.size():
  if mask & (1<<i):names.append(LABELS[i])
 return " + ".join(names)

static func start_duty(w,shown:Dictionary,home=null) -> bool:
 if not Orders.authorized(home,w,shown,"take"):return false
 # Build from the lab, never keep a writable reference to the counter row.
 var e:Dictionary=Orders.quote(home,shown.kind,shown.choice).proposal
 if not Fee.reserve(w,e,grant(e)):return false
 w.expedition=e
 return true

static func start(w,role:String) -> bool:
 if role not in ["pilot","researcher","traverse"]:return false
 if role!="researcher" and w.get("trade_office") and w.trade_office.aboard():return false
 if role!="researcher" and not w.devices.online():return false
 var old:Dictionary=w.expedition;var slot:=floori(float(w.now)/SHIFT)
 if not old.is_empty() and (old.phase!="done" or old.slot>=slot):return false
 if w.record.marks.get("field",-1)>=slot:return false
 if role=="researcher" and not Orders.can_park(w):return false
 var e:={"slot":slot,"role":role,"carrier":"reed" if role=="researcher" else "private","phase":"ready","need":requested(w),"samples":0}
 e.archive=old.get("archive",[0,0,0]).duplicate()
 e.field_fee=Fee.terms_v1(e)
 if w.guest_parties.has(team_id(e)):return false
 if role=="traverse":e.rover={"pad":"coast","cargo":"hangar","x":0.0,"y":0.0,"z":0.0,"yaw":0.0}
 if role!="researcher" and not w.embark_party(team_id(e),TITLE,PEOPLE):return false
 if not Fee.reserve(w,e,grant(e)):
  if role!="researcher":w.disembark_party(team_id(e))
  return false
 if role!="researcher":e.phase="out"
 w.expedition=e
 return true

static func embark_reed(w,site:int,number:int,anchor:int) -> bool:
 var e:Dictionary=w.expedition
 if e.get("carrier")!="reed":return false
 var outward:bool=e.phase=="ready" and site==LAB
 if not outward and not (e.phase=="packed" and site==ISLAND):return false
 if e.has("duty"):
  if not valid(e,w.now,w.guest_parties,w.passage):return false
  if outward and not Orders.can_park(w):return false
  if outward and w.passage.get("phase","booked")!="booked" and w.passage.home!=anchor:return false
 var run:=Line.service(w.now,1)
 if not run.docked or run.origin!=site or run.number!=number or run.riders>Line.CAPACITY-1-PEOPLE:return false
 if outward:
  e.prior=w.passage.duplicate(true);e.anchor=anchor
  w.passage={"home":LAB,"dest":ISLAND,"step":0,"phase":"booked","leg":-1}
 if not Line.board(w,site,number):return false
 w.ports[str(site)].credits+=PEOPLE*Line.FARE
 e.phase="out" if outward else "back"
 return true

static func land(w,site:int,carrier:String) -> bool:
 var e:Dictionary=w.expedition
 if e.get("carrier")!=carrier or not aboard(e):return false
 if site!=(ISLAND if e.phase=="out" else LAB):return false
 if carrier=="private" and not w.disembark_party(team_id(e)):return false
 if e.phase=="back" and carrier=="reed":
  w.passage=e.prior;e.erase("prior");e.erase("anchor")
 e.phase="field" if site==ISLAND else "lab"
 return true

static func pack(w,home=null,shown:Dictionary={}) -> bool:
 var e:Dictionary=w.expedition
 if e.get("phase")!="field" or e.samples!=e.need:return false
 if e.has("duty") and not Orders.authorized(home,w,shown,"seal"):return false
 if e.has("rover"):
  if e.rover.cargo!="sampling":return false
  e.rover.cargo="samples"
 e.phase="packed"
 return true

static func load_return(w) -> bool:
 if w.get("trade_office") and w.trade_office.aboard():return false
 var e:Dictionary=w.expedition
 if not w.devices.online() or e.get("phase")!="packed" or e.carrier!="private":return false
 if e.has("rover") and e.rover.cargo!="samples":return false
 if not w.embark_party(team_id(e),TITLE,PEOPLE):return false
 if e.has("rover"):e.rover.cargo="hangar"
 e.phase="back";return true

static func file(w,home=null,shown:Dictionary={}) -> bool:
 var e:Dictionary=w.expedition
 if e.get("phase")!="lab" or e.samples!=e.need:return false
 if not valid(e,w.now,w.guest_parties,w.passage) or w.record.marks.get("field",-1)>=e.slot:return false
 if e.has("duty") and not Orders.authorized(home,w,shown,"file"):return false
 for i in KEYS.size():
  if int(e.samples)&(1<<i):e.archive[i]+=1
 w.captain_credits+=reward(e);e.phase="done"
 w.record.expedition(e,w.now)
 var samples:=brief(e.need)
 if e.has("duty"):
  var plan:="D" if e.duty.kind=="commission" else "C"
  samples="%s · %s → %s"%[plan,LABELS[Plan.first(e)],LABELS[Plan.control(e)]]
 w.report(LAB,"Echo Orchard field case received: "+samples+".")
 return true

# The captain can change their mind on the island and call their own ship.
static func recall(w,flight=null) -> bool:
 var e:Dictionary=w.expedition
 if not on_reed(e) or e.phase not in ["field","packed"]:return false
 if Recall.keep_reed(w,flight):
  w.captain_credits+=Line.escrow(e.prior)
  e.prior={};e.anchor=ISLAND
  return true
 w.ports[str(LAB)].credits+=Line.escrow(w.passage)+PEOPLE*Line.FARE
 w.passage=e.prior;e.erase("prior");e.erase("anchor");e.carrier="private"
 return false

# One local dish per seat, in crew order. Takeaway bread is outside MENU.
static func valid_rations(dishes:Variant) -> bool:
 if not dishes is Array or dishes.size()!=PEOPLE:return false
 for sku in dishes:
  if not sku is String or not Life.MENU.any(func(row):return row[0]==sku):return false
 return true

static func valid(e:Variant,now:int,parties:Dictionary,ticket:Dictionary) -> bool:
 if not e is Dictionary:return false
 if e.is_empty():return true
 if not Line.whole(e.get("slot")) or e.slot<0 or e.slot>int(now/SHIFT):return false
 if e.get("role") not in ["researcher","pilot","traverse"] or e.get("carrier") not in ["private","reed"]:return false
 if e.role!="researcher" and e.carrier!="private":return false
 if e.get("phase") not in ["ready","out","field","packed","back","lab","done"]:return false
 if e.has("rations") and (e.phase in ["ready","out"] or not valid_rations(e.rations)):return false
 if not Line.whole(e.get("need")) or int(e.need) not in MASKS or not Line.whole(e.get("samples")):return false
 if e.has("rover")!=(e.role=="traverse"):return false
 if e.has("rover"):
  var cart:Variant=e.rover
  if not cart is Dictionary or cart.get("pad") not in ["coast","meadow"]:return false
  var allowed:Array=["hangar","instruments","sampling","camped"] if e.phase=="field" else (["samples"] if e.phase=="packed" else ["hangar"])
  if cart.get("cargo") not in allowed:return false
  if e.phase=="field" and cart.cargo not in ["sampling","camped"] and (e.samples!=0 or e.has("rations")):return false
  for key in ["x","y","z","yaw"]:
   if typeof(cart.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(cart[key])) or absf(float(cart[key]))>250:return false
 var archive:Variant=e.get("archive")
 if not archive is Array or archive.size()!=KEYS.size():return false
 var total:=0
 for n in archive:
  if not Line.whole(n) or n<0 or n>e.slot+1:return false
  total+=int(n)
 if total%2!=0 or total>2*(int(e.slot)+int(e.phase=="done")):return false
 if e.phase=="ready" and e.carrier!="reed":return false
 var samples:=int(e.samples)
 if (samples & int(e.need))!=samples or (e.phase in ["ready","out"] and samples!=0):return false
 if e.phase in ["packed","back","lab","done"] and e.need!=samples:return false
 if e.has("duty") and not Plan.valid(e):return false
 if not Fee.valid(e):return false
 var party:Dictionary=parties.get(team_id(e),{}) if parties.get(team_id(e),{}) is Dictionary else {}
 if aboard(e) and e.carrier=="private":
  if party.get("seats")!=PEOPLE or party.get("title")!=TITLE or party.has("ticket"):return false
 elif not party.is_empty():return false
 if not on_reed(e):return not e.has("prior") and not e.has("anchor")
 if not Line.whole(e.get("anchor")) or int(e.anchor) not in preload("res://scripts/egregore_regions.gd").BERTH_CONTACT:return false
 var prior:Variant=e.get("prior")
 if not Line.valid(prior,now):return false
 if not prior.is_empty():
  if Line.travelling(prior) or Line.itinerary(prior)[Line.progress(prior)]!=LAB:return false
  if prior.phase!="booked" and prior.home!=e.anchor:return false
 var expected:String={"out":"outbound","field":"visiting","packed":"visiting","back":"return"}[e.phase]
 return ticket.get("home")==LAB and ticket.get("dest")==ISLAND and ticket.get("phase")==expected
