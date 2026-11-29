# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The helm follows the same atlas corridors, drive interlocks and fuel supply as the captain.
var destination:=-1
var phase:=""
var cruise_height:=0.0
var last_sector:=-1
signal finished(report:String)

func stop(f,report:String) -> void:
 if destination<0:return
 destination=-1;phase="";last_sector=-1
 f.throttle=0;f.velocity=Vector3.ZERO;f.turn_rate=Vector3.ZERO
 f.avionics.cruise=false;f.avionics.charge=0
 if not report.is_empty():
  f.avionics.say(report);finished.emit(report)

func engage(f,id:int) -> bool:
 var a=f.avionics
 if f.mode!=f.Mode.FLYING or a.transit>0 or a.charge>0:
  a.say("Engage during normal flight");return false
 if id<0 or id>=a.CATALOG.size() or not a.CATALOG[id].has("site"):
  a.say("Select a station or island in the atlas");return false
 var legs:Array=a.Regions.passage(a.sector,a.CATALOG[id].sector)
 if a.CATALOG[id].sector!=a.sector and legs.is_empty():
  a.say("No shift corridor to this region");return false
 if not a.enabled[0] or not a.enabled[4] or a.deployed:
  a.say("Power thrusters and shift drive; stow hardpoints");return false
 if a.fuel<1+legs.size()*a.JUMP_COST:
  a.say("Not enough fuel for the plotted passage");return false
 if not a.navigate_to(id):return false
 destination=id;phase="Climbing";last_sector=-1;a.boost=0;a.cruise=false
 f.turn_rate=Vector3.ZERO;f.stick=Vector2.ZERO
 a.say("Autopilot · "+a.CATALOG[id].name)
 return true

func steer(f,dt:float) -> void:
 var a=f.avionics
 if not a.enabled[0] or not a.enabled[4] or a.deployed or a.fuel<1:
  stop(f,"Autopilot disengaged · check drive and fuel");return
 if a.route>=0 and a.arrival_target!=destination or a.route<0 and a.target!=destination:
  stop(f,"Course changed · manual helm");return
 if a.sector!=last_sector:
  last_sector=a.sector
  # Cruise above the highest berth and its atmosphere before crossing the region.
  cruise_height=a.ORIGINS[a.sector].y+350.0
  for site in a.Regions.BERTH_CONTACT:
   if a.CATALOG[site].sector==a.sector:
    var radius:float=a.Regions.ISLANDS.get(site,[0])[0]
    cruise_height=maxf(cruise_height,a.position_of(site).y+f.shell_radius(radius)*f.coast.CLOUD_HEIGHT+65)
  cruise_height=maxf(cruise_height,f.location.y)
  phase="Climbing"
 var endpoint:Vector3=f.landing_point(a.CATALOG[destination].site)+Vector3.UP*70
 var waypoint:=Vector3(f.location.x,cruise_height,f.location.z)
 if phase=="Climbing" and absf(f.location.y-cruise_height)<1:
  phase="Aligning" if a.route>=0 else "Cruising"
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
  waypoint=Vector3(endpoint.x,cruise_height,endpoint.z)
  if f.location.distance_to(waypoint)<1:phase="Approaching"
 if phase=="Approaching":
  waypoint=endpoint
  if f.location.distance_to(endpoint)<1:
   stop(f,"At "+a.CATALOG[destination].name+" · holding above the pad");return
 var offset:Vector3=waypoint-f.location
 if offset.length_squared()<0.000001:return
 var cruise:bool=phase=="Cruising" and offset.length()>120
 a.cruise=cruise
 var limit:float=a.Regions.CRUISE_SPEED if cruise else 22.0
 var speed:=minf(limit,sqrt(2.0*14.0*offset.length()))
 f.velocity=f.velocity.move_toward(offset.normalized()*speed, (55 if cruise else 16)*dt)
 var step:Vector3=(f.velocity*dt).limit_length(offset.length())
 if f.hits_structure(f.location,f.location+step) or f.hits_island(f.location+step):
  stop(f,"Approach obstructed · holding position");return
 f.location+=step;f.throttle=clampf(speed/limit,0,1)
 if Vector2(offset.x,offset.z).length()>1:
  f.attitude=f.attitude.slerp(Basis.looking_at(offset.normalized()),minf(1,dt*1.7)).orthonormalized()
