# SPDX-License-Identifier: GPL-3.0-or-later
extends "passage_schedule.gd"
## Ordinary network only. A planned stop belongs to the ship, not to a
## particular flight or helm session. A jump, a flyby or paying a bill never
## counts as a stop. Only docking consumes it. Never persist a price or order.
const Wallet=preload("credit_wallet.gd")
const L=preload("game_language.gd")
static func t(text:String)->String:return L.t(text,"passage")

func docked(a,id:int):
 if next()!=id:return
 pending.pop_front();details.pop_front()
 if not active():return
 # Plot the next stop, but do not launch, run the drive, land or pay.
 var target:=next()
 if not known(a,target):return
 if a.sector!=a.CATALOG[target].sector:a.plot(target,true)
 else:a.select(target)
 a.say(t("Next · %s")%a.CATALOG[target].name)

static func known(a,id:int)->bool:
 return id in R.BERTH_CONTACT and id in a.chart_contacts(a.CATALOG[id].sector)

static func port(a,id:int)->bool:
 return id in R.PORT_CONTACT and a.CATALOG[id].kind=="station"

static func here(f)->int:
 return R.BERTH_CONTACT[f.berth] if f.mode==f.Mode.BERTH else -1

static func leg(f,from:int,to:int)->Dictionary:
 var a=f.avionics
 var origin:int=a.sector if from<0 else a.CATALOG[from].sector
 var pos:Vector3=f.location if from<0 else f.landing_point(a.CATALOG[from].site)
 var speed:float=f.velocity.length() if from<0 else 0.
 var end:int=a.CATALOG[to].sector
 var path:Array=R.passage(origin,end)
 if end!=origin and path.is_empty():return {}
 var cost:Dictionary=f.autopilot.estimate(f,origin,pos,speed,end,f.autopilot.contact_goal(f,to))
 cost.merge({"from":from,"to":to,"path":path})
 return cost

# Forecast each departure from the expected remainder. In particular, the
# ceiling + reserve is an admission threshold, not what a leg burns.
static func forecast(f,stops:Array,from_fuel:=-1.)->Dictionary:
 if stops.is_empty() or stops.size()>MAX_STOPS:return {}
 var a=f.avionics
 var parts:=[]
 var origin:=-1
 for id in stops:
  if not known(a,id) or origin==id:return {}
  var step:=leg(f,origin,id)
  if step.is_empty():return {}
  parts.append(step)
  origin=id
 return total_for(f,parts,from_fuel)

# On an island there is no dock pump. Reserve enough *before leaving the
# previous station* to get past consecutive dry stops. Keep the per-leg
# threshold separate from the fuel to carry to the next pump.
static func total_for(f,parts:Array,from_fuel:=-1.)->Dictionary:
 var a=f.avionics
 var remaining:float=a.fuel if from_fuel<0. else from_fuel
 var result:={"legs":[],"stops":[],"fuel":remaining,"total":0,"burn":0.,"shift":0,"cruise":0.,"jumps":0,"seconds":0.,"beyond":false,"dry":false}
 var carry:=0.
 for i in range(parts.size()-1,-1,-1):
  var step:Dictionary=parts[i].duplicate()
  step.station=port(a,here(f) if step.from<0 else step.from)
  step.coast=port(a,step.to) and step.jumps==0 and (not a.enabled[4] or (i==0 and remaining<step.need))
  if step.coast:
   step.need=0;step.burn=0.;step.cruise=0.;step.seconds=0.
  if port(a,step.to):carry=0.
  carry+=step.burn
  step.minimum=0 if step.coast else ceili(carry+f.autopilot.RESERVE)
  result.legs.push_front(step)
  result.stops.push_front(step.to)
 for step in result.legs:
  step.before=remaining
  step.missing=maxf(0.,step.minimum-remaining)
  step.price=Wallet.fuel_price(remaining,step.minimum) if step.station and step.minimum<=a.TANK else 0
  step.added=Wallet.Bill.tank_after(remaining,step.price)-remaining
  if step.minimum>a.TANK:result.beyond=true
  if step.missing>0. and not step.station:result.dry=true
  # A shortfall away from a pump is a demand on the captain's own
  # supplies. Never turn it into a fictitious purchase from that island.
  step.own=maxf(0.,step.missing-step.added)
  remaining=maxf(0.,minf(a.TANK,remaining+step.added+step.own)-step.burn)
  step.after=remaining
  result.total+=step.price
  result.burn+=step.burn;result.shift+=step.shift;result.cruise+=step.cruise
  result.jumps+=step.jumps;result.seconds+=step.seconds+step.jumps*(a.SHIFT_TIME+3.)
 result.fuel=remaining
 return result

