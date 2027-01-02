# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
signal clamped()
## One local pad and one independent freight cradle per existing port.
## This is the captain's approach controller. The regional service continues
## to own traffic; an actual obstructing track overrides a past clearance.
const L=preload("game_language.gd")
const METHODS:=["manual","assisted","auto"]
const NAMES:=["Manual","Assisted","Automatic"]
enum {FREE, BRAKE, RISE, CROSS, DESCEND, CAPTURE}
var method:=""
var stage:=FREE
var site:=-1
var issued:=-1
var waiting:=-1
var hold:=""
var steering:=0.
var lock_time:=0.
var goal:=Vector3.ZERO
# Keep the integrator near zero. At the furthest ports the rounded global
# position can otherwise absorb every last centimetre of the locking stroke.
var offset:=Vector3.ZERO
var braking:=30.
var normal:=Basis.IDENTITY
var height:=0.
var supports:Array[Vector3]=[]
var lights:=preload("landing_lights.gd").new()
var radio:Control
var cargo:=preload("cargo_beacon.gd").new()
var traffic:=preload("approach_traffic.gd").new()

static func t(source:String)->String:return L.t(source,"landing")

func reset()->void:
 stage=FREE;method="";site=-1;issued=-1;waiting=-1;hold=""
 lock_time=0.;steering=0.
 lights.off()
 traffic.clear()
 if radio:radio.reset()

func call_port(f,index:int,event:String)->void:
 if radio:radio.call_port(f,index,event)

func busy(f,pad:Vector3)->bool:
 return traffic.occupied(f,pad)

func request(f,index:int)->bool:
 var a=f.avionics
 if index<0 or index>=f.BERTHS.size() or a.target!=f.Regions.BERTH_CONTACT[index] or a.CATALOG[a.target].kind!="station":return false
 var reason:String=a.blocker("hail")
 if reason!="":a.say(t(reason));return false
 f.destination=index
 if busy(f,f.landing_point(index)):
  a.permit=-1;issued=-1;waiting=index
  a.say(t("Pad occupied. Hold clear and call again."))
  call_port(f,index,"busy")
  return false
 # Reserve only the real pad at this port. The existing permit is the
 # authoritative id used by comms, flight lessons, the plotter and the HUD.
 issued=index;waiting=-1;a.permit=a.target
 a.say(f.NAMES[index]+" · "+t("Pad 01 cleared. Confirm approach."))
 call_port(f,index,"clear")
 return true

func offer(f)->bool:
 var a=f.avionics
 if f.mode!=f.Mode.FLYING or f.remote_helm or f.autopilot.active() or f.autopilot.mark_sector>=0:return false
 if a.transit>0 or a.charge>0 or a.route>=0 or a.raid.pulling or a.incoming>0:return false
 if not f.guiding_to_pad() or not f.in_approach(f.destination):return false
 return a.CATALOG[a.target].kind!="station" or a.permit==a.target

func monitor(f)->void:
 var a=f.avionics
 if waiting>=0 and (waiting!=f.destination or f.location.distance_to(f.landing_point(waiting))>a.HAIL_RANGE+25.):
  waiting=-1
 if issued>=0 and (issued!=f.destination or a.permit!=f.Regions.BERTH_CONTACT[issued] or f.location.distance_to(f.landing_point(issued))>a.HAIL_RANGE+25.):
  if a.permit==f.Regions.BERTH_CONTACT[issued]:a.permit=-1
  issued=-1
 if f.mode in [f.Mode.FLYING,f.Mode.LANDING] and f.guiding_to_pad():
  var pad:Vector3=f.landing_point(f.destination)
  var station:bool=a.CATALOG[a.target].kind=="station"
  var assigned:bool=not station or a.permit==a.target
  if waiting==f.destination and not busy(f,pad):
   waiting=-1
   a.say(t("Pad free. Call for clearance." if station else "Pad clear. Confirm approach."))
   call_port(f,f.destination,"free")
  if (assigned or waiting==f.destination) and f.location.distance_squared_to(pad)<360.*360.:
   lights.show_pad(f,pad,f.dock_basis(f.destination),station,traffic.waiting or busy(f,pad))
   return
 lights.off()

func _route(f)->bool:
 # Use the existing terrain clearance survey to find one safe height.
 # The ship now flies the swept segments with thrust and braking.
 var flat:float=(f.location-goal).slide(Vector3.UP).length()
 height=maxf(f.location.y,goal.y+minf(flat,12.))
 for obstacle:AABB in f.obstacles_by_berth[site]:
  var y:=obstacle.get_center().y
  if obstacle.intersects_segment(Vector3(f.location.x,y,f.location.z),Vector3(goal.x,y,goal.z))!=null:
   height=maxf(height,obstacle.end.y+2.)
 var count:=maxi(1,ceili(flat/2.))
 for i in count+1:
  var sample:Vector3=f.location.lerp(goal,float(i)/count)
  sample.y=height-2.
  while f.hits_island(sample):
   if height>goal.y+180.:return false
   height+=4.;sample.y+=4.
 if f.hits_structure(f.location,Vector3(f.location.x,height,f.location.z)):return false
 stage=RISE if height>f.location.y+.1 else CROSS
 if flat<.22 and f.location.y>goal.y-.1:stage=DESCEND
 return true

