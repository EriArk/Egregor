# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small, reusable rig clips. Arm targets are defined in a chest frame, keeping
## the flowers between the palms, the paper pinched and the case upright.
const Rig = preload("../../godot/chubriki/rig.gd")
const U=Vector3.UP
const Z=Vector3.BACK
const X=Vector3.RIGHT
const CLIPS := {"Idle":3.6,"Walk":.94,"Walk_Carry":1.04,"Idle_Carry":3.6,
 "Wave":1.48,"SitDown":1.25,"StandUp":1.25,"PickUp":1.7}
const LOOPS:=["Idle","Idle_Carry","Walk","Walk_Carry"]
# ΔY/ΔZ, millimetres. The front drapes around the knees and the back tucks
# in along the seat. Slower secondary motion for the two hems during a stride.
const FOLD:=[Vector2.ZERO,Vector2.ZERO,Vector2(35,15),Vector2(1,0),
 Vector2(101,50),Vector2(7,16),Vector2(134,80),Vector2(25,33),
 Vector2(124,86),Vector2(67,70),Vector2(111,83),Vector2(108,102)]
var joints:Array[Transform3D]=[]
var rest:Array[Vector3]=[]
var tracks:Array[int]=[]
var clip:Animation
var prop:String

func bake(hold:String) -> AnimationLibrary:
 prop=hold
 var lib:=AnimationLibrary.new()
 joints.resize(Rig.JOINTS.size())
 for i in Rig.JOINTS.size():rest.append(Rig.rest(i))
 for kind:String in CLIPS:
  clip=Animation.new()
  clip.length=CLIPS[kind]
  if kind in LOOPS:clip.loop_mode=Animation.LOOP_LINEAR
  clip.resource_name=kind
  tracks.clear()
  for i in rest.size():
   var path:="Skeleton3D:"+str(Rig.JOINTS[i][0])
   var index:=clip.add_track(Animation.TYPE_POSITION_3D if i>=Rig.CLOTH else Animation.TYPE_ROTATION_3D)
   clip.track_set_path(index,path)
   tracks.append(index)
   if i==0:
    var origin:=clip.add_track(Animation.TYPE_POSITION_3D)
    clip.track_set_path(origin,path)
  var count:=24 if kind.begins_with("Walk") else 30
  for j in count+1:
   var p:=float(j)/count
   _pose(kind,p)
   for i in rest.size():
    if i>=Rig.CLOTH:
     clip.position_track_insert_key(tracks[i],p*clip.length,joints[i].origin)
     continue
    var parent:int=Rig.JOINTS[i][1]
    var local:Basis=joints[parent].basis.inverse()*joints[i].basis if parent>=0 else joints[i].basis
    clip.rotation_track_insert_key(tracks[i],p*clip.length,local.orthonormalized().get_rotation_quaternion())
    if i==0:clip.position_track_insert_key(1,p*clip.length,joints[i].origin)
  lib.add_animation(kind,clip)
 return lib

func _place(i:int,b:Basis) -> void:
 var parent:int=Rig.JOINTS[i][1]
 joints[i]=Transform3D(b,joints[parent]*(rest[i]-rest[parent]))

func _reach(i:int,goal:Vector3,pole:Vector3,end_basis:Basis) -> void:
 var parent:int=Rig.JOINTS[i][1]
 var start:=joints[parent]*(rest[i]-rest[parent])
 var target:=goal-start
 var a:=rest[i+1]-rest[i]
 var b:=rest[i+2]-rest[i+1]
 var dir:=target.normalized()
 var length:=clampf(target.length(),.04,a.length()+b.length()-.00003)
 var x:=(length*length+a.length_squared()-b.length_squared())/(2.*length)
 var elbow:=dir*x+pole.slide(dir).normalized()*sqrt(maxf(.0,a.length_squared()-x*x))
 _place(i,Basis(Quaternion(a.normalized(),elbow.normalized())))
 _place(i+1,Basis(Quaternion(b.normalized(),(dir*length-elbow).normalized())))
 _place(i+2,end_basis)

