# SPDX-License-Identifier: GPL-3.0-or-later
extends "limb_ik.gd"
## Optional additive layer for an OctoFox avatar. Sample locomotion first,
## then advance this layer, solve the floor and finally place the hands.
## No input, scene queries, timers, inventory or character-body movement.
var avatar:Node3D
var correctives:=preload("avatar_correctives.gd").new()
var _legs:Array[Vector3i]=[]
var _clock:=0.0
var _idle:=0.0
var _yaw:=0.0
var _step:=0.0
var _swing:=0
var _twist:=[0.0,0.0]
var _turn:=0.0
var _greeting:=0.0
var _partner:=Vector3.ZERO
var _flinch:=0.0
var _interest:=0.0

func setup(presenter:Node3D,skeleton:Skeleton3D) -> void:
 reset()
 avatar=presenter
 bind(skeleton)
 correctives.bind(presenter,skeleton)
 _legs.clear()
 for side in ["L","R"]:
  _legs.append(Vector3i(bones["thigh."+side],bones["shin."+side],bones["foot."+side]))
 _yaw=avatar.rotation.y

func _end_turn() -> void:
 _turn=0
 _step=0
 _twist.fill(0.0)

func reset() -> void:
 _end_turn()
 _greeting=0;_flinch=0;_interest=0;_idle=0
 if is_instance_valid(avatar):
  _yaw=avatar.rotation.y
  avatar.set_attention(Vector2.ZERO)

## World-space attention. Passing a point behind the shoulders relaxes the gaze.
func attend(target:Variant) -> void:
 if not is_instance_valid(avatar):return
 var aim:=Vector2.ZERO
 if target is Vector3 and target.is_finite():
  var ray:Vector3=avatar.to_local(target)-Vector3.UP*avatar.eye_height
  var horizontal:=Vector2(ray.x,ray.z).length()
  if horizontal>.001 and ray.z>0:
   aim=Vector2(atan2(ray.x,ray.z)/.85,atan2(ray.y,horizontal)/.6)
   aim=aim.limit_length(1.0)*smoothstep(0.0,.3,ray.z/horizontal)
 avatar.set_attention(aim)

func greet(eye_position:Vector3) -> void:
 if not is_instance_valid(avatar) or not eye_position.is_finite():return
 _partner=eye_position
 _greeting=1.3
 avatar.react_expression("happy",.55,.95)

func discover() -> void:
 if not is_instance_valid(avatar):return
 _interest=.62
 avatar.react("startled",.38,.40)

func hurt() -> void:
 if not is_instance_valid(avatar):return
 _greeting=0;_interest=0;_flinch=.34
 avatar.react("hurt",.68,.55,.06)

func greeting() -> bool:return _greeting>0
func interrupt() -> void:_greeting=0

## Only the visual root turns. Movement, camera and capsule are owned by the caller.
func face(delta:float,direction:Vector3,in_place:bool) -> void:
 if not is_instance_valid(avatar):return
 if greeting():direction=_partner-avatar.global_position
 if avatar.get_parent() is Node3D:direction=avatar.get_parent().global_basis.inverse()*direction
 if direction.x*direction.x+direction.z*direction.z<.000001:return
 var arc:=wrapf(atan2(direction.x,direction.z)-avatar.rotation.y,-PI,PI)
 var change:=arc*(1.0-exp(-delta*14.0))
 avatar.rotation.y+=clampf(change,-5.6*delta,5.6*delta) if in_place else change

func _rotate(index:int,angles:Vector3) -> void:
 var pose:=rig.get_bone_global_pose(index)
 var parent:=rig.get_bone_global_pose(rig.get_bone_parent(index)).basis
 var basis:=parent.inverse()*Basis.from_euler(angles)*pose.basis
 rig.set_bone_pose_rotation(index,basis.get_rotation_quaternion())