func _braking_force(f)->float:
 # Check the stopping distance before the first course correction. If the
 # projected drift clips a caldera wall, use the stronger gravity brake.
 for force in [30.,52.,88.]:
  var stop:Vector3=f.location+f.velocity*f.velocity.length()/(2.*force)
  if f.hits_structure(f.location,stop):continue
  # A stop beneath the freight cradle would leave no way to climb.
  if f.hits_structure(stop,stop+Vector3.UP*88.):continue
  var clear:=true
  for i in 8:
   if f.hits_island(f.location.lerp(stop,(i+1)/8.)):clear=false;break
  if clear:return force
 return 110.

func begin(f,choice:String)->bool:
 var a=f.avionics
 if not choice in METHODS or f.mode!=f.Mode.FLYING or f.remote_helm or f.autopilot.active() or a.raid.pulling:return false
 if a.airlock_busy or a.plant.deployed or not a.enabled[0]:
  a.say(t("Recover the spacewalker first" if a.airlock_busy else "Recover the fighter first" if a.plant.deployed else "Power thrusters in Engineering"))
  return false
 var instruction:String=f.clearance(choice!="manual")
 if instruction!="":
  if instruction=="Approach the pad" and choice=="manual":instruction="Manual approach within 8 m and 9 m height"
  a.say(t(instruction));return false
 site=f.destination;goal=f.landing_point(site);normal=f.dock_basis(site);offset=f.location-goal
 if busy(f,goal):
  a.permit=-1;issued=-1;waiting=site;site=-1
  call_port(f,waiting,"busy")
  a.say(t("Pad occupied. Hold clear and call again."));return false
 if choice!="manual" and not _route(f):
  stage=FREE;site=-1;a.say(t("Obstructed approach · move clear"));return false
 if choice=="manual":stage=DESCEND
 elif f.velocity.length()>.45:
  stage=BRAKE;braking=_braking_force(f)
 method=choice;steering=0.;lock_time=0.;hold=""
 supports=lights.feet(f)
 f.assisted_approach=method!="manual"
 if f.assisted_approach:
  a.cruise=false;a.boost=0.;a.deployed=false;f.throttle=0.
 f.mode=f.Mode.LANDING;f.transition=0.
 if f is Node and f.get("deeds"):f.deeds.approach(f)
 a.say(t(NAMES[METHODS.find(choice)])+" · "+status(f))
 return true

func cancel(f,reason:="Landing cancelled")->void:
 # Disengagement does not change the selected course or the ship's physical
 # position, velocity or attitude. Resume with the ordinary pilot controls.
 if reason=="Landing cancelled":call_port(f,site,"cancel")
 traffic.clear()
 stage=FREE;site=-1;method="";hold=""
 f.mode=f.Mode.FLYING;f.transition=0.
 f.avionics.say(t(reason))

func _contact_error(f)->String:
 if f.attitude.y.dot(normal.y)<.998:return "Level the ship"
 if f.attitude.z.dot(normal.z)<.995:return "Align the nose"
 if absf(f.velocity.y)>1.8 or f.velocity.slide(Vector3.UP).length()>.65:return "Brake before contact"
 # All four active gravity emitters must land on their own shoes. The
 # longer Bison and the saucer have separate mounting footprints.
 for foot in supports:
  var d:Vector3=offset.slide(Vector3.UP)+f.attitude*foot-normal*foot
  if d.slide(Vector3.UP).length()>.52 or absf(d.y)>.23:return "Centre over the pad"
 return ""

func status(f)->String:
 if traffic.waiting:return t("Holding for traffic")
 if hold:return t(hold)
 match stage:
  BRAKE:return t("Braking")
  RISE:return t("Climbing clear")
  CROSS:return t("Aligning")
  CAPTURE:return L.t("Touchdown. Wait for the clamps.","school-flight")
  DESCEND:
   if method=="manual":
    var error:=_contact_error(f)
    if error!="":return t(error)
    return t("Descend gently")
   return t("Descending")
 return ""

