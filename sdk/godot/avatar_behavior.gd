# SPDX-License-Identifier: GPL-3.0-or-later
extends "limb_ik.gd"
## Optional additive layer for an OctoFox avatar. Sample locomotion first,
## then advance this layer, solve the floor and finally place the hands.
## No input, scene queries, timers, inventory or character-body movement.
var avatar:Node3D
var shoulder_motion:=true
var correctives:=preload("avatar_correctives.gd").new()
var _legs:Array[Vector3i]=[]
var _clock:=0.0
# Cosmetic randomness must not advance a game's seeded simulation.
var _blink_rng:=RandomNumberGenerator.new()
var _next_blink:=0.0
var _idle:=0.0
var _yaw:=0.0
var _step:=0.0
var _swing:=0
var _twist:=[0.0,0.0]
var _turn:=0.0
var _last_speed:=0.
var _brake:=0.
var _lead:=0
var _bank:=0.
var _greeting:=0.0
var _partner:=Vector3.ZERO
var _flinch:=0.0
var _interest:=0.0

func setup(presenter:Node3D,skeleton:Skeleton3D) -> void:
 reset()
 avatar=presenter
 _next_blink=_blink_rng.randf_range(1.8,4.6)
 bind(skeleton)
 correctives.bind(presenter,skeleton)
 _legs.clear()
 for side in ["L","R"]:
  _legs.append(Vector3i(bones["thigh."+side],bones["shin."+side],bones["foot."+side]))
 _yaw=avatar.global_rotation.y

func _end_turn() -> void:
 _turn=0
 _step=0
 _twist.fill(0.0)

func reset() -> void:
 correctives.reset_fabric()
 _end_turn()
 _last_speed=0.;_brake=0.;_bank=0.
 _greeting=0;_flinch=0;_interest=0;_idle=0
 if is_instance_valid(avatar):
  # Wardrobe swaps cache the outgoing model outside the scene tree.
  if avatar.is_inside_tree():_yaw=avatar.global_rotation.y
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
 if not avatar.react("welcome",.78,.95):avatar.react_expression("happy",.55,.95)

func discover() -> void:
 if not is_instance_valid(avatar):return
 _interest=.62
 if not avatar.react("discover",.92,.75):avatar.react("startled",.38,.40)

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
 # An about-face should take a step, even when the new heading is 180° away.
 var limit:float=(5.6 if in_place else 12.5)*delta
 avatar.rotation.y+=clampf(change,-limit,limit)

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
 var offset:=Vector3(shift,-absf(shift)*.25-.018*absf(_turn),0)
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
  var goal:=yaw*(foot.origin-offset)+Vector3.UP*(.033+.025*absf(_turn))*height
  if i==_swing:goal.z-=signf(goal.x)*_turn*height*.038
  var pole:=rig.global_basis*Vector3(.09 if i==0 else -.09,0,1)
  reach(leg.x,leg.y,leg.z,rig.to_global(goal),pole)
  var parent:=rig.get_bone_global_pose(leg.y).basis
  rig.set_bone_pose_rotation(leg.z,(parent.inverse()*yaw*foot.basis).get_rotation_quaternion())

# Bring the centre of mass down without shortening the legs or lifting
# both feet. Preserve the foot orientations already sampled from the floor.
func _plant(offset:Vector3,step:float,lead:int) -> void:
 var hip:=rig.get_bone_global_pose(bones.pelvis)
 hip.origin+=offset
 rig.set_bone_global_pose(bones.pelvis,hip)
 for i in 2:
  var leg:=_legs[i]
  var foot:=rig.get_bone_global_pose(leg.z)
  var goal:=foot.origin-offset
  goal.z+=step*(1. if i==lead else -.48)
  var pole:=rig.global_basis*Vector3(.18 if i==0 else -.18,0,1)
  reach(leg.x,leg.y,leg.z,rig.to_global(goal),pole)
  rig.set_bone_pose_rotation(leg.z,(rig.get_bone_global_pose(leg.y).basis.inverse()*foot.basis).get_rotation_quaternion())

