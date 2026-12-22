# SPDX-License-Identifier: GPL-3.0-or-later
extends Skeleton3D
## Requests are in unscaled model units, +Z toward the nose. Planted tips
## live in the parent frame (the moving ship or the local island).
const Chain=preload("companion_chain.gd")
const Sleeve=preload("companion_sleeve.gd")
const COUNT:=Sleeve.ARMS
const JOINTS:=Sleeve.JOINTS
const DIA:=0.
const FOOT:=[Vector3(.765,0.,1.063),Vector3(1.086,0.,-1.193)]
const PERCH:=[Vector3(.88,0.,.763),Vector3(1.034,0.,-.593)]
enum {FREE, NEST, BRIDGE}
var deck:=FREE
var feelers:=preload("companion_clearance.gd").new()
var greeting:=0.
var ground:=0.
var slope:=Vector3.UP
var prepare:=0.
var brace:=0.
var happy:=0.
var chains:Array[Chain]=[]
var frame:=Transform3D.IDENTITY
var tips:=PackedVector3Array()
var planted:=PackedVector3Array()
var origins:=PackedVector3Array()
var targets:=PackedVector3Array()
var swings:=PackedFloat32Array()
var gestures:=PackedFloat32Array()
var contact:=Vector3.ZERO
var contact_weight:=0.
var chosen:=-1
var pointing:=false
var audience:=.0
var task_points:=PackedVector3Array()
var task_axes:=PackedVector3Array()
var tasks:=PackedFloat32Array()
var step_side:=0
var step_time:=0.
var period:=.205
var on_deck:=false
var presses:=0
var started:=false
var moving:=0.
var balance:=Vector3.ZERO
var gait:=0.
var velocity:=Vector3.ZERO
var wind:=Vector3.ZERO
var inertia:=Vector3.ZERO
var yaw_rate:=0.
var landing:=0.
var previous_lift:=0.
var stride:=Vector3.ZERO

func build(seal:Material):
 Sleeve.build(self,seal)
 for i in COUNT:
  chains.append(Chain.new())
  tips.append(Vector3.ZERO);planted.append(Vector3.ZERO)
  origins.append(Vector3.ZERO);targets.append(Vector3.ZERO)
  swings.append(1.);gestures.append(0.)
  task_points.append(Vector3.ZERO);task_axes.append(Vector3.DOWN);tasks.append(0.)

func side(a:int)->Vector3:
 return Vector3(1. if a%2 else -1.,1.,1.)

func plane(p:Vector3)->float:
 return ground-(slope.x*p.x+slope.z*p.z)/maxf(.7,slope.y)

func stance(a:int)->Vector3:
 var p:Vector3=(FOOT if deck==FREE else PERCH)[a>>1]*side(a)
 if deck==NEST and a>=2:p=Vector3(1.286*side(a).x,0.,-.212)
 p.y=plane(p)
 return p

func reset_basis(where:Transform3D):
 frame=where
 for a in COUNT:
  var point:=where*stance(a)
  planted[a]=point;origins[a]=point;targets[a]=point;swings[a]=1.
  gestures[a]=0.;chains[a].across=Vector3.ZERO
  chains[a].lag=point;chains[a].speed=Vector3.ZERO
  chains[a].last_task=false;chains[a].release=0.
 feelers.clear()
 velocity=Vector3.ZERO;wind=Vector3.ZERO;inertia=Vector3.ZERO
 balance=Vector3.ZERO;stride=Vector3.ZERO
 moving=0.;yaw_rate=0.;step_time=0.;landing=0.
 chosen=-1;started=true