func _balance(delta:float,arc:float) -> void:
 # A small dead band keeps stick noise from triggering a step. Finish the
 # current footfall after the turn ends, then unwind the supporting ankle.
 var rate:=arc/maxf(delta,.0001)
 var turning:=absf(rate)>.42
 _turn=lerpf(_turn,clampf(rate/5.6,-1,1),1-exp(-delta*13))
 if _step<=0 and turning:_swing=0 if arc>0 else 1
 if turning or _step>0:
  _step+=delta*lerpf(4.5,6.5,absf(_turn))
  if _step>=1:
   _swing=1-_swing
   _step=_step-1 if turning else 0.0
 var hips:=rig.get_bone_global_pose(bones.pelvis)
 var shift:=.011*_idle*sin(_clock*.94)*cos(_clock*.35)
 var lift:=sin(_step*PI)
 shift+=(-.008 if _swing==0 else .008)*lift
 var offset:=Vector3(shift,-absf(shift)*.25,0)
 hips.origin+=offset
 rig.set_bone_global_pose(bones.pelvis,hips)
 for i in 2:
  var leg:=_legs[i]
  var foot:=rig.get_bone_global_pose(leg.z)
  var height:=lift if i==_swing else 0.0
  if turning and i!=_swing:
   _twist[i]=clampf(_twist[i]-arc,-.48,.48)
  else:
   _twist[i]=move_toward(_twist[i],0.0,delta*5)
  var yaw:=Basis(Vector3.UP,_twist[i])
  var goal:=yaw*(foot.origin-offset)+Vector3.UP*.033*height
  var pole:=rig.global_basis*Vector3(.09 if i==0 else -.09,0,1)
  reach(leg.x,leg.y,leg.z,rig.to_global(goal),pole)
  var parent:=rig.get_bone_global_pose(leg.y).basis
  rig.set_bone_pose_rotation(leg.z,(parent.inverse()*yaw*foot.basis).get_rotation_quaternion())

func advance(delta:float,motion:Node) -> void:
 if not is_instance_valid(avatar) or not is_instance_valid(rig):return
 var arc:=wrapf(avatar.rotation.y-_yaw,-PI,PI)
 _yaw=avatar.rotation.y
 _clock+=delta
 var idle:bool=motion.current=="Idle" and motion.one_shot=="" and motion.grounded
 _idle=move_toward(_idle,1.0 if idle else 0.0,delta*4)
 _greeting=maxf(0,_greeting-delta)
 _interest=maxf(0,_interest-delta)
 _flinch=maxf(0,_flinch-delta)
 if idle:
  _balance(delta,arc if absf(arc)<.8 else 0.0)
 else:
  _end_turn()
 if greeting():attend(_partner)
 if motion.one_shot!="" or not motion.grounded:return
 # On a short torso the imported crouch can put the chin into a handheld
 # device. Relax only excess forward lean, including the blend back to walking.
 if motion.current in ["Crouch_Idle","Crouch_Fwd","Walk","Jog_Fwd","Sprint","Idle"]:
  var up:=rig.get_bone_global_pose(bones.chest).basis.y
  var excess:=clampf(atan2(up.z,up.y)-.89,0,.37)
  if excess>0:
   _rotate(bones.spine,Vector3(-.4*excess,0,0))
   _rotate(bones.chest,Vector3(-.6*excess,0,0))
 var breath:=sin(_clock*1.67)*_idle
 var flinch:=sin(PI*_flinch/.34)
 var nod:=sin(PI*clampf((_greeting-.38)/.51,0,1))
 var tilt:=sin(PI*_interest/.62)
 if idle or _flinch>0:
  _rotate(bones.chest,Vector3(-.034*breath+.10*flinch,.16*_turn,.032*flinch))
  _rotate(bones.head,Vector3(.021*breath+.16*nod-.09*tilt,0,.06*tilt))

