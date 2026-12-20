# SPDX-License-Identifier: GPL-3.0-or-later
extends Skeleton3D
## Four independent splines share a skinned surface. Transported
## frames per arm, no physics chains, no streamed mesh data on each tick.
const Kit=preload("res://scripts/companion_shell.gd")
const Cast=preload("res://scripts/companion_cast.gd")
const COUNT:=4
const LINKS:=18
const JOINTS:=LINKS+1
const DIA:=.035
const REACH:=2.58
const STANCE:=[Vector3(.49,DIA,1.03),Vector3(1.02,DIA,-1.08)]
# Right side in head units, front arm first. The forward pair turn
# inward below the jaw. The trailing pair open out and sweep down.
const IN_FLIGHT:=[Vector3(.573,-1.177,.795),Vector3(1.906,-1.279,.335)]
const ARC:=[Vector3(.975,-1.034,.59),Vector3(1.37,-.287,-.331)]
const OUTER:=[Vector3(.802,-1.577,.808),Vector3(2.106,-.59,.113)]
const CURVE:=[Vector3(.311,-.166,.099),Vector3(.296,.232,.076)]
const BEND:=[Vector3(-.251,.036,.02),Vector3(.056,-.345,.098)]
const CURL:=[Vector3(-.251,.182,.017),Vector3(-.15,.21,-.025)]
const SEAL:=Color("09121b")
const CERAMIC:=Color("ecd2b0")
const GRAPHITE:=Color("282c35")
const EDGE:=Color("36414d")
const SIDES:=16
var frame:=Transform3D.IDENTITY
var tips:=PackedVector3Array()
var planted:=PackedVector3Array()
var origins:=PackedVector3Array()
var targets:=PackedVector3Array()
var flight:=PackedVector3Array()
var swings:=PackedFloat32Array()
var gestures:=PackedFloat32Array()
var step_side:=0
var step_time:=0.
var on_deck:=false
var presses:=0
var started:=false
var moving:=0.
var balance:=Vector3.ZERO
var segment_points:=PackedVector3Array()
var contact:=Vector3.ZERO
var contact_weight:=0.
var gait:=0.
var flare:=0.

func _radius(k:float)->float:
 return .223-.0049*k-.098*pow(k/LINKS,4.)

func _row(rows:Array,arm:int,k:float,ratio:float,paint:Color):
 var radius:=_radius(k)*ratio
 var joint:=floori(k)
 rows.append([0,0,k*.125,radius,radius,paint,arm*JOINTS+joint,k-joint])

# Each pad is a turned ivory insulator and a recessed conductive centre,
# bound to one segment. All contacts still belong to the single skinned mesh.
func _pad(tube,arm:int,k:int):
 var radius:=_radius(k)
 var handed:=(-1. if arm%2==0 else 1.)
 var normal:=Vector3(.856,.518*handed,0.) if arm<2 else Vector3(.74,.673*handed,0.)
 var joint:=arm*JOINTS+k
 var rows:=[]
 for step in [[.8,.54,SEAL],[.996,.58,Kit.BRASS],[1.087,.567,CERAMIC],
     [1.155,.486,CERAMIC],[1.156,.318,CERAMIC],[1.106,.236,Kit.LIGHT],
     [1.036,.209,Kit.JOINT],[1.035,0.,SEAL]]:
  var pt:Vector3=normal*radius*step[0]
  var r:float=radius*step[1]*(.659 if k<12 else .795)
  rows.append([pt.x,pt.y,.125*k,r,r,step[2],joint])
 tube.loft(rows,CERAMIC,14,normal,joint)

func _sleeve(tube,arm:int):
 var rows:=[]
 _row(rows,arm,0.,.95,SEAL)
 _row(rows,arm,.18,1.,Kit.INK)
 for j in range(1,LINKS):
  var k:=float(j)
  if j==6 or (arm<2 and j==2):
   _row(rows,arm,k-.382,.991,SEAL)
   _row(rows,arm,k-.342,1.002,Kit.BRASS)
   _row(rows,arm,k-.281,1.029,Kit.LIGHT)
   _row(rows,arm,k,1.029,Kit.BRASS)
   _row(rows,arm,k+.25,1.031,Kit.BRASS)
   _row(rows,arm,k+.287,1.002,SEAL)
  else:
   _row(rows,arm,k-.113,1.,GRAPHITE)
   _row(rows,arm,k-.066,.994,EDGE)
   _row(rows,arm,k,.969,SEAL)
   _row(rows,arm,k+.057,.994,GRAPHITE)
  _row(rows,arm,k+.358,1.,GRAPHITE)
 _row(rows,arm,17.8,.984,Kit.INK)
 _row(rows,arm,18.,.93,Kit.BRASS)
 var last:=(arm+1)*JOINTS-1
 rows.append([0,0,LINKS*.125+.033,.021,.021,Kit.BRASS,last])
 rows.append([0,0,LINKS*.125+.047,.011,.011,Kit.LIGHT,last])
 rows.append([0,0,LINKS*.125+.052,.001,.001,Kit.LIGHT,last])
 tube.loft(rows,Kit.INK,SIDES,Vector3.BACK,arm*JOINTS)
 for j in range(8,17):_pad(tube,arm,j)