func _pose(kind:String,u:float) -> void:
 var a:=u*TAU
 var step:=1. if kind.begins_with("Walk") else 0.
 var reach:=pow(sin(PI*u),2.) if kind=="PickUp" else 0.
 var greet:float=sin(PI*smoothstep(.0,1.,u)) if kind=="Wave" else 0.
 var settle:=smoothstep(.09,.92,u if kind=="SitDown" else 1.-u) if kind in ["StandUp","SitDown"] else 0.
 var lean:=sin(settle*PI)
 var hold:=kind.ends_with("_Carry")
 var hips:=Vector3(.007*step*sin(a)+.003*(1.-step)*sin(a),-.006-.023*step*pow(cos(a),2.)-.063*settle-.018*lean-.019*reach,-.034*settle)
 var yaw:=.095*step*cos(a)+.037*sin(a)*(1.-step)
 joints[0]=Transform3D(Basis.from_euler(Vector3(.02+.05*reach,yaw,.018*step*sin(a))),rest[0]+hips)
 var upper:=Vector3(.012+.036*step+.33*lean+.43*reach-.037*settle,-yaw*.79,.024*sin(a)-greet*.058)
 _place(1,Basis.from_euler(upper*.48))
 _place(2,Basis.from_euler(upper+Vector3(.018*sin(a),.026*cos(a),.0)))
 _place(3,Basis.from_euler(Vector3(-.025+.034*sin(2.*a)+.16*lean+.28*reach, .086*sin(a)-yaw*.7,.041*sin(a+.72)+.061*greet)))
 for s in [1.,-1.]:
  var leg:=4 if s>0 else 7
  var arm:=10 if s>0 else 13
  var swing:float=s*cos(a)
  var lift:=maxf(0.,-s*sin(a))
  var knee:=Vector3(.15*s,0.,1.)
  var angle:=step*(.22*lift-.12*swing)
  var toe:=absf(angle)*(.115 if angle>0 else .057)
  var sole:=Vector3(s*.083,.068+step*.046*pow(lift,1.38)+toe,-.005+step*swing*.111)
  var foot_basis:=Basis.from_euler(Vector3(angle,s*.13,0.))
  # A seated spine stays centred on the cushion. The knee folds forward.
  var seat_foot:=joints[0].origin+Vector3(s*.078,-.144,.148)
  _reach(leg,sole.lerp(seat_foot,settle),knee,foot_basis)
  var goal:=Vector3(.175*s,-.18+.008*sin(a+.9*s),.062-.108*swing*step)
  var pole:=Vector3(.52*s,-1.,-.57)
  var axis:=Basis.from_euler(Vector3(-.11+.33*swing*step,-.14*s,.037*s))
  if prop=="sprout":
   goal=Vector3(.101*s,-.061,.158)
   axis=Basis.IDENTITY
  elif prop=="ticket":
   if s>0:
    goal=Vector3(.233,.011+.009*sin(a),.109)
    axis=Basis.IDENTITY
   else:
    goal=Vector3(-.153,-.09+.01*sin(a),.159)
    axis=Basis(U,.33)*Basis(Z,1.1)*Basis(X,-1.28)
  elif prop=="case":
   if s>0:
    goal=Vector3(.218,-.177,.027-.046*swing*step)
    axis=joints[2].basis.inverse()*Basis(X,.044*swing)
   else:
    var offer:float=(1.-step)*(.28+.72*smoothstep(-.87,.54,cos(a)))
    goal=goal.lerp(Vector3(-.185,-.037+.009*sin(a),.135),offer)
    axis=axis.slerp(Basis(U,-.25)*Basis(Z,.79)*Basis(X,-1.44),offer)
  if hold:
   goal=Vector3(s*.177,-.064,.172)
   axis=Basis(X,-1.31)
  if prop!="sprout" and (s<0 if prop in ["case","ticket"] else s>0) and greet>0:
   goal=goal.lerp(Vector3(s*(.261+.033*sin(4.*a)),.149,.064),greet)
   axis=axis.slerp(Basis.from_euler(Vector3(-2.87,.0,.35*cos(4.*a))),greet)
  if reach>0:
   goal=goal.lerp(Vector3(.138*s,-.082,.195),reach)
   axis=axis.slerp(Basis(X,-1.32),reach)
  if settle>0:
   goal=goal.lerp(Vector3(.103*s,-.125,.12),settle)
   axis=axis.slerp(Basis.from_euler(Vector3(-1.0,-.35*s,.06*s)),settle)
  _reach(arm,joints[2]*goal,joints[2].basis*pole,joints[2].basis*axis)
  _place(16 if s>0 else 17,Basis.from_euler(Vector3(.062*sin(a+.4*s)+.17*step*lift,yaw,.039*s*sin(a))))
 for j in FOLD.size():
  var offset:Vector2=FOLD[j]*settle
  var flex:=pow(float(j/2)/5.,1.45)
  var dir:=1. if j%2==0 else -1.
  offset+=step*flex*Vector2(22.,dir*43.)*(.24+.76*absf(cos(a-.24)))
  offset+=flex*Vector2(sin(a+.4),2.*sin(a))*dir
  var i:=j+Rig.CLOTH
  joints[i]=Transform3D(Basis.IDENTITY,rest[i]-rest[0]+Vector3(0.,offset.x,offset.y)*.001)
