# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The helm follows the same atlas corridors, drive interlocks and fuel supply as the captain.
var destination:=-1
# Free fixes never occupy a berth ID. They survive manual helm and inspection of contacts.
var mark_sector:=-1
var mark:=Vector3.ZERO # metres relative to the sector origin
var survey_entry:=false
var guiding:=false
var phase:=""
var cruise_height:=0.0
var last_sector:=-1
var jumps:=0
var leg:=0
var warned:=false
var thrusters_only:=false
const L=preload("game_language.gd")
const Pump=preload("ship_service/bill.gd")
const RESERVE:=1.
const CruiseLaw=preload("haul/cruise.gd")
const CRUISE_END:=CruiseLaw.END
signal finished(report:String)

func active() -> bool:return destination>=0 or guiding

func title(a) -> String:
 if mark_sector>=0:return "Survey entry" if survey_entry else "Waypoint"
 return a.CATALOG[destination if destination>=0 else a.target].name

func endpoint(f) -> Vector3:
 var a=f.avionics
 if mark_sector>=0:return a.ORIGINS[mark_sector]+mark
 return contact_goal(f,destination)

static func contact_goal(f,id:int) -> Vector3:
 var a=f.avionics
 var entry:Dictionary=a.CATALOG[id]
 if entry.has("stand_off"):return a.ORIGINS[entry.sector]+entry.stand_off
 if id==a.Regions.SISKIN or entry.has("drift"):return a.position_of(id)
 return f.landing_point(entry.site)+Vector3.UP*70

# The drive pays each jump once. Only the last horizontal leg uses cruise.
# Estimate the slow approach using the same braking law as steer(). Keep the
# one-unit reserve even on a completely local flight. Never count a bypass
# that may expire during the trip as permanent engine power.
static func fuel_needed(f,sector:int,goal:Vector3) -> int:
 var a=f.avionics
 return estimate(f,a.sector,f.location,f.velocity.length(),sector,goal).need

# Use the same braking law for live admission, previews, and *future*
# departures. Do not put the ship at a hypothetical berth to query the cost.
static func estimate(f,origin:int,at:Vector3,speed:float,sector:int,goal:Vector3) -> Dictionary:
 var a=f.avionics
 var jumps:int=a.Regions.passage(origin,sector).size()
 var start:Vector3=at if jumps==0 else a.ORIGINS[sector]+a.ENTRY_OFFSET
 var span:=Vector2(goal.x-start.x,goal.z-start.z).length()
 var shift:float=jumps*a.JUMP_COST
 var seconds:=0.
 if span>CRUISE_END and (start.distance_to(goal)>=180. or f.hits_structure(start,goal)):
  seconds=CruiseLaw.seconds(span,a.sustained_drive(),speed if jumps==0 else 0.)
 var cruise:float=seconds*a.cruise_burn(1.)
 # The reserve travels with the captain. Never buy or burn it twice.
 return {"jumps":jumps,"shift":int(shift),"cruise":cruise,"need":ceili(shift+cruise+RESERVE),
  "burn":shift+cruise,"seconds":seconds,"span":span}

static func cost_line(f,id:int)->String:
 var a=f.avionics
 var entry:Dictionary=a.CATALOG[id]
 var e:=estimate(f,a.sector,f.location,f.velocity.length(),entry.sector,contact_goal(f,id))
 if not e.jumps:
  if service_port(f,id) and (not a.enabled[4] or a.fuel<e.need):
   return L.t("Thrusters only · 0 fuel","passage")
  return L.t("Autopilot · %d fuel","passage")%e.need
 return L.t("Jump %d (%d cr) · Need %d","passage")%[e.shift,e.shift*Pump.FUEL_PRICE,e.need]

func route_fuel(f,sector:int,id:int) -> int:
 if mark_sector==sector:return fuel_needed(f,sector,f.avionics.ORIGINS[sector]+mark)
 return fuel_needed(f,sector,contact_goal(f,id))

func forget(f) -> void:
 stop(f,"")
 mark_sector=-1;mark=Vector3.ZERO;survey_entry=false

func problem(f,sector:int,local:Vector3) -> String:
 var a=f.avionics
 if sector<0 or sector>=a.ORIGINS.size() or not local.is_finite() or local.length()>a.Regions.FLIGHT_RADIUS:return "Outside flight space"
 var pos:Vector3=a.ORIGINS[sector]+local
 if f.hits_island(pos) or f.hits_structure(pos+Vector3.UP*0.1,pos):return "Obstructed · raise altitude"
 if sector!=a.sector and a.Regions.passage(a.sector,sector).is_empty():return "No shift corridor"
 return ""