func build(seal:Material):
 var tube:=Cast.new()
 var binding:=Skin.new()
 for a in COUNT:
  for j in JOINTS:
   var bone:=a*JOINTS+j
   add_bone("coil_%d_%d"%[a,j])
   binding.add_bind(bone,Transform3D.IDENTITY)
  _sleeve(tube,a)
  tips.append(Vector3.ZERO);planted.append(Vector3.ZERO);origins.append(Vector3.ZERO)
  targets.append(Vector3.ZERO);flight.append(Vector3.ZERO);swings.append(1.);gestures.append(0.)
 var finish:=seal.duplicate() as StandardMaterial3D
 finish.metallic=.305
 finish.roughness=.395
 var cloth:=tube.draw_on(self,"FourReach",finish)
 cloth.skin=binding;cloth.skeleton=NodePath("..")
 cloth.custom_aabb=AABB(Vector3(-3.,-.45,-3.4),Vector3(6.,4.8,6.4))
 segment_points.resize(JOINTS)

func side(a:int)->Vector3:
 return Vector3(1. if a%2 else -1.,1.,1.)

func stance(a:int)->Vector3:
 var p:Vector3=STANCE[a>>1]*side(a)
 return Vector3(p.x*(1.+.17*flare),DIA,p.z*(1.+.18*flare))

func reset_basis(where:Transform3D):
 frame=where
 for a in COUNT:
  var point:=where*stance(a)
  planted[a]=point;origins[a]=point;targets[a]=point;swings[a]=1.
  flight[a]=where*(Vector3.UP*2.07+IN_FLIGHT[a>>1]*side(a))
 started=true

func _feet(dt:float,basis:Transform3D,levitate:float):
 if not started or basis.origin.distance_squared_to(frame.origin)>3.61:reset_basis(basis)
 var reach:=basis.inverse()*frame
 var stride:Vector3=-reach.origin/maxf(dt,.001)
 stride.y=0.;stride=stride.limit_length(3.8)
 var turn:=reach.basis.get_euler().y
 moving=lerpf(moving,clampf((stride.length()+absf(turn)/maxf(.001,dt))*.68,.0,1.),1.-exp(-10.*dt))
 frame=basis
 step_time-=dt
 var spread:=0.
 var active:=0
 var group:=0
 for i in COUNT:
  if swings[i]<1.:
   active+=1
   swings[i]=minf(1.,swings[i]+dt/.213)
   var w:float=swings[i]
   planted[i]=origins[i].lerp(targets[i],smoothstep(0.,1.,w))+Vector3.UP*(.337*sin(w*PI))
   if w>=1.:planted[i]=targets[i];presses+=1
  elif levitate>.47:
   planted[i]=basis*stance(i)
  else:
   var miss:=planted[i].distance_to(basis*stance(i))
   if miss>spread:spread=miss;group=((i>>1)+i)%2
 if levitate<.11 and active==0 and step_time<=0 and spread>.148:
  step_side=group
  for a in COUNT:
   if ((a>>1)+a)%2!=step_side or gestures[a]>.09:continue
   var goal:=stance(a)
   if absf(turn)>.001:goal=goal.rotated(Vector3.UP,clampf(-.187*turn/maxf(.001,dt),-.28,.28))
   origins[a]=planted[a];targets[a]=basis*(goal+stride*.196)
   swings[a]=0.
  step_time=.226
 on_deck=levitate<.08
 var walking:=moving*(1.-levitate)
 gait=sin(clampf(step_time/.23,0.,1.)*PI)*walking
 var shift:=Vector3(.052*gait*(-1. if step_side else 1.),.078*gait,0.)
 balance=balance.lerp(shift,1.-exp(-20.*dt))

