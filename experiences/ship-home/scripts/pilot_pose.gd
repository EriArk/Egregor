# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/limb_ik.gd"

func grip(side:String,sign_side:float,handle:Marker3D,contact:=1.) -> void:
 var palm:=handle.global_position
 # Reach up from the lap and wrap the fingers only near the handle.
 var t:=smoothstep(0.,1.,contact)
 palm+=Vector3(-sign_side*.06,-.125,.15)*(1.-t)+Vector3.UP*.046*sin(t*PI)
 # The throttle is a horizontal paddle, the flight stick a vertical post.
 # Align palm direction and the knuckle line independently in handle space.
 var stick:=sign_side>0.
 var forward:=handle.global_basis*(Vector3(-.13,.02,-1.) if stick else Vector3(.07,-.13,-1.)).normalized()
 var hand:int=bones["hand."+side];var middle:int=bones["middle.01."+side]
 var length:=rig.to_global(point(hand)).distance_to(rig.to_global(point(middle)))
 var wrist:=palm-forward*length*0.76
 reach_arm(side,wrist,Vector3(sign_side,-1,0.9))
 aim(hand,middle,point(hand)+rig.global_basis.inverse()*forward)
 if bones.has("index.01."+side) and bones.has("pinky.01."+side):
  var across:Vector3=point(bones["index.01."+side])-point(bones["pinky.01."+side])
  var axis:Vector3=(point(middle)-point(hand)).normalized()
  var row:Vector3=handle.global_basis*(Vector3(0,1.,-.12) if stick else Vector3.RIGHT)
  var desired:Vector3=rig.global_basis.inverse()*row
  var angle:=across.slide(axis).normalized().signed_angle_to(desired.slide(axis).normalized(),axis)
  var parent:=rig.get_bone_global_pose(rig.get_bone_parent(hand)).basis.get_rotation_quaternion()
  var turn:=Quaternion(axis,angle)*rig.get_bone_global_pose(hand).basis.get_rotation_quaternion()
  rig.set_bone_pose_rotation(hand,(parent.inverse()*turn).normalized())
 var curl:=smoothstep(.62,1.,contact)
 close_fingers(side,.28*curl,.40*curl)
 if curl>0.:grasp(side,stick,handle,curl)

# Set the joint directions in the moving handle's own frame. Retain bone
# lengths, and ease from the open hand as it reaches the controls.
func grasp(side:String,stick:bool,handle:Marker3D,curl:float)->void:
 # Work relative to the centre of the handle, independent of the palm offset.
 var lever:Node3D=handle.get_parent()
 var center:=ShipInterior.POST_CENTER if stick else ShipInterior.BAR_CENTER
 var to_rig:=rig.global_transform.affine_inverse()*lever.global_transform.translated_local(center)
 var from_rig:=to_rig.affine_inverse()
 for name in ["index","middle","ring","pinky","thumb"]:
  var first:int=bones.get(name+".01."+side,-1)
  var mid:int=bones.get(name+".02."+side,-1)
  var last:int=bones.get(name+".03."+side,-1)
  if mini(first,mini(mid,last))<0:continue
  var knuckle:Vector3=from_rig*point(first)
  var bend:Vector3
  var tip:Vector3
  if name=="thumb":
   bend=Vector3(.017,.040,.035) if stick else Vector3(.039,.010,.035)
   tip=Vector3(-.008,.052,.025) if stick else Vector3(.043,-.014,.036)
  elif stick:
   bend=Vector3(.006,knuckle.y,-.045-knuckle.y*.12)
   tip=Vector3(-.023,knuckle.y,-.038-knuckle.y*.12)
  else:
   bend=Vector3(knuckle.x,.004,-.046)
   tip=Vector3(knuckle.x,-.023,-.044)
  bend_joint(first,mid,to_rig*bend,curl)
  bend_joint(mid,last,to_rig*tip,curl)

func bend_joint(joint:int,child:int,goal:Vector3,amount:float)->void:
 var rest:=rig.get_bone_pose_rotation(joint)
 aim(joint,child,goal)
 if amount<1.:rig.set_bone_pose_rotation(joint,rest.slerp(rig.get_bone_pose_rotation(joint),amount))