func _motion(dt:float,where:Transform3D,lift:float):
 var gap:=where.origin-frame.origin
 if not started or gap.length_squared()>3.61:
  reset_basis(where)
  previous_lift=lift;gap=Vector3.ZERO
 var relative:=where.basis.transposed()
 var v:=(gap/dt).limit_length(31.)
 var yaw:=(frame.basis.transposed()*where.basis).get_euler().y/dt
 # Two response times. Sustained flight trails the limbs, braking lets
 # them coast ahead and banking spreads the outboard pair.
 velocity=velocity.lerp(v,1.-exp(-dt*16.))
 wind=wind.lerp(velocity,1.-exp(-dt*4.9))
 inertia=relative*(wind-velocity).limit_length(8.4)
 stride=relative*velocity;stride.y=0.
 stride=stride.limit_length(3.86)
 yaw_rate=lerpf(yaw_rate,clampf(yaw,-5.4,5.4),1.-exp(-dt*9.))
 moving=lerpf(moving,clampf((stride.length()+absf(yaw_rate))*.65,0.,1.),1.-exp(-10.*dt))
 frame=where

func _feet(dt:float,lift:float):
 step_time-=dt
 var spread:=.0
 var candidate:=-1
 var active:=0
 var descending:=lift<previous_lift
 if previous_lift>.02 and lift<=.02:
  landing=1.
 elif lift>.35:landing=0.
 previous_lift=lift
 landing=move_toward(landing,0.,dt*3.63)
 for i in COUNT:
  var standard:=frame*stance(i)
  if lift>.3 or deck!=FREE or tasks[i]>.0 or gestures[i]>.05:
   swings[i]=1.;planted[i]=standard
  elif swings[i]<1.:
   active+=1
   var w:=minf(1.,swings[i]+dt/period)
   swings[i]=w
   var raise_by:=sin(PI*w)*lerpf(.167,.334,moving)
   planted[i]=origins[i].lerp(targets[i],smoothstep(.0,1.,w))+Vector3.UP*raise_by
   if w>=1.:planted[i]=targets[i];presses+=1
  elif descending and lift>.065:planted[i]=standard
  else:
   var miss:=standard.distance_to(planted[i])
   if miss>spread:
    spread=miss;candidate=i
 if deck==FREE and lift<.048 and active==0 and step_time<=0. and candidate>=0 and spread>.144:
  step_side=((candidate>>1)+candidate)%2
  period=clampf(.237-.021*stride.length()-.017*absf(yaw_rate),.132,.228)
  for a in COUNT:
   if ((a>>1)+a)%2!=step_side or gestures[a]>.05 or tasks[a]>.0:continue
   if moving<.43 and a!=candidate:continue
   var goal:=stance(a).rotated(Vector3.UP,clampf(period*yaw_rate,-.45,.45))
   goal+=stride*period
   goal.y=plane(goal)
   origins[a]=planted[a];targets[a]=frame*goal
   swings[a]=0.
  step_time=period
 on_deck=lift<.06
 var walking:=moving*(1.-lift)
 gait=sin(clampf(step_time/period,0.,1.)*PI)*walking
 var shift:=Vector3(.065*gait*(-1. if step_side else 1.),.062*gait-.119*sin(landing*PI),0.)
 if lift>.02:
  shift+=Vector3(inertia.x*.011,clampf(inertia.y*.012,-.083,.063),inertia.z*.009)*lift
 balance=balance.lerp(shift,1.-exp(-20.*dt))

func grasp(i:int,where:Vector3,axis:Vector3,amount:float):
 task_points[i]=where;task_axes[i]=axis.normalized();tasks[i]=amount

func _point(head:Transform3D,roots:PackedVector3Array):
 if contact_weight<=.0:
  chosen=-1
  return
 if chosen>=0 and tasks[chosen]>0.:chosen=-1
 if chosen>=0:return
 var best:=INF
 for i in COUNT:
  if tasks[i]>.0 or swings[i]<1.:continue
  var at:=head*roots[i]
  # Prefer the side of the actual target. Never swap mid-gesture.
  var cost:=at.distance_squared_to(contact)
  if pointing:
   # For a target directly ahead, show it with the arm the captain
   # can see. Leave lateral targets to the nearest socket.
   var ahead:=absf((contact-head.origin).normalized().x)
   cost-=side(i).x*audience*(1.-smoothstep(.09,.292,ahead))*contact.length()*.42
  if cost<best:best=cost;chosen=i