func update(dt:float,t:float,where:Transform3D,lift:float,head:Transform3D,shape,rest:float):
 _feet(dt,where,lift)
 var inverse:=where.affine_inverse()
 for i in COUNT:
  var s:=side(i)
  var pair:=i>>1
  var base:Vector3=head*shape.roots[i]
  var u:Vector3=head.basis*shape.normals[i]
  var weight:=smoothstep(.04+.075*(1-pair),.91+.09*(1-pair),lift)
  var twist:=head.basis.get_euler().y*.56
  var fold:Vector3=(IN_FLIGHT[pair]+Vector3(.036*cos(t*1.39+pair),.047*sin(1.89*t+i),.072*sin(t*1.3+i)))*s
  var hold:Vector3=head.origin+fold.rotated(Vector3.UP,twist)
  if weight<.001:flight[i]=where*hold
  else:
   flight[i]=flight[i].lerp(where*hold,1.-exp(-dt*(9.+pair)))
   flight[i]=where*hold+(flight[i]-where*hold).limit_length(.29)
  var end:Vector3=inverse*planted[i]
  end=end.lerp(inverse*flight[i],weight)
  # Let the front pair tuck over the lip and wrap the others around the pad.
  var sleeping:=Vector3(.393*s.x,DIA,.853) if pair==0 else Vector3(.97*s.x,DIA,-.24)
  end=end.lerp(sleeping,rest)
  var gesture:=contact_weight if i==1 else 0.
  gestures[i]=gesture
  var unfurl:=sin(gesture*PI)
  if gesture>0.:
   end=end.lerp(contact,gesture)
   end+=Vector3(.0,-.154,.474)*unfurl
  end=base+(end-base).limit_length(REACH)
  end.y=maxf(DIA,end.y)
  tips[i]=end
  var lead:Vector3=base+u*.265
  var arc:Vector3=base.lerp(end,.54)
  arc+=Vector3(.311*s.x,-.088,.018) if pair==0 else Vector3(.248*s.x,-.092,-.189)
  var hook:Vector3=end+Vector3(.298*s.x,.031,-.09) if pair==0 else end+Vector3(.279*s.x,.041,-.182)
  var bend:Vector3=((end-base).normalized()+(hook-lead).normalized()).normalized()*.263
  if gesture>0.:
   arc=arc.lerp(base.lerp(end,.5)+Vector3(.208,-.17,.11),gesture)
   hook=hook.lerp(end-Vector3(.206,.092,.228),gesture)
   bend=bend.lerp((end-base).normalized()*.35,gesture)
  for k in JOINTS:
   var f:=k/float(LINKS)
   if f<.5:segment_points[k]=base.bezier_interpolate(lead,arc-bend,arc,f*2.)
   else:segment_points[k]=arc.bezier_interpolate(arc+bend,hook,end,2.*f-1.)
  if weight>0. and gesture<1.:
   _curl(i,base,u,head.origin,inverse*flight[i]-hold,twist,end,weight*(1.-gesture))
  if gesture>0. and gesture<1.:
   # Unroll the leading arm toward the target, with its tip in front
   # of the sleeve as it leaves the tight curl.
   for k in range(5,LINKS):
    segment_points[k].z-=.429*unfurl*sin(PI*(k-5)/13.)
  _solve(i,lead-base,weight)

func _curl(i:int,base:Vector3,u:Vector3,origin:Vector3,drift:Vector3,twist:float,end:Vector3,weight:float):
 var pair:=i>>1
 var orient:=Basis(Vector3.UP,twist)*Basis.from_scale(side(i))
 var a:Vector3=origin+orient*ARC[pair]+drift*.33
 var b:Vector3=origin+orient*OUTER[pair]+drift*.68
 var bend:Vector3=orient*CURVE[pair]
 var sweep:Vector3=orient*BEND[pair]
 var lead:Vector3=base+u*.227
 var hook:Vector3=end+orient*CURL[pair]
 for k in range(1,LINKS):
  var f:=k*3./LINKS
  var p:Vector3
  if f<1.:p=base.bezier_interpolate(lead,a-bend,a,f)
  elif f<2.:p=a.bezier_interpolate(a+bend,b-sweep,b,f-1.)
  else:p=b.bezier_interpolate(b+sweep,hook,end,f-2.)
  segment_points[k]=segment_points[k].lerp(p,weight)

func _solve(i:int,direction:Vector3,weight:float):
 for k in JOINTS:
  var point:=segment_points[k]
  if k>0 and k<LINKS:point.y=maxf(point.y,_radius(k)*1.12)
  segment_points[k]=point
 var across:=Vector3.BACK
 var forward:=direction.normalized()
 for k in JOINTS:
  var span:=segment_points[mini(LINKS,k+1)]-segment_points[maxi(0,k-1)]
  var axis:=span.normalized()
  if axis.length_squared()<.5:axis=forward
  forward=axis
  across=across.lerp(Vector3.BACK,weight*.77*smoothstep(.96,.69,absf(axis.z)))
  if across.length_squared()<.0001 or absf(axis.dot(across.normalized()))>.97:across=Vector3.UP if absf(axis.y)<.8 else Vector3.BACK
  var tangent:=axis.cross(across).normalized()
  across=tangent.cross(axis)
  # Telescope the axial component on compression. The tactile rings share
  # their pivot with the sleeve so they also flatten when the arm retracts.
  var inset:=.86 if (i<2 and k>=7 and k<=13) else 1.
  var z:=axis*clampf(span.length()*inset/(.125 if k==0 or k==LINKS else .25),.34,1.)
  var rot:=Basis(across,tangent,z)
  set_bone_pose(i*JOINTS+k,Transform3D(rot,segment_points[k]-z*(k*.125)))