func apply(helm:ShipInterior,contact:=1.) -> void:
 rig.reset_bone_poses()
 var spine:int=bones["spine"]
 rig.set_bone_pose_rotation(spine,rig.get_bone_rest(spine).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,0.11))
 for side in ["L","R"]:
  var s:float=-1 if side=="L" else 1
  var ankle:=helm.helm_root.to_global(Vector3(s*0.13,0.248,0.017))
  reach(bones["thigh."+side],bones["shin."+side],bones["foot."+side],ankle,Vector3(s*0.12,0,-1))
  var foot:int=bones["foot."+side];var toes:int=bones["toes."+side]
  aim(foot,toes,rig.to_local(ankle+Vector3(0,-0.040,-0.080)))
  grip(side,s,helm.left_grip if s<0 else helm.right_grip,contact)

# Seated reactions are temporary. The presenter's resting expression is
# still owned by the character, even when the pilot stands up mid-turn.
var glance_time:=0.
var blink_after:=2.45
var mood:=""
var expression:=""
var cooldown:=0.
# Earlier pilot packs lack the later flight-specific expressions. A slight
# brow contraction or a small smile keeps the gaze readable on those rigs.
const EARLY_FACES:={"focused":["angry",.24],"delighted":["happy",.82],"curious":["surprised",.20],"proud":["smug",.38]}

func release_gaze(avatar)->void:
 if is_instance_valid(avatar) and avatar.has_method("set_attention"):avatar.set_attention(Vector2.ZERO)
 glance_time=0.;blink_after=2.45;mood="";expression="";cooldown=0.

func watch(avatar,axes:Vector2,power:float,boosted:bool,danger:bool,dt:float,look:=Vector2.ZERO)->void:
 if not is_instance_valid(avatar) or not avatar.has_method("react_expression"):return
 glance_time=fmod(glance_time+dt,9.4)
 cooldown=maxf(cooldown-dt,0.)
 blink_after-=dt
 var turn:=axes.length()
 var check_panel:float=(1.-smoothstep(.35,1.,absf(glance_time-.92)))*(1.-smoothstep(.08,.5,turn))
 var focus:=Vector2(-.9*axes.x+.51*check_panel,-.48*axes.y-.71*check_panel+.08)
 avatar.set_attention(focus.lerp(Vector2(-look.x,-look.y),smoothstep(.08,.62,look.length())).limit_length())
 if blink_after<=0:
  avatar.blink();blink_after=3.6+.78*sin(glance_time)
 var next:="curious"
 if danger:next="worried"
 elif turn>(.38 if mood=="focused" else .56):next="focused"
 elif boosted:next="delighted"
 elif power>(.66 if mood=="proud" else .84):next="proud"
 if next!=mood and (cooldown<=0. or danger):
  mood=next;cooldown=.61
  var strength:=.72 if next=="curious" else .97
  expression=next
  if not avatar.supports_expression(expression) and EARLY_FACES.has(next):
   expression=EARLY_FACES[next][0];strength=EARLY_FACES[next][1]
  if not avatar.react_expression(expression,strength,1.85 if next=="curious" else 2.65,.21):expression=""

