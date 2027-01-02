# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One draw per sustained cruise leg. Only the room host owns the resulting ship.
const R=preload("egregore_regions.gd")
const Wire=preload("res://addons/avatar/world_session.gd")
const WARN:=1.8
const HOLD:=.65
const DURATION:=13.
var rng:=RandomNumberGenerator.new()
var distance:=0.
var trigger:=INF
var idle:=0.
var leg:=-1
var grace:=0.
var pulling:=false
var clock:=0.
var grip:=0.
var brake_time:=0.
var cooldown:=0.
var course:=Basis.IDENTITY
var phase:=0.
var previous:=-1
var resume_id:=-1
var resume_mark:=false
var region:=-1
var anchor:=Vector3.ZERO
var heading:=Basis.IDENTITY
var age:=0.
var hull:=100.
var pending:=0.
var dead:=false
var abandoned:=0.
var volley:=0.
var source:=Vector3.ZERO
var endpoint:=Vector3.ZERO
var aim:=Vector3.INF
var sweep:=-1

func active(a)->bool:return region==a.sector

# Called only on a local disabling hit, before the encounter is closed.
# A commissioned target pays on return. An unrelated ambush still counts
# as self-defence and can draw only the port's small existing stipend.
func defence_fee(a)->int:
 if a.disabled_time>0. or a.npc_shield>0. or a.hostile_id<0:return 0
 if active(a):
  if hull>0. or dead:return 0
 elif a.hostile_id!=R.JACKAL:return 0
 elif a.f and a.f.get("deeds") and a.f.deeds.watch.covers_jackal():return 0
 return a.world.pay_local(R.GATE_CONTACT[a.sector],a.world.PATROL_FEE)

func risk(a)->float:
 if a.sector==1 or a.sector>=R.legacy_regions.size() or a.world.pirate_quiet_until>a.world.now:return 0.
 var lot:String=a.world.manifest()
 var premium:=0. if lot=="" else clampf(a.world.jobs[lot].goods_value/1200.,.03,.14)
 return (.06 if a.sector==0 else (.32 if a.sector==2 else .14))+premium

func block()->String:
 if pulling:return "Escape the tether or hold brake"
 return "Drive cooling  ·  %d s"%ceili(cooldown) if cooldown>0. else ""

func seated(f)->bool:
 var home=f.get_parent()
 return home!=null and "walker" in home and is_instance_valid(home.walker) and home.walker.seated

func monitor(a,dt:float)->void:
 var f=a.f
 cooldown=maxf(0.,cooldown-dt);grace=maxf(0.,grace-dt)
 if pending>0.:
  pending=maxf(0.,pending-dt)
  if active(a):target(a)
  elif pending==0.:a.say("Signal lost  ·  No pursuit")
 if pulling:return
 if not a.cruise or f.mode!=f.Mode.FLYING or f.velocity.length()<80.:
  idle+=dt
  if idle>=6. or f.mode!=f.Mode.FLYING:leg=-1
  return
 idle=0.
 if leg!=a.sector:
  leg=a.sector;distance=0.
  trigger=rng.randf_range(1700.,4300.) if rng.randf()<risk(a) else INF
 if trigger==INF:return
 distance+=f.velocity.length()*dt
 if distance<trigger or grace>0. or active(a) or a.disabled_time>0. or not seated(f):return
 var home=f.get_parent()
 if home.training.lesson!="" or home.instruments.page!="" or a.charge>0. or a.fuel<3. or a.incoming>0.:return
 if a.world.pirate_quiet_until>a.world.now or f.velocity.normalized().dot(-f.attitude.z)<.86:return
 if f.autopilot.active() and f.autopilot.endpoint(f).distance_to(f.location)<1250.:return
 if a.sector==2 and a.range_to(R.JACKAL)<900.:return
 # Reserve the deceleration corridor, including the combat pocket.
 for i in 7:
  var p:Vector3=f.location-f.attitude.z*i*110.
  if p.distance_to(R.ORIGINS[leg])>R.FLIGHT_RADIUS-550. or f.hits_island(p) or f.hits_structure(f.location,p):return
  for site in R.BERTH_CONTACT:
   if R.CONTACTS[site].sector==leg and p.distance_to(a.position_of(site))<480.:return
 begin(a)

func begin(a):
 var f=a.f
 resume_id=f.autopilot.destination;resume_mark=f.autopilot.guiding
 f.autopilot.stop(f,"",false)
 trigger=INF;grace=115.;pulling=true;clock=0.;brake_time=0.;grip=0.
 course=f.attitude;phase=rng.randf()*TAU
 a.cruise=true;f.throttle=1.
 a.say("Pirate interdiction  ·  Follow the escape vector")

func vector()->Vector3:
 var t:=maxf(0.,clock-WARN)
 var angle:=phase+.65*t+.38*sin(t*1.15)
 return course*Vector3(.285*cos(angle),.22*sin(angle*1.0+.37*sin(t)),-1.).normalized()