# The measured ground speed also works for interpolated crew. Omit it
# for presenters that don't have a motor (portraits and stationary NPCs).
func _momentum(dt:float,motion:Node,speed:float,arc:float) -> void:
 if speed<0. or not motion.grounded or motion.one_shot!="" or motion.current not in ["Walk","Jog_Fwd","Sprint","Idle"]:
  _last_speed=0.;_brake=0.;_bank=0.
  return
 var stopping:=_last_speed>1.85 and _last_speed-speed>dt*11.
 if stopping and _brake<.01:
  _lead=0 if point(_legs[0].z).z>point(_legs[1].z).z else 1
 if stopping:_brake=minf(1.,_brake+dt*7.)
 else:_brake=move_toward(_brake,0.,dt*(6. if speed>1.8 else 3.7))
 _last_speed=speed
 var rate:=arc/maxf(dt,.001) if absf(arc)<.8 else 0.
 var bank:=clampf(rate/8.,-1.,1.)*smoothstep(.25,1.9,speed)
 _bank=lerpf(_bank,bank,1.-exp(-dt*15.))
 if absf(_bank)<.002 and _brake<=0.:return
 var load:=_brake*(1.-smoothstep(2.,6.,speed))
 var plant:=smoothstep(.0,1.,load)
 _plant(Vector3(.017*_bank,-.065*plant-.024*absf(_bank),-.034*plant),.074*plant,_lead)
 _rotate(bones.spine,Vector3(-.20*load,.24*_bank,-.17*_bank))
 _rotate(bones.head,Vector3(.13*load,.14*_bank,.11*_bank))

func advance(delta:float,motion:Node,speed:float=-1.) -> void:
 if not is_instance_valid(avatar) or not is_instance_valid(rig):return
 var arc:=wrapf(avatar.global_rotation.y-_yaw,-PI,PI)
 _yaw=avatar.global_rotation.y
 _clock+=delta
 _next_blink-=delta
 if _next_blink<=0:
  avatar.blink()
  _next_blink=_blink_rng.randf_range(2.7,5.8)
 var idle:bool=motion.current=="Idle" and motion.one_shot=="" and motion.grounded
 _idle=move_toward(_idle,1.0 if idle else 0.0,delta*4)
 _greeting=maxf(0,_greeting-delta)
 _interest=maxf(0,_interest-delta)
 _flinch=maxf(0,_flinch-delta)
 if idle:
  _balance(delta,arc if absf(arc)<.8 else 0.0)
 else:
  _end_turn()
 _momentum(delta,motion,speed,arc)
 if shoulder_motion:
  for side in ["L","R"]:
   guide_shoulder(side)
   shoulder_cap(side)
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
  _rotate(bones.head,Vector3(.021*breath+.16*nod-.09*tilt,.13*_turn,.06*tilt))

## Solve one hand against a world target, preserving the animated wrist at rest.
func _hand(side:String,goal:Vector3,weight:float) -> void:
 var pole:=rig.global_basis*Vector3(1 if side=="L" else -1,-1,0)
 reach_arm(side,goal,pole,weight)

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
func interact(motion:Node,target:Vector3,prop:Node3D=null,ground_sample:=false) -> void:
 if not is_instance_valid(rig) or not motion.gesturing():return
 var phase:float=motion.player.current_animation_position/maxf(.001,motion.player.current_animation_length)
 var pickup:bool=motion.one_shot=="PickUp_Table"
 var contact:=smoothstep(.08,.32,phase)*(1-smoothstep(.38 if pickup else .56,.75,phase))
 var local:=rig.to_local(target)
 if pickup and ground_sample:
  # Only the upper-body timing comes from the table clip. Settle over
  # staggered feet, reach down and bring the sample up to eye level.
  var kneel:=smoothstep(.01,.31,phase)*(1.-smoothstep(.37,.76,phase))
  _plant(Vector3(-.015,-.196,-.038)*kneel,.084*kneel,1)
  _rotate(bones.spine,Vector3(.58,-.14,0)*kneel)
  _rotate(bones.head,Vector3(-.20,0,0)*kneel)
  local=Vector3(.09,.061,clampf(local.z,.21,.31))
  contact=smoothstep(.10,.30,phase)*(1.-smoothstep(.36,.63,phase))
 elif local.z>0:
  local.y=clampf(local.y,.31,.72)
 if local.z>0:
  _hand("L",rig.to_global(local),contact)
 if is_instance_valid(prop):
  prop.visible=pickup and phase>=.30 and phase<.93
  if prop.visible:
   var palm:=point(bones["hand.L"])
   if bones.has("middle.01.L"):palm=palm.lerp(point(bones["middle.01.L"]),.7)
   prop.global_position=rig.to_global(palm)
   prop.global_rotation.y=avatar.global_rotation.y