# Fit the moving seat in world space. A normal Sitting_Enter clip assumes a
# low stationary bench, while this cushion is above the standing hip for some
# builds. Step up first, then settle with the spring. Keep bone lengths intact.
func board(model:Node3D,helm:ShipInterior,path,walking:Vector3,load:float)->void:
 rig.reset_bone_poses()
 var t:float=path.t
 var turn:=helm.chair.pivot.global_basis
 var pivot:=helm.chair.pivot
 var hip:int=bones["pelvis"]
 var height:=rig.to_global(point(hip)).y-model.global_position.y
 var bend:=smoothstep(.28,.42,t)*(1.-smoothstep(.42,.52,t))
 var step:=smoothstep(.42,.55,t)*(1.-smoothstep(.55,.65,t))
 var bob:float=.023*absf(sin(PI*2.*smoothstep(.0,.42,t)))
 var center:=walking+Vector3.UP*(height-.03+bob-.055*bend)
 center=center.lerp(pivot.to_global(helm.chair.HIP),load)+Vector3.UP*.13*step
 model.global_position+=center-rig.to_global(point(hip))
 var spine:int=bones["spine"]
 var lean:float=-.20*smoothstep(.03,.18,t)-.19*bend
 rig.set_bone_pose_rotation(spine,rig.get_bone_rest(spine).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,lerpf(lean,.11,load)))
 var facing:=model.global_basis.orthonormalized().z
 var forward:=Basis.looking_at(facing)
 for side in ["L","R"]:
  var s:float=-1. if side=="L" else 1.
  var inside:bool=s!=path.side
  # Place one shoe, then the other. The inner shoe clears the rail before
  # the outer foot leaves the floor. Both rotate with the seat to the pedals.
  var from:Vector3=path.start+Vector3(s*.12,.101,0)
  var middle:Vector3=path.behind+Vector3(s*.12,.101,0)
  var to:Vector3=path.edge+turn*Vector3(s*.113,.101,0)
  var a:=smoothstep(.015,.185,t) if inside else smoothstep(.115,.30,t)
  var b:=smoothstep(.20,.38,t) if inside else smoothstep(.31,.455,t)
  var lift:=smoothstep(.38,.58,t) if inside else smoothstep(.47,.65,t)
  var pedal:=smoothstep(.77,.97,t)
  var folded:=pivot.to_global(Vector3(s*.13,lerpf(.21,.248,pedal),lerpf(-.281,-.363,pedal)))
  var ankle:=from.lerp(middle,a).lerp(to,b).lerp(folded,lift)
  ankle.y+=.061*(sin(PI*a)+sin(PI*b))+.125*sin(PI*lift)+.051*sin(PI*pedal)
  var foot:int=bones["foot."+side]
  reach(bones["thigh."+side],bones["shin."+side],foot,ankle,forward*Vector3(s*.12,0,-1))
  var toe:=Vector3(0,lerpf(-.063,-.04,lift),-.08)
  aim(foot,bones["toes."+side],point(foot)+rig.global_basis.inverse()*forward*toe)
  if t>=.94:
   grip(side,s,helm.left_grip if s<0 else helm.right_grip,smoothstep(.828,.992,t))
  else:
   support(helm,path,side,s,inside,forward,center,load)
 # Blend the exact pre-contact posture, including a moving stride or lean.
 if t<.105 and path.initial.size()==rig.get_bone_count():
  var blend:=smoothstep(0.,.105,t)
  for i in path.initial.size():
   rig.set_bone_pose(i,path.initial[i].interpolate_with(rig.get_bone_pose(i),blend))

func support(helm:ShipInterior,path,side:String,s:float,inside:bool,forward:Basis,center:Vector3,load:float)->void:
 var t:float=path.t
 var chair:=helm.chair
 var post:=helm.left_grip if s<0 else helm.right_grip
 var grab:float=smoothstep(.05,.165,t)*(1.-smoothstep(.215,.335,t)) if inside else 0.
 var brace:=smoothstep(.48,.615,t)*(1.-smoothstep(.73,.85,t))
 var hand:int=bones["hand."+side]
 var middle:int=bones["middle.01."+side]
 var length:=rig.to_global(point(hand)).distance_to(rig.to_global(point(middle)))*.76
 var palm:=center+forward*Vector3(s*.218,lerpf(-.093,.112,load),-.11+s*.067*sin(t*PI*5.))
 var direction:Vector3=(forward*Vector3(0,-1,-.50)).normalized()
 var handle:=chair.handle.to_global(Vector3(path.side*.094,0,0))
 # A side approach is already beside the shoulder wing. Do not strain
 # across the back for an unreachable handle.
 if absf(path.behind.x)>.38:handle=chair.shell.to_global(Vector3(path.side*.30,1.04,.805))
 palm=palm.lerp(handle,grab)
 direction=direction.slerp(Vector3.FORWARD,grab)
 var cushion:=Vector3(s*.365,.765,-.132) if inside else Vector3(s*.275,.616,-.082)
 palm=palm.lerp(chair.pivot.to_global(cushion),brace)
 direction=direction.slerp(-chair.pivot.global_basis.z,brace)
 reach_arm(side,palm-direction*length,forward*Vector3(s,-.83,.69))
 aim(hand,middle,point(hand)+rig.global_basis.inverse()*direction)
 close_fingers(side,.18+.29*grab,.22+.64*grab)
 if t<=.793:return
 # Fade the complete chain into the existing flight-stick solver, including
 # the wrist roll and finger joints. The final seated frame is bit-for-bit
 # the ordinary flying pose and can follow the moving throttle immediately.
 var hold:Dictionary={}
 for name:String in bones:
  if name.ends_with("."+side):hold[bones[name]]=rig.get_bone_pose_rotation(bones[name])
 grip(side,s,post,smoothstep(.828,.992,t))
 var blend:=smoothstep(.793,.94,t)
 for i:int in hold:
  rig.set_bone_pose_rotation(i,hold[i].slerp(rig.get_bone_pose_rotation(i),blend))