func set_mark(f,sector:int,local:Vector3,survey:bool=false,fly:bool=false) -> bool:
 var a=f.avionics
 var issue:=problem(f,sector,local)
 if issue!="":a.say(issue);return false
 if not available(f,sector,fly,a.ORIGINS[sector]+local):return false
 forget(f)
 mark_sector=sector;mark=local;survey_entry=survey
 if sector!=a.sector:a.plot(a.Regions.GATE_CONTACT[sector],true)
 else:a.route=-1;a.arrival_target=-1
 if fly:
  guiding=true
  start(f)
 else:a.say(title(a)+" · Course set")
 return true

func resume(f) -> bool:
 var a=f.avionics
 if mark_sector>=0:return set_mark(f,mark_sector,mark,survey_entry,true)
 return engage(f,a.arrival_target if a.route>=0 else a.target)

func manual(f) -> void:
 stop(f,"Manual helm",false)

func stop(f,report:String,brake:bool=true) -> void:
 if not active():return
 guiding=false;thrusters_only=false
 destination=-1;phase="";last_sector=-1
 f.throttle=0;f.turn_rate=Vector3.ZERO
 if brake:f.velocity=Vector3.ZERO
 f.avionics.cruise=false;f.avionics.charge=0
 if not report.is_empty():
  f.avionics.say(report);finished.emit(report)

static func service_port(f,id:int) -> bool:
 var a=f.avionics
 return a.Regions.services_hulls(id) and a.CATALOG[id].sector==a.sector

static func nearest_service(f) -> int:
 var best:=-1
 for id in f.Regions.PORT_CONTACT:
  if service_port(f,id) and (best<0 or f.avionics.range_to(id)<f.avionics.range_to(best)):best=id
 return best

func available(f,sector:int,fly:bool,goal:Vector3,port:=-1) -> bool:
 var a=f.avionics
 if f.expedition.away():a.say("Return via Atlas");return false
 if a.raid.block()!="":a.say(a.raid.block());return false
 if a.airlock_busy:a.say("Recover the spacewalker first");return false
 if f.mode==f.Mode.LANDING or a.transit>0 or a.charge>0 or f.remote_helm:
  a.say("Helm unavailable during manoeuvre");return false
 if not fly:return true
 var hardware:String=a.world.devices.launch_blocker()
 if hardware!="":a.say(hardware);return false
 if f.mode!=f.Mode.FLYING:
  a.say("Engage during normal flight");return false
 var legs:Array=a.Regions.passage(a.sector,sector)
 if sector!=a.sector and legs.is_empty():
  a.say("No shift corridor to this region");return false
 if not a.enabled[0] or a.deployed:
  a.say("Power thrusters and stow hardpoints");return false
 if not a.enabled[4] and not service_port(f,port):
  a.say("Shift drive off · Dock at a local station to restore power");return false
 var need:=fuel_needed(f,sector,goal)
 if a.fuel<need and not service_port(f,port):
  var station:=-1
  if port in a.Regions.BERTH_CONTACT:
   var choices:Array=a.itinerary.options(f,port)
   var index:int=a.itinerary.preferred(f,choices)
   if index>0:station=choices[index].stops[0]
  if station<0 and need<=a.TANK:station=nearest_service(f)
  if station>=0:
   a.say(L.t("Need %d fuel · Refuel at %s","passage")%[need,a.CATALOG[station].name])
  else:
   a.say(L.t("Need %d fuel · Stop en route" if need>a.TANK else "Need %d fuel · Split cargo ice","passage")%need)
  return false
 return true

func engage(f,id:int) -> bool:
 var a=f.avionics
 if not a.pilot_stop(id):
  a.say("Select a port or spacewalk site in the atlas");return false
 if not available(f,a.CATALOG[id].sector,true,contact_goal(f,id),id) or not a.navigate_to(id):return false
 destination=id
 start(f)
 return true

func start(f) -> void:
 phase="Routing";last_sector=-1;warned=false
 var a=f.avionics
 jumps=a.Regions.passage(a.sector,mark_sector if guiding else a.CATALOG[destination].sector).size()
 leg=0
 thrusters_only=service_port(f,destination) and (not a.enabled[4] or a.fuel<fuel_needed(f,a.sector,endpoint(f)))
 f.avionics.boost=0;f.avionics.cruise=false
 f.turn_rate=Vector3.ZERO;f.stick=Vector2.ZERO
 f.avionics.say(("Thrusters only · " if thrusters_only else "Autopilot · ")+title(f.avionics))

# Localise only the readout. Phase, stop reasons and waypoint IDs remain
# language-independent for the flight controller and course records.
func display_title(a) -> String:
 return L.t(title(a),"atlas-sounding") if mark_sector>=0 else title(a)

func display_phase() -> String:
 return L.t("Thrusters","passage") if thrusters_only else L.t(phase,"helm")