func _steer(f,target:Vector3,dt:float,clamping:bool)->void:
 var gap:Vector3=target-offset
 var distance:=gap.length()
 var acceleration:=32. if method=="auto" else 26.
 var cruise:=26. if method=="auto" else 23.
 if stage==DESCEND and distance<4.:cruise=minf(cruise,1.35+distance*2.)
 if clamping:cruise=.75
 var speed:=minf(cruise,minf(sqrt(1.58*acceleration*distance),distance*(8. if clamping else 5.)))
 var drive:=gap.normalized()*speed
 f.velocity=f.velocity.move_toward(drive,acceleration*dt)
 f.stick=f.stick.move_toward(Vector2.ZERO,dt*5)
 f.turn_rate=f.turn_rate.move_toward(Vector3.ZERO,dt*3.5)
 var initial:Quaternion=f.attitude.get_rotation_quaternion()
 var end:=normal.get_rotation_quaternion()
 var angle:=initial.angle_to(end)
 if angle>.0001:
  f.attitude=Basis(initial.slerp(end,minf(1.,1.65*dt/angle)).normalized())
 else:f.attitude=normal

func _advance(f,dt:float,axes:Vector2,roll:float,power:float,strafe:Vector2,brake:bool)->void:
 var clamping:=stage==CAPTURE
 var active:=brake or axes.length_squared()>.0025 or strafe.length_squared()>.0025 or absf(roll)+absf(power)>.05 or absf(f.throttle)>.025
 if not clamping and active and method=="auto":
  cancel(f);return
 if not clamping and method!="manual" and not active and traffic.yield_to_traffic(self,f,dt):return
 if not clamping and (method=="manual" or active):
  traffic.clear()
  f.manual_drive(dt,axes,roll,power,strafe,brake)
  # Precision commands remain fully pilot-directed. The governor bounds
  # descent speed on the last metres without dragging the ship sideways.
  var cap:=1.6 if offset.length()<10. else 8.
  if f.velocity.length()>cap:f.velocity=f.velocity.move_toward(f.velocity.limit_length(cap),dt*24.)
  if method=="assisted":
   steering=.2
   if axes.is_zero_approx() and is_zero_approx(roll):f.level_ship(dt)
 elif stage==BRAKE:
  f.velocity=f.velocity.move_toward(Vector3.ZERO,dt*braking)
  if f.velocity.is_zero_approx() and not _route(f):cancel(f,"Obstructed approach · move clear");return
 elif steering>0.:
  steering=maxf(0.,steering-dt);f.velocity=f.velocity.move_toward(Vector3.ZERO,dt*18.)
  if steering==0. and not _route(f):cancel(f,"Obstructed approach · move clear");return
 else:
  var aim:=Vector3.ZERO
  if stage==RISE:
   aim=Vector3(offset.x,height-goal.y,offset.z)
   if offset.y>=aim.y-.1:stage=CROSS
  elif stage==CROSS:
   aim.y=height-goal.y
   if (offset-aim).length()<.18 and f.velocity.length()<1.:stage=DESCEND
  elif stage==DESCEND and f.attitude.z.dot(normal.z)<.995:
   aim.y=maxf(offset.y,.65)
  _steer(f,aim,dt,clamping)
 var next:Vector3=offset+f.velocity*dt
 if f.hits_island(goal+next) or f.hits_structure(f.location,goal+next):
  f.velocity=Vector3.ZERO;f.throttle=0.
  cancel(f,"Obstructed approach · move clear");return
 if next.slide(Vector3.UP).length()>f.ASSIST_WINDOW.x+2. or next.y>184.:
  cancel(f,"Left the approach area");return
 if not clamping and next.y<=.13 and stage==DESCEND:
  hold=_contact_error(f)
  if hold!="":
   next.y=maxf(next.y,minf(offset.y,.13))
   f.velocity.y=maxf(0.,f.velocity.y)
  elif next.y<=.055 and next.y>=-.055:
   stage=CAPTURE;f.throttle=0.;lock_time=0.
   if f is Node and f.get("deeds"):f.deeds.contact(f)
 else:hold=""
 offset=next;f.location=goal+offset
 f.transition=1.-clampf(offset.length()/9.,0.,1.)
 if clamping:
  lock_time+=dt
  if lock_time>=.26 and offset.length()<.012 and f.velocity.length()<.10:
   clamped.emit()
   f.reset(site)
   f.avionics.itinerary.docked(f.avionics,f.Regions.BERTH_CONTACT[f.berth])
   call_port(f,f.berth,"moor")

func tick(f,dt:float,axes:Vector2,roll:float,power:float,strafe:Vector2,brake:bool)->void:
 var a=f.avionics
 if site!=f.destination or site<0 or a.target!=f.Regions.BERTH_CONTACT[site] or a.deployed or not a.enabled[0] or a.airlock_busy or a.plant.deployed:
  cancel(f,"Approach interrupted. Check the ship.");return
 if a.CATALOG[a.target].kind=="station" and a.permit!=a.target:
  cancel(f,"Request docking clearance");return
 if busy(f,goal):
  a.permit=-1;issued=-1;waiting=site
  call_port(f,site,"busy")
  cancel(f,"Pad occupied. Hold clear and call again.");return
 var count:=maxi(1,ceili(dt*45.))
 for i in count:
  if f.mode!=f.Mode.LANDING:break
  _advance(f,dt/count,axes,roll,power,strafe,brake)
