# SPDX-License-Identifier: GPL-3.0-or-later
extends Skeleton3D
## Eight independent splines share a skinned surface. Twelve transported
## frames per arm, no physics chains, no streamed mesh data on each tick.
const Kit=preload("res://scripts/companion_shell.gd")
const Cast=preload("res://scripts/companion_cast.gd")
const COUNT:=8
const LINKS:=12
const JOINTS:=LINKS+1
const DIA:=.058
const REACH:=2.58
const STANCE:=[Vector3(.422,DIA,.969),Vector3(1.483,DIA,.276),Vector3(1.278,DIA,-.807),Vector3(.282,DIA,-1.62)]
const IN_FLIGHT:=[Vector3(.356,-.766,.248),Vector3(.718,-.937,-.05),Vector3(.927,-.712,-.563),Vector3(.337,-.923,-.886)]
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

func build(seal:Material):
 var tube:=Cast.new()
 var binding:=Skin.new()
 for a in COUNT:
  for j in JOINTS:
   var bone:=a*JOINTS+j
   add_bone("coil_%d_%d"%[a,j])
   binding.add_bind(bone,Transform3D.IDENTITY)
  var rows:=[]
  for k in LINKS:
   var size:=lerpf(.107,.051,pow(float(k)/LINKS,.936))
   var shade:=Kit.INK.lerp(Kit.SHELL,.145+(.097 if k%2==1 else .0))
   var key:=a*JOINTS+k
   if k==1 or k==6 or k==10:
    rows.append([0,0,(k-.14)*.125,size,size,shade,key-1,.86])
    rows.append([0,0,k*.125,size*1.054,size*1.054,Kit.BRASS,key])
    rows.append([0,0,(k+.33)*.125,size*1.063,size*1.063,Kit.LIGHT,key,.33])
    rows.append([0,0,(k+.43)*.125,size,size,shade,key,.43])
   else:
    rows.append([0,0,k*.125,size,size,shade,key])
   if k<LINKS-1:rows.append([0,0,(k+.74)*.125,size*.931,size*.931,shade.lerp(Kit.SHELL,.24),key,.74])
  var last:=(a+1)*JOINTS-1
  rows.append([0,0,(LINKS-.69)*.125,.063,.063,Kit.PEEL,last-1,.31])
  rows.append([0,0,(LINKS-.25)*.125,.062,.062,Kit.PEEL,last-1,.75])
  rows.append([0,0,LINKS*.125,DIA,DIA,Kit.MINT,last])
  rows.append([0,0,LINKS*.125+.037,.042,.042,Kit.MINT,last])
  rows.append([0,0,LINKS*.125+.055,.001,.001,Kit.ICE,last])
  tube.loft(rows,Kit.INK,10,Vector3.BACK,a*JOINTS)
  tips.append(Vector3.ZERO);planted.append(Vector3.ZERO);origins.append(Vector3.ZERO)
  targets.append(Vector3.ZERO);flight.append(Vector3.ZERO);swings.append(1.);gestures.append(0.)
 var cloth:=tube.draw_on(self,"EightReach",seal)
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
  flight[a]=where*Vector3(.34*side(a).x,.66,-.331)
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
  var weight:=smoothstep(.04+.049*(3-pair),.882+.037*(3-pair),lift)
  var fold:Vector3=(IN_FLIGHT[pair]+Vector3(.052*cos(t*1.39+pair),.052*sin(1.89*t+i),.103*sin(t*1.3+i)))*s
  var hold:Vector3=head.origin+fold.rotated(Vector3.UP,head.basis.get_euler().y*.32)
  if weight<.001:flight[i]=where*hold
  else:flight[i]=flight[i].lerp(where*hold,1.-exp(-dt*(7.+pair)))
  var end:Vector3=inverse*planted[i]
  end=end.lerp(inverse*flight[i],weight)
  # Rest with the front pair over the lip and the others curled underneath.
  var sleeping:=Vector3(stance(i).x*.646,DIA,stance(i).z*.534)
  if pair==0:sleeping=Vector3(.378*s.x,DIA,.855)
  end=end.lerp(sleeping,rest)
  var gesture:=contact_weight if i==1 else 0.
  gestures[i]=gesture
  if gesture>0.:
   end=end.lerp(contact,gesture)
   end.y+=sin(gesture*PI)*.184
  end=base+(end-base).limit_length(REACH)
  end.y=maxf(DIA,end.y)
  tips[i]=end
  var lead:Vector3=base+u*lerpf(.37,.251,weight)
  var mid:=base.lerp(end,.54)
  var out:=Vector3([.468,.163,.175,.353][pair]*s.x,[-.053,-.08,.018,.018][pair],[.034,.207,-.061,-.153][pair])
  mid+=out+Vector3(0.,.036+gesture*.215,0.)
  mid=mid.lerp(head.origin+Vector3([.92,1.064,1.112,.529][pair]*s.x,[-.583,-.47,-.305,-.435][pair],[-.09,-.518,-1.085,-1.314][pair]),weight)
  var hook:Vector3=end+Vector3([.377,-.328,-.272,.392][pair]*s.x,.04,[-.059,-.192,.12,.146][pair])
  hook=hook.lerp(end+Vector3(.105*s.x,-.234,-.12),weight)
  hook=hook.lerp(end-Vector3(.206,.092,.228),gesture)
  hook.y=maxf(.083,hook.y)
  var travel:Vector3=(end-base).normalized()
  var bend:Vector3=(travel+(hook-lead).normalized()*.7).normalized()*lerpf(.319,.226,weight)
  _solve(i,base,lead,mid,bend,hook,end)

func _solve(i:int,start:Vector3,lead:Vector3,mid:Vector3,bend:Vector3,hook:Vector3,end:Vector3):
 for k in JOINTS:
  var f:=k/float(LINKS)
  if f<.5:segment_points[k]=start.bezier_interpolate(lead,mid-bend,mid,f*2.)
  else:segment_points[k]=mid.bezier_interpolate(mid+bend,hook,end,2.*f-1.)
 var across:=Vector3.RIGHT
 for k in JOINTS:
  var axis:=(segment_points[mini(LINKS,k+1)]-segment_points[maxi(0,k-1)]).normalized()
  if absf(axis.dot(across))>.97:across=Vector3.UP if absf(axis.y)<.8 else Vector3.BACK
  var tangent:=axis.cross(across).normalized()
  across=tangent.cross(axis)
  var rot:=Basis(across,tangent,axis)
  set_bone_pose(i*JOINTS+k,Transform3D(rot,segment_points[k]-axis*(k*.125)))