func guide(a,dt:float,brake:bool):
 var f=a.f
 if not a.cruise or f.mode!=f.Mode.FLYING:
  pulling=false;return
 if not seated(f):
  drop(a,true);return
 clock+=dt
 brake_time=brake_time+dt if brake else 0.
 if brake_time>=HOLD:drop(a,true);return
 var speed:=lerpf(155.,18.,smoothstep(0.,2.4,clock))
 f.velocity=-course.z*speed
 var p:Vector3=f.location+f.velocity*dt
 if f.hits_island(p) or f.hits_structure(f.location,p):
  pulling=false;a.cruise=false;f.throttle=0.;f.velocity=Vector3.ZERO;a.say("Terrain safety stop");return
 f.location=p
 if clock<WARN:return
 var error:=vector().angle_to(-f.attitude.z)
 grip+=dt*lerpf(.265,-.145,smoothstep(.08,.19,error))
 if grip>=1. or (clock>=DURATION and grip>0.):
  pulling=false;f.velocity=-f.attitude.z*speed
  if resume_mark:f.autopilot.resume(f)
  elif resume_id>=0:f.autopilot.engage(f,resume_id)
  a.say("Tether broken  ·  Course clear")
 elif grip<=-1. or clock>=DURATION:drop(a,false)

func drop(a,submit:bool):
 if not pulling:return
 pulling=false;cooldown=3. if submit else 12.
 var f=a.f
 a.cruise=false;f.throttle=0.;f.velocity=-f.attitude.z*(8. if submit else 14.)
 f.turn_rate*=.15
 if not submit:a.load_bus(16.)
 if a.sky and a.sky.follower():
  pending=2.;a.sky.call_pursuit()
 elif not active(a):spawn(a,f.location,f.attitude)
 if active(a):target(a)
 a.say("Controlled drop  ·  Drive in 3 s" if submit else "Forced drop  ·  Drive in 12 s")

func target(a):
 pending=0.
 if a.target!=a.hostile_id:
  previous=a.target;a.select(a.hostile_id)

func recover_course(a):
 if a.target==a.hostile_id and previous>=0:a.select(previous)
 previous=-1

func spawn(a,origin:Vector3,frame:Basis):
 region=a.sector;anchor=origin;heading=frame;age=0.;hull=100.;dead=false;abandoned=0.
 volley=0.;sweep=-1;aim=Vector3.INF
 a.npc_shield=100.;a.watch.reset();a.pirate_warning=false

func point(ahead:=0.)->Vector3:
 # Analytic banking passes keep the lead pip and remote pilots in sync.
 var t:=age+(0. if dead else ahead)
 return anchor+heading*Vector3(61.*sin(t*.39),19.*sin(t*.58),-145.*cos(t*.263)+12.*sin(t*.69))

func advance(a,dt:float):
 if region<0:return
 if not active(a):
  a.shield_by_region[region]=100.
  region=-1;previous=-1;return
 if dead:
  volley=0.;aim=Vector3.INF
  if a.disabled_time<=0.:retire(a)
  return
 if a.disabled_time>0.:dead=true;recover_course(a);return
 age+=dt
 volley=maxf(0.,volley-dt)
 # Telegraph on the focused pilot's own timeline. A lateral thrust can dodge all three.
 var me:String=a.sky.pilot() if a.sky else "solo"
 var beat:=floori(age/5.8)
 var moment:=fmod(age,5.8)
 if a.watch.focus!=me or not a.watch.available(a) or a.f.location.distance_to(point())>330.:
  aim=Vector3.INF
 elif moment>=1.8 and moment<2.7 and beat!=sweep:
  if not aim.is_finite():aim=a.f.location
 elif moment>=2.7 and beat!=sweep and aim.is_finite():
  sweep=beat;source=point();endpoint=aim;volley=.88
 if volley<=.18 and sweep==beat and aim.is_finite():
  if aim.distance_to(a.f.location)<8.:a.absorb_hit(7.,a.f.location.direction_to(source))
  aim=Vector3.INF
 if a.sky and a.sky.follower():return
 var gap:float=a.f.location.distance_to(anchor)
 if gap>125. and gap<720. and not a.cruise and a.watch.focus==me and a.watch.available(a):
  var next:=anchor.move_toward(a.f.location,dt*16.)
  if next.distance_to(R.ORIGINS[region])<R.FLIGHT_RADIUS-300. and not a.f.hits_island(next) and not a.f.hits_structure(anchor,next):anchor=next
 if gap>780. or a.f.mode!=a.f.Mode.FLYING:
  abandoned+=dt
  if abandoned>5. and a.watch.focus=="":retire(a)
 else:abandoned=0.

func retire(a):
 if not active(a):return
 recover_course(a)
 if a.lock_id==a.hostile_id:a.lock_id=-1;a.seeker=0.
 if a.target==a.hostile_id:a.select(R.GATE_CONTACT[a.sector])
 a.pirate_warning=false;a.missile_time=0.;a.pulse_time=0.
 region=-1;volley=0.;aim=Vector3.INF;a.npc_shield=100.;a.watch.reset();a.incoming=0.;a.retaliation=0.

func packet(a)->Array:
 if not active(a):return []
 var p:Vector3=anchor-R.ORIGINS[region]
 var q:=heading.get_rotation_quaternion()
 return [p.x,p.y,p.z,q.x,q.y,q.z,q.w,age,hull]

static func valid(row)->bool:
 if not row is Array:return false
 if row.is_empty():return true
 if not Wire.numbers(row,9,86400.):return false
 return Vector3(row[0],row[1],row[2]).length()<=R.FLIGHT_RADIUS and Quaternion(row[3],row[4],row[5],row[6]).is_normalized() and row[7]>=0. and row[8]>=0. and row[8]<=100.

func restore(a,row:Array):
 if row.is_empty():
  retire(a);return
 region=a.sector;anchor=R.ORIGINS[region]+Vector3(row[0],row[1],row[2])
 heading=Basis(Quaternion(row[3],row[4],row[5],row[6]));age=row[7];hull=row[8];dead=hull<=0.
 if dead:recover_course(a)
 elif pending>0.:target(a)