func _glide(i:int,t:float,head:Transform3D)->Vector3:
 var h:=side(i).x
 var fore:=i<2
 var phase:=t*(1.22+.103*i)+i*1.658
 var local:=frame.basis.transposed()*wind
 var flow:=Vector3(local.x,0.,local.z).limit_length(12.)/12.
 var bank:=clampf(yaw_rate*.17,-.65,.65)
 var reach_out:=sin(t*1.46+i*2.2)
 var up:=clampf(-local.y*.054+inertia.y*.058,-.466,.463)
 var attentive:=head.basis.get_euler().y
 # Neutral hover, hands gently open. The rear pair trims the roll, the
 # front pair reaches into the direction of interest or toward the floor.
 var free:Vector3
 if fore:
  free=Vector3(h*(1.181+.269*sin(phase))+.285*attentive,
   -1.596+.218*cos(phase*.82)+.21*reach_out+.094*h*bank,.842+.285*sin(phase*.91))
  free-=flow*.83
  free.z-=absf(bank)*.19
  free.x-=bank*.371
 else:
  free=Vector3(h*(1.954+.148*cos(phase))+.265*bank,
   -.715+.294*sin(phase*.93)-.136*reach_out-.39*h*bank,-.922+.303*cos(phase*.815))
  free-=flow*.825
  free.x+=bank*.42
 free.x=h*maxf(.41,absf(free.x))
 free.y+=up+.256*flow.length()
 free+=inertia*Vector3(.089,.025,.076)
 free.x=h*maxf(.38,h*free.x)
 if prepare>0.:
  free=free.lerp(stance(i)-Vector3.UP*(ground+1.88),prepare*(.756 if fore else .558))
 return head.origin+free