static func distance(metres:float) -> String:
 return L.t("%.1f km","atlas")%(metres/1000.) if metres>=1000. else L.t("%d m","atlas")%roundi(metres)

func jump_count() -> String:
 return L.t("Jump %d/%d","helm")%[leg+1,maxi(1,jumps)]

func progress(f) -> String:
 var a=f.avionics
 if a.route>=0:
  var action:=L.t("Aligning","helm")
  if a.transit>0:action=L.t(a.shift_phase(),"helm")
  elif a.charge>0:action=L.t("Charging %d%%","helm")%roundi(a.charge*100/a.SHIFT_CHARGE_SECONDS)
  elif phase=="Clearing":action=display_phase()+" · "+distance(maxf(0,cruise_height-f.location.y))
  return "%s  ·  %s  ·  %s"%[jump_count(),a.SECTORS[a.route],action]
 var detail:=display_phase()
 if phase=="Climbing":detail=L.t(phase,"helm")+" +"+distance(maxf(0,cruise_height-f.location.y))
 return "%s  ·  %s  ·  %s"%[display_title(a),detail,distance(endpoint(f).distance_to(f.location))]

func readout(f) -> String:
 return L.t("Auto","helm")+"  ·  "+(jump_count() if f.avionics.transit>0 else progress(f))

# Only terrain beneath this leg affects the shared horizontal cruise segment.
# Test the actual station and field colliders rather than all buildings in a region.
func corridor(f,goal:Vector3) -> float:
 var start:Vector3=f.location
 # Never fly under an elevated landing pad and then climb through it.
 # A free waypoint still uses the shortest safe cruise level.
 var height:=start.y
 if not guiding and f.avionics.CATALOG[destination].has("site"):
  height=maxf(height,goal.y)
 var from:=Vector2(start.x,start.z)
 var to:=Vector2(goal.x,goal.z)
 if from.distance_squared_to(to)<1.:return height
 for zone:Vector4 in f.air_zones:
  var centre:=Vector2(zone.x,zone.z)
  var near:=Geometry2D.get_closest_point_to_segment(centre,from,to)
  if centre.distance_to(near)>zone.w*1.3+10.:continue
  height=maxf(height,zone.y+zone.w*.70+12.)
 for attempt in 32:
  if not f.hits_structure(Vector3(start.x,height,start.z),Vector3(goal.x,height,goal.z)):break
  height+=24.
 return height

func departure(f,goal:Vector3) -> void:
 var a=f.avionics
 if a.route>=0:
  if not a.mass_locked():phase="Aligning";return
  phase="Clearing"
  cruise_height=f.location.y
  var gate:Vector3=a.position_of(a.Regions.GATE_CONTACT[a.sector])
  if gate.distance_to(f.location)<75.:cruise_height=maxf(cruise_height,gate.y+80.)
  for zone:Vector4 in f.air_zones:
   var radius:float=f.shell_radius(zone.w)
   var span:float=radius*radius-Vector2(f.location.x-zone.x,f.location.z-zone.z).length_squared()
   if span>0.:cruise_height=maxf(cruise_height,zone.y+sqrt(span)*f.coast.CLOUD_HEIGHT+6.)
  return
 if f.location.distance_to(goal)<180. and not f.hits_structure(f.location,goal):
  phase="Approaching";return
 cruise_height=corridor(f,goal)
 phase="Climbing"

