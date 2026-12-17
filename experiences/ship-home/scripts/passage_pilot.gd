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
signal finished(report:String)

func active() -> bool:return destination>=0 or guiding

func title(a) -> String:
 if mark_sector>=0:return "Survey entry" if survey_entry else "Waypoint"
 return a.CATALOG[destination if destination>=0 else a.target].name

func endpoint(f) -> Vector3:
 var a=f.avionics
 if mark_sector>=0:return a.ORIGINS[mark_sector]+mark
 if a.CATALOG[destination].has("stand_off"):
  return a.ORIGINS[a.sector]+a.CATALOG[destination].stand_off
 if a.CATALOG[destination].has("drift"):return a.position_of(destination)
 return f.landing_point(a.CATALOG[destination].site)+Vector3.UP*70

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
 if not available(f,sector,fly):return false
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
 guiding=false
 destination=-1;phase="";last_sector=-1
 f.throttle=0;f.turn_rate=Vector3.ZERO
 if brake:f.velocity=Vector3.ZERO
 f.avionics.cruise=false;f.avionics.charge=0
 if not report.is_empty():
  f.avionics.say(report);finished.emit(report)

func available(f,sector:int,fly:bool) -> bool:
 var a=f.avionics
 if a.raid.block()!="":a.say(a.raid.block());return false
 if a.airlock_busy:a.say("Recover the spacewalker first");return false
 if f.mode==f.Mode.LANDING or a.transit>0 or a.charge>0 or f.remote_helm:
  a.say("Helm unavailable during manoeuvre");return false
 if not fly:return true
 if f.mode!=f.Mode.FLYING:
  a.say("Engage during normal flight");return false
 var legs:Array=a.Regions.passage(a.sector,sector)
 if sector!=a.sector and legs.is_empty():
  a.say("No shift corridor to this region");return false
 if not a.enabled[0] or not a.enabled[4] or a.deployed:
  a.say("Power thrusters and shift drive; stow hardpoints");return false
 if a.fuel<1+legs.size()*a.JUMP_COST:
  a.say("Not enough fuel for the plotted passage");return false
 return true

func engage(f,id:int) -> bool:
 var a=f.avionics
 if id<0 or id>=a.CATALOG.size() or not (a.CATALOG[id].has("site") or a.CATALOG[id].has("drift") or a.CATALOG[id].has("stand_off")):
  a.say("Select a port or spacewalk site in the atlas");return false
 if not available(f,a.CATALOG[id].sector,true) or not a.navigate_to(id):return false
 destination=id
 start(f)
 return true

func start(f) -> void:
 phase="Routing";last_sector=-1
 var a=f.avionics
 jumps=a.Regions.passage(a.sector,mark_sector if guiding else a.CATALOG[destination].sector).size()
 leg=0
 f.avionics.boost=0;f.avionics.cruise=false
 f.turn_rate=Vector3.ZERO;f.stick=Vector2.ZERO
 f.avionics.say("Autopilot · "+title(f.avionics))

func progress(f) -> String:
 var a=f.avionics
 if a.route>=0:
  var action:="Aligning"
  if a.transit>0:action=a.shift_phase().capitalize()
  elif a.charge>0:action="Charging %d%%"%roundi(a.charge*100/3)
  elif phase=="Clearing":action="Clearing · "+a.Regions.range_text(maxf(0,cruise_height-f.location.y))
  return "Jump %d/%d  ·  %s  ·  %s"%[leg+1,maxi(1,jumps),a.SECTORS[a.route],action]
 var delta:Vector3=endpoint(f)-f.location
 var detail:=phase
 if phase=="Climbing":detail="Clearance +"+a.Regions.range_text(maxf(0,cruise_height-f.location.y))
 return "%s  ·  %s  ·  %s"%[title(a),detail,a.Regions.range_text(delta.length())]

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
 if not a.enabled[0] or not a.enabled[4] or a.deployed or a.fuel<1:
  stop(f,"Autopilot disengaged · check drive and fuel");return
 var sector:int=mark_sector if guiding else a.CATALOG[destination].sector
 if (a.route<0 and a.sector!=sector) or (a.route>=0 and a.arrival_target!=(a.Regions.GATE_CONTACT[sector] if guiding else destination)):
  stop(f,"Course changed · manual helm");return
 var goal:=endpoint(f)
 if a.sector!=last_sector:
  if last_sector>=0:leg+=1
  last_sector=a.sector
  departure(f,goal)
 var waypoint:=Vector3(f.location.x,cruise_height,f.location.z)
 if phase=="Clearing":
  if not a.mass_locked():phase="Aligning"
  elif waypoint.y<=f.location.y+.5:
   stop(f,"Cannot clear the local mass shadow");return
 elif phase=="Climbing" and absf(f.location.y-cruise_height)<1:
  f.velocity.y=0;cruise_height=f.location.y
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
   if a.CATALOG[destination].has("drift"):
    f.attitude=Basis.IDENTITY
    stop(f,"Holding position · Stand and choose Spacewalk");return
   stop(f,"At "+a.CATALOG[destination].name+" · holding above the pad");return
 var offset:Vector3=waypoint-f.location
 if offset.length_squared()<0.000001:return
 # Long atmospheric exits use powered ascent, without publishing a false
 # horizontal cruise segment. Alignment is checked every simulation step.
 var cruise:bool=phase=="Cruising" and offset.length()>120
 a.cruise=cruise
 var limit:float=a.Regions.CRUISE_SPEED if cruise else 22.0
 if phase in ["Clearing","Climbing"] or (phase=="Approaching" and absf(offset.y)>100.):
  limit=86.
 var speed:=minf(limit,sqrt(2.0*14.0*offset.length()))
 f.velocity=f.velocity.move_toward(offset.normalized()*speed*f.avionics.drive_output(), (55 if cruise else 16)*dt)
 var step:Vector3=(f.velocity*dt).limit_length(offset.length())
 var next:Vector3=f.location+step
 if next.distance_to(a.ORIGINS[a.sector])>a.Regions.FLIGHT_RADIUS and next.distance_to(a.ORIGINS[a.sector])>f.location.distance_to(a.ORIGINS[a.sector]):
  stop(f,"Approach outside flight space · Holding position");return
 if f.hits_structure(f.location,next) or f.hits_island(next):
  stop(f,"Approach obstructed · holding position");return
 f.location+=step;f.throttle=clampf(speed/limit,0,1)
 if Vector2(offset.x,offset.z).length()>1:
  f.attitude=f.attitude.slerp(Basis.looking_at(offset.normalized()),minf(1,dt*1.7)).orthonormalized()