func _arm(i:int,dt:float,t:float,inverse:Transform3D,lift:float,head:Transform3D,root:Vector3,neck:Vector3,rest:float):
 var h:=side(i).x
 var fore:=i<2
 var air:=smoothstep(.095 if fore else .012,.96 if fore else .815,lift)
 var chain:=chains[i]
 var foot:=inverse*planted[i]
 var v:=sin(swings[i]*PI)
 var grip:=(1.-air)*(1.-v)
 var end:=foot
 var bend:=Vector3(.418*h,.247,.211) if fore else Vector3(.376*h,.266,-.365)
 bend+=Vector3(.072*v*h,.15*v,-.08*v)
 var direct:=-slope
 if v>.0:
  direct=direct.lerp((foot-root).normalized(),.3*v)
 if air>0.:
  var palm:=_glide(i,t,head)
  palm=inverse*chain.follow(frame*palm,dt,17.2+1.8*i)
  var drift:=palm-root
  var flow:Vector3
  if fore:
   flow=Vector3(.286*h,-.217,.153)
   var relaxed:=Vector3(h*(.273+.52*sin(t*1.41+i*3.)), -.858+.36*cos(t*1.31+i*2.),.538+.167*sin(t*1.662))
   direct=direct.lerp(relaxed.lerp(drift.normalized(),.277),air)
  else:
   flow=Vector3(.111*h,.337,-.267)
   direct=direct.lerp(Vector3(h*(.57+.256*cos(t*1.8+i)), -.663+.382*sin(t*1.5+i),-.349).lerp(drift.normalized(),.44),air)
  end=foot.lerp(palm,air)
  bend=bend.lerp(flow,air)
 else:
  chain.lag=planted[i];chain.speed=velocity
 if rest>.01:
  bend=bend.lerp(Vector3(.42*h,.033,.147 if fore else -.033),rest)
 if deck==BRIDGE:
  bend.x+=h*.05*brace
  bend.y-=brace*.097
 # At rest a hand can wave, press a key, hold an object or indicate a
 # distant object. The other limbs retain their own contacts.
 var gest:=0.
 var target:=Vector3.ZERO
 var orient:=Vector3.ZERO
 if tasks[i]>.0:
  gest=tasks[i];target=task_points[i];orient=task_axes[i]
 elif i==chosen:
  gest=smoothstep(0.,1.,contact_weight);target=contact
  orient=(target-root).normalized()
  if pointing:
   # Leave the target in the world. Only indicate its bearing, with
   # the end cap pointing the rest of the way. Do not operate a device.
   var aim:=target
   target=root+(aim-root).limit_length(1.92)
   target.x=h*maxf(1.11,h*target.x)
   if fore:target.z=maxf(.22,target.z)
   else:target.z=minf(-.31,target.z)
   target.y=clampf(target.y, maxf(ground+.25,root.y-.774),root.y+.824)
   orient=(aim-target).normalized()
   if orient.is_zero_approx():orient=(target-root).normalized()
   target=root+(target-root).limit_length(1.98)
 elif happy>.002 and fore:
  gest=happy*(1. if i==0 else .22)
  target=head.origin+Vector3(h*1.029, -.161+.088*h*sin(t*11.),1.064)
  orient=Vector3(-h*.62,.12,.81)
 elif greeting>.0 and i==0:
  gest=greeting
  target=head.origin+Vector3(-1.33+.192*sin(13.*t),.217+.059*sin(11.*t),.776)
  orient=Vector3(.56*cos(13.*t),.74,.57)
 if tasks[i]>.0:
  chain.last_task=true;chain.release=0.
 elif chain.last_task:
  chain.last_task=false
  if gestures[i]>.095:
   chain.release=1.;chain.from=tips[i];chain.from_axis=chain.axis

 gestures[i]=gest
 if gest>.0:
  var swing:=sin(gest*PI)
  end=end.lerp(target,gest)+Vector3(h*.084,.235,.035)*swing
  bend=bend.lerp(Vector3(.493*h,.034 if target.y<root.y else -.244,.056 if fore else -.264),gest)
  direct=direct.lerp(orient,gest)
  grip=lerpf(grip,1.,gest)
 if chain.release>0.:
  chain.release=maxf(.0,chain.release-dt*3.78)
  var ease:=smoothstep(.0,1.,chain.release)
  end=end.lerp(chain.from,ease)+Vector3.UP*(.093*sin(PI*ease))
  direct=direct.lerp(chain.from_axis,ease)
 end.y=maxf(plane(end),end.y)
 chain.wall=Plane()
 if feelers.probe and deck==FREE and (lift>.04 or gest>.01):
  var wall:=feelers.barrier(i,root,end,bend,i==chosen or chain.release>0.)
  if wall.normal!=Vector3.ZERO:
   chain.wall=wall
   end+=wall.normal*maxf(.0,.142-wall.distance_to(end))
   bend+=wall.normal*maxf(.0,.219-wall.distance_to((root+end)*.5+bend))
 var flight_limit:=lerpf(2.065,Chain.REACH,gest)
 if air<1.:flight_limit=lerpf(Chain.REACH,flight_limit,air)
 end=root+(end-root).limit_length(flight_limit)
 tips[i]=end
 var facing:=Vector3(-h*.67,-.18,.769) if fore else Vector3(-h*.37,-.18,.953)
 chain.fit(root,neck,end,direct.normalized(),bend,minf(ground,plane(end)),grip)
 chain.pose(self,i,facing)

func update(dt:float,t:float,where:Transform3D,lift:float,head:Transform3D,shape,rest:float):
 dt=clampf(dt,.001,.12)
 _motion(dt,where,lift)
 _point(head,shape.roots)
 _feet(dt,lift)
 if feelers.probe and deck==FREE:feelers.begin(self)
 var inverse:=where.affine_inverse()
 for i in COUNT:
  _arm(i,dt,t,inverse,lift,head,head*shape.roots[i],head.basis*shape.normals[i],rest)
 tasks.fill(.0)