## Solve one hand against a world target, preserving the animated wrist at rest.
func _hand(side:String,goal:Vector3,weight:float) -> void:
 if weight<=0:return
 var upper:int=bones["upper_arm."+side]
 var lower:int=bones["forearm."+side]
 var hand:int=bones["hand."+side]
 var upper_pose:=rig.get_bone_pose_rotation(upper)
 var lower_pose:=rig.get_bone_pose_rotation(lower)
 var pole:=rig.global_basis*Vector3(1 if side=="L" else -1,-1,0)
 reach(upper,lower,hand,goal,pole)
 # Blend rotations rather than lerping the target. Otherwise the elbow snaps
 # onto the pole even at the first tiny nonzero weight of a reach.
 if weight<1:
  rig.set_bone_pose_rotation(upper,upper_pose.slerp(rig.get_bone_pose_rotation(upper),weight))
  rig.set_bone_pose_rotation(lower,lower_pose.slerp(rig.get_bone_pose_rotation(lower),weight))
 var helper:int=bones.get("shoulder_blend."+side,-1)
 if helper>=0:
  var rest:=rig.get_bone_rest(upper).basis.get_rotation_quaternion()
  var swing:=rest.inverse()*rig.get_bone_pose_rotation(upper)
  rig.set_bone_pose_rotation(helper,rig.get_bone_rest(helper).basis.get_rotation_quaternion()*Quaternion.IDENTITY.slerp(swing,.5))

func carry(side:String,grip:Variant,belt_weight:float) -> void:
 if not is_instance_valid(rig) or side not in ["L","R"]:return
 var belt:=rig.to_global(point(bones.pelvis)+Vector3(.163 if side=="L" else -.163,.027,.075))
 if grip is Vector3:
  _hand(side,grip.lerp(belt,belt_weight),1.0)
 else:
  _hand(side,belt,belt_weight)

## Reference the actual shoulder on slopes and in a crouch. A view that
## turns faster than the torso must not drag a device through the chest.
func carry_device(side:String,view:Basis,belt_weight:float) -> Basis:
 var body:=rig.global_basis.orthonormalized()
 var pitch:=clampf(asin(clampf(-view.z.y,-1,1)),-.95,.95)
 var forward:=body*Vector3(0,sin(pitch),cos(pitch))
 var shoulder:=point(bones["upper_arm."+side])
 var lateral:=.035 if side=="L" else -.035
 var grip:=rig.to_global(shoulder+Vector3(lateral,-.076,0))+forward*.225*rig.global_basis.y.length()
 carry(side,grip,belt_weight)
 var middle:int=bones.get("middle.01."+side,-1)
 if middle>=0:
  var hand:int=bones["hand."+side]
  var direction:=body.inverse()*forward+Vector3(-lateral*3,-.10,0)
  aim(hand,middle,point(hand)+direction.normalized())
  close_fingers(side)
 return Basis.looking_at(forward,body.y)

## Center the handle between the wrist and the middle knuckle.
func palm_offset(side:String) -> Vector3:
 var middle:int=bones.get("middle.01."+side,-1)
 if middle<0:return Vector3.ZERO
 var wrist:=rig.get_bone_global_pose(bones["hand."+side])
 return (wrist.affine_inverse()*point(middle))*.76

## Keep the clip's approach/recovery, correcting only its contact window.
func interact(motion:Node,target:Vector3,prop:Node3D=null) -> void:
 if not is_instance_valid(rig) or not motion.gesturing():return
 var phase:float=motion.player.current_animation_position/maxf(.001,motion.player.current_animation_length)
 var pickup:bool=motion.one_shot=="PickUp_Table"
 var contact:=smoothstep(.08,.32,phase)*(1-smoothstep(.38 if pickup else .56,.75,phase))
 var local:=rig.to_local(target)
 if local.z>0:
  local.y=clampf(local.y,.31,.72)
  _hand("L",rig.to_global(local),contact)
 if is_instance_valid(prop):
  prop.visible=pickup and phase>=.30 and phase<.93
  if prop.visible:
   var palm:=point(bones["hand.L"])
   if bones.has("middle.01.L"):palm=palm.lerp(point(bones["middle.01.L"]),.7)
   prop.global_position=rig.to_global(palm)
   prop.global_rotation.y=avatar.global_rotation.y