func steer(f,dt:float) -> void:
 var a=f.avionics
 if destination==a.Regions.SISKIN and not a.eva_stop(destination):
  stop(f,a.world.Cutter.text("Siskin under tow to Lantern Station."));return
 if not thrusters_only and (a.fuel<RESERVE or not a.enabled[4]) and service_port(f,destination):
  thrusters_only=true;a.cruise=false;a.say("Station approach · Thrusters only")
 if not a.enabled[0] or a.deployed or (not thrusters_only and (not a.enabled[4] or a.fuel<RESERVE)):
  stop(f,"Autopilot disengaged · check drive and fuel");return
 var sector:int=mark_sector if guiding else a.CATALOG[destination].sector
 if (a.route<0 and a.sector!=sector) or (a.route>=0 and a.arrival_target!=(a.Regions.GATE_CONTACT[sector] if guiding else destination)):
  stop(f,"Course changed · manual helm");return
 var goal:=endpoint(f)
 if not thrusters_only and not warned and a.fuel<3. and phase=="Cruising" and a.fuel<fuel_needed(f,sector,goal)-1:
  warned=true;a.say("Low fuel · Splitter on lower deck")
 if a.sector!=last_sector:
  if last_sector>=0:leg+=1
  last_sector=a.sector
  departure(f,goal)
 var waypoint:=Vector3(f.location.x,cruise_height,f.location.z)
 if phase=="Clearing":
  if not a.mass_locked():phase="Aligning"
  elif waypoint.y<=f.location.y+.5:
   stop(f,"Cannot clear the local mass shadow");return
 elif phase=="Climbing" and f.location.y==waypoint.y:
  # The corridor is checked at this exact height. A lane even a metre
  # lower can cut through a rock when leaving a tilted field.
  f.velocity.y=0
  phase="Cruising"
 if phase=="Aligning":
  f.velocity=Vector3.ZERO;f.throttle=0;a.cruise=false
  var axis:Vector3=a.jump_axis()
  f.attitude=f.attitude.slerp(Basis.looking_at(axis),minf(1,dt*1.7)).orthonormalized()
  if (-f.attitude.z).dot(axis)>0.995:
   var issue:String=a.blocker("jump")
   if issue!="":stop(f,issue)
   else:a.jump()
  return
 if phase=="Cruising":
  waypoint=Vector3(goal.x,cruise_height,goal.z)
  if f.location.distance_to(waypoint)<1:phase="Approaching"
 if phase=="Approaching":
  waypoint=goal
  if f.location.distance_to(goal)<1:
   if guiding:
    if survey_entry:f.attitude=Basis.looking_at(a.world.survey.entry_heading(sector,mark))
    stop(f,"Survey entry · Take manual control" if survey_entry else "Waypoint reached · Holding position");return
   a.select(destination)
   if a.CATALOG[destination].has("stand_off"):
    f.attitude=Basis.looking_at(f.location.direction_to(a.position_of(destination)),Vector3.UP)
    stop(f,"Holding position  ·  "+a.CATALOG[destination].name);return
   if a.eva_stop(destination):
    f.attitude=Basis.IDENTITY
    stop(f,"Holding position · Stand and choose Spacewalk");return
   if a.itinerary.wants_landing(destination) and a.CATALOG[destination].has("site"):
    finish_approach(f);return
   stop(f,"At "+a.CATALOG[destination].name+" · holding above the pad");return
 var offset:Vector3=waypoint-f.location
 if offset.length_squared()<0.000001 and phase!="Climbing":return
 # Long atmospheric exits use powered ascent, without publishing a false
 # horizontal cruise segment. Alignment is checked every simulation step.
 var cruise:bool=not thrusters_only and phase=="Cruising" and offset.length()>CRUISE_END
 a.cruise=cruise
 var limit:float=a.Regions.CRUISE_SPEED if cruise else 22.0
 if phase in ["Clearing","Climbing"] or (phase=="Approaching" and absf(offset.y)>100.):
  limit=22. if thrusters_only else 86.
 var speed:=minf(limit,sqrt(2.0*14.0*offset.length()))
 f.velocity=f.velocity.move_toward(offset.normalized()*speed*f.avionics.drive_output(), (55 if cruise else 16)*dt)
 var step:Vector3=(f.velocity*dt).limit_length(offset.length())
 var next:Vector3=f.location+step
 # Settle sub-millimetre residuals at float precision. The final vertical
 # segment must pass the same bounds and collision checks as every step.
 if phase=="Climbing" and (absf(offset.y)<.001 or (next.y==f.location.y and step.y*offset.y>0.)):
  next.y=waypoint.y
 if next.distance_to(a.ORIGINS[a.sector])>a.Regions.FLIGHT_RADIUS and next.distance_to(a.ORIGINS[a.sector])>f.location.distance_to(a.ORIGINS[a.sector]):
  stop(f,"Approach outside flight space · Holding position");return
 if f.hits_structure(f.location,next) or f.hits_island(next):
  stop(f,"Approach obstructed · holding position");return
 f.location+=step;f.throttle=clampf(speed/limit,0,1)
 if Vector2(offset.x,offset.z).length()>1:
  f.attitude=f.attitude.slerp(Basis.looking_at(offset.normalized()),minf(1,dt*1.7)).orthonormalized()

# Auto-docking is a per-stop instruction. Use the same radio exchange,
# occupancy check and interruptible landing as a pilot at the controls.
func finish_approach(f):
 var a=f.avionics
 var id:=destination
 var ship=f.get_parent()
 if f.remote_helm or ship.crew.bridge.guest or not ship.walker.seated:
  stop(f,L.t("Return to the helm for landing","passage"));return
 var reason:String=f.launch_blocker()
 if reason!="":stop(f,reason);return
 if a.incoming>0 or a.raid.block()!="" or a.target!=id or not f.in_approach(a.CATALOG[id].site):
  stop(f,L.t("Holding above the pad","passage"));return
 stop(f,"")
 if a.CATALOG[id].kind=="station" and a.permit!=id:
  a.hail()
  if a.permit!=id:
   finished.emit(a.reply);return
 f.request_landing("auto")
 finished.emit(a.reply)