# With four inhabited regions the complete set of on-corridor stops fits
# in memory. Keep alternatives per endpoint: a cheaper early arrival and a
# later one with more fuel can enable different onward legs. Every paid
# segment strictly advances along the corridor. A local rescue detour is
# permitted once at the start, and never grants a free inter-region jump.
static func options(f,id:int,except:Array=[])->Array:
 var a=f.avionics
 var direct:=forecast(f,[id])
 if direct.is_empty():return []
 var result:=[direct]
 var path:Array=direct.legs[0].path
 var queue:Array=[{"stops":[],"at":-2}]
 var stations:Array=[]
 for k in R.PORT_CONTACT:
  if k==id or k==here(f) or k in except or not port(a,k) or not known(a,k):continue
  var rank:int=-1 if a.CATALOG[k].sector==a.sector else path.find(a.CATALOG[k].sector)
  if rank<0 and a.CATALOG[k].sector!=a.sector:continue
  if rank<0 and port(a,here(f)):continue
  stations.append({"id":k,"at":rank})
 var best_count:=MAX_STOPS
 while not queue.is_empty():
  var q:Dictionary=queue.pop_front()
  if q.stops.size()+1>best_count:continue
  for s in stations:
   if s.at<=q.at:continue
   var via:Array=q.stops+[s.id]
   var offer:=forecast(f,via+[id])
   if offer.is_empty():continue
   var first:Dictionary=offer.legs[0]
   if first.missing>0.:continue
   var outbound:Dictionary=offer.legs[-2]
   if outbound.need>a.TANK:continue
   var last:Dictionary=offer.legs[-1]
   if last.need>a.TANK:
    if via.size()+1<MAX_STOPS:queue.append({"stops":via,"at":s.at})
    continue
   best_count=mini(best_count,via.size())
   result.append(offer)
 # Prefer fewer stops and lower spend. Given equal choices keep the most
 # advanced station, so a captain need not dock at every gate they cross.
 var alternatives:=result.slice(1)
 alternatives.sort_custom(func(x,y):
  if x.stops.size()!=y.stops.size():return x.stops.size()<y.stops.size()
  if x.total!=y.total:return x.total<y.total
  if absf(x.burn-y.burn)>.01:return x.burn<y.burn
  if x.legs[0].jumps!=y.legs[0].jumps:return x.legs[0].jumps>y.legs[0].jumps
  return x.stops[0]<y.stops[0])
 return [direct]+alternatives

# The map and a refused autopilot request must agree about a reachable
# stop. Right after leaving the pump a berth is still nearby, but going
# straight back there won't help if the pilot already spent the last wage.
# Keep it in the list (e.g. for an intended return). Prefer another station
# on the corridor when the ship can get there using its remaining fuel.
static func preferred(f,choices:Array)->int:
 if choices.size()<2 or choices[0].legs[0].need<=f.avionics.fuel:return 0
 var a=f.avionics
 if f.mode==f.Mode.FLYING and f.berth>=0 and f.berth<R.BERTH_CONTACT.size():
  var last:int=R.BERTH_CONTACT[f.berth]
  if port(a,last) and a.CATALOG[last].sector==a.sector and a.range_to(last)<=a.HAIL_RANGE:
   for i in range(1,choices.size()):
    if choices[i].stops[0]!=last:return i
 return 1

static func blocker(f,offer:Dictionary)->String:
 if offer.is_empty():return t("Destination unavailable")
 var a=f.avionics
 if f.remote_helm or f.get_parent().crew.bridge.guest:return t("Use your own ship")
 if f.expedition.away() or a.charge>0 or a.transit>0 or f.mode not in [f.Mode.FLYING,f.Mode.BERTH]:return t("Finish the manoeuvre first")
 if a.airlock_busy or a.plant.deployed:return t("Recover the pilot and Kite first")
 if a.raid.block()!="":return a.raid.block()
 if a.world.devices.launch_blocker()!="":return t("Fit missing boards before launch")
 if not a.enabled[0]:return t("Switch on thrusters")
 if not a.enabled[4] and not offer.legs[0].coast:return t("Power the shift drive")
 if a.deployed:return t("Stow weapons")
 for step in offer.legs:
  if step.minimum>a.TANK:return t("Beyond tank range · Repair or stop")
 return ""

func select_route(f,stops:Array,rows:Array=[])->String:
 var a=f.avionics
 var ship=f.get_parent()
 if stops.is_empty() or stops.size()>MAX_STOPS or stops[0]==here(f):return t("Choose another destination")
 if not ship.store.writable:return t("Cannot save this course")
 var issue:=blocker(f,forecast(f,stops))
 if issue!="":return issue
 if rows.is_empty():rows=rows_for(stops)
 if not valid(rows) or ids(rows)!=stops:return t("Check the order of stops")
 var prev:=details.duplicate(true)
 var old:Dictionary=ship.store.systems.duplicate(true)
 var order:int=ship.computer.saving_target
 set_stops(rows)
 ship.computer.saving_target=next()
 var ok:bool=ship.store.save(ship.rows)
 ship.computer.saving_target=order
 if not ok:
  set_stops(prev);ship.store.systems=old
  return t("Cannot save this course")
 a.navigate_to(next())
 return ""
