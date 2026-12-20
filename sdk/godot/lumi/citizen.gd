# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Opt-in Lumi actor. The caller owns identity, position and simulation tick.
## Add to the scene, call configure once, then step with speed in metres/s.
const Pattern=preload("pattern.gd")
const Rig=preload("skeleton.gd")
const Look=preload("crest.gd")
const Wardrobe=preload("wardrobe.gd")
const Motion=preload("../avatar_locomotion.gd")
const Instruments=preload("instruments.gd")
const IK=preload("../limb_ik.gd")
enum Lineage { ASTRA, MARE, LUMEN }
enum Work { NAVIGATOR, MERCHANT, KEEPER }
enum Phrase { CALL, REPLY }
const LightPhrase=preload("light_phrase.gd")
const MAX_SUITS:=16
static var wardrobe:={}
var parts:Dictionary
static var shadow_mesh:PlaneMesh
var ground:=MeshInstance3D.new()
var phrase:=-1
var elapsed:=0.
var pulse:=0.
var rig:=Rig.new()
var motion:=Motion.new()
var ik:=IK.new()
var head:=Look.new()
var outfit:=MeshInstance3D.new()
var animation_player:AnimationPlayer # SDK motion owns its own sampler.
var branch:=-1
var job:=-1
var eye_height:=.82
var clock:=0.
var focus:=Vector2.ZERO
var mood:=Vector3.ZERO
var response:=Vector3.ZERO
var remaining:=0.
var speech:=0.
var eyelids:=0.
var next_blink:=0.
var blink_time:=0.
var nod:=0.
var wave:=0.
var wave_weight:=0.
var thinking:=0.
var instrument:Instruments
var tails:MeshInstance3D
var carrying:=false
var hold:=0.
var watch:=Vector3.INF
var phase:=0.
var head_id:int
var chest_id:int
var standing:=1.

func _init()->void:
 # Own every node even if configuration fails or the caller cancels a spawn.
 add_child(ground)
 add_child(rig)
 rig.add_child(outfit)
 add_child(head)
 add_child(motion)

func configure(lineage:int,work:int,seed_id:="",requested:Dictionary={})->bool:
 if not is_inside_tree() or branch!=-1 or lineage<0 or lineage>=Lineage.size() or work<0 or work>=Work.size():return false
 parts=Pattern.assemble(lineage,seed_id,requested)
 if parts.is_empty():return false
 branch=lineage
 phase=float((seed_id+str(lineage)).hash()&65535)/65536.*TAU
 next_blink=1.6+phase*.39
 if not shadow_mesh:
  shadow_mesh=PlaneMesh.new()
  shadow_mesh.size=Vector2(.73,.49)
  var mat:=ShaderMaterial.new()
  mat.shader=preload("../fauna/shadow.gdshader")
  mat.set_shader_parameter("contact",true)
  shadow_mesh.material=mat
 ground.mesh=shadow_mesh
 ground.position.y=.007
 ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 head.name="Expression"
 head.build(branch,parts);head.phase=phase
 rig.name="Body"
 motion.name="Locomotion"
 motion.compact_stride=true;motion.balance_joints=true
 if not motion.bind(self):return false
 ik.bind(rig)
 head_id=ik.bones.head;chest_id=ik.bones.chest
 outfit.name="Uniform"
 outfit.skeleton=NodePath("..")
 outfit.skin=rig.create_skin_from_rest_transforms()
 dress(work)
 motion.pose_at_rest()
 step(0.)
 return true

func dress(work:int)->bool:
 if branch<0 or not motion.ready_to_animate or work<0 or work>=Work.size():return false
 if work==job:return true
 job=work
 thinking=0.
 wave=0.
 wave_weight=0.
 var key:=[branch,job,parts.pigment,parts.cut,parts.gear,parts.trousers,parts.footwear,parts.palette,parts.fitting,parts.mantle]
 if not wardrobe.has(key):
  if wardrobe.size()>=MAX_SUITS:wardrobe.erase(wardrobe.keys()[0])
  wardrobe[key]=Wardrobe.new().suit(rig,branch,job,parts)
 outfit.mesh=wardrobe[key]
 if not tails and work==Work.NAVIGATOR:
  tails=MeshInstance3D.new()
  tails.mesh=Wardrobe.scarf_tails(parts.cut)
  tails.name="Pennant"
  add_child(tails)
 if tails:tails.visible=work==Work.NAVIGATOR
 if instrument:instrument.free()
 instrument=Instruments.new()
 instrument.build(job,parts.carriage)
 add_child(instrument)
 instrument.hide()
 hold=0.
 return true

## Surface normal is local to the actor. The host can hide contact in flight.
func floor_contact(normal:=Vector3.UP)->void:
 ground.visible=normal.is_finite() and normal.y>.1
 if ground.visible:ground.basis=Basis(Quaternion(Vector3.UP,normal.normalized()))

## The encounter owns who sees a call and whether they respond.
func signal_light(message:Phrase)->void:
 phrase=message
 elapsed=0.

func tick_light(dt:float)->void:
 elapsed+=dt
 pulse=LightPhrase.intensity(phrase,elapsed)
 if elapsed>=LightPhrase.END:phrase=-1

func attend(point:Vector3=Vector3.INF)->void:
 watch=point

func react(event:String,duration:=1.7)->bool:
 match event:
  "welcome","succeed":response=Vector3(1,0,0)
  "discover":response=Vector3(0,1,0)
  "startled","hurt":response=Vector3(0,0,1)
  "neutral":response=Vector3.ZERO
  _:return false
 remaining=maxf(duration,.01)
 # A compass fits in one palm. A parcel or live beacon needs both.
 var free_hand:=not carrying or job==Work.NAVIGATOR
 wave=1.34 if event=="welcome" and free_hand else 0.
 nod=.67 if event=="welcome" and not free_hand else 0.
 return true

func say(duration:float)->void:
 speech=clampf(duration,0.,30.)

func equip(active:bool)->void:
 carrying=active
 if active and job!=Work.NAVIGATOR:wave=0.

func carry(dt:float,t:float)->void:
 hold=move_toward(hold,1. if carrying else 0.,dt*3.6)
 instrument.visible=hold>.48
 if hold<=0.:return
 var weight:=smoothstep(0.,1.,hold)
 var pose:=rig.get_bone_global_pose(chest_id)
 # One grip can cradle a small box against the ribs while considering
 # something. Shift its weight before releasing the outer hand. Keep both
 # hands on the latch during work, greetings, transit and stowage.
 var steady:bool=job==Work.MERCHANT and parts.carriage==0 and standing>.78 and carrying
 thinking=move_toward(thinking,1. if steady and mood.y>.52 else 0.,dt*2.54)
 var curiosity:=thinking*weight
 var cradle:=smoothstep(.045,.593,curiosity)
 var consider:=smoothstep(.513,.995,curiosity)
 # Keep a filled case level and clear of both the waist and the chin.
 var origin:=pose.origin+Vector3(.0,-.022 if job==0 else -.015,.178 if job==0 else .161)
 if job==Work.MERCHANT:
  origin=pose.origin+instrument.cradle.lerp(Vector3(.086,.001,.15),cradle)
 origin.y+=.004*sin(2.47*t)-.105*(1.-weight)
 if job==Work.NAVIGATOR:
  origin.x-=.052*wave_weight
  origin.z+=.018*wave_weight
 instrument.position=origin
 instrument.rotation=Vector3(.27 if job==0 else .0,.12*focus.x-(.416*wave_weight if job==0 else 0.),instrument.lean+.106*cradle)
 var bearing:=t*.28
 if job==Work.NAVIGATOR and watch.is_finite():
  var target:=instrument.to_local(watch)
  bearing=atan2(target.x,target.z)
 instrument.advance(t,dt,bearing,head.energy)
 for i in 2:
  var s:=1. if i==1 else -1.
  var grip:=instrument.handles[i]
  if job==Work.NAVIGATOR and i==0:grip.x+=.036*wave_weight
  if cradle>0. and i:
   grip.y=lerpf(grip.y,-.069,smoothstep(.0,.48,cradle))
   grip.x=lerpf(grip.x,.031,smoothstep(.465,1.,cradle))
   grip.z=lerpf(grip.z,.014,cradle)
  var tip:=instrument.transform*grip
  var bearing_local:=Vector3(-.761*s,.112,.67)
  var normal:=Vector3(-.23*s,1.,-.14)
  if job==Work.MERCHANT:
   if grip.y>.06:
    bearing_local=Vector3(-.73*s,-.276,.56)
    normal=Vector3(.11*s,-1.,.066)
   else:
    var under:=smoothstep(.051,.069,-grip.y)
    bearing_local=Vector3(-.44*s,-.22,.856).lerp(Vector3(-.692*s,.055,.714),under)
    normal=Vector3(-.87*s,.49,-.18).lerp(Vector3(-.16*s,1.,-.156),under)
  elif job==Work.KEEPER:
   bearing_local=Vector3(-.70*s,.043,.705)
   normal=Vector3(-.42*s,.72,-.14)
  var palm:Vector3=instrument.basis*bearing_local.normalized()
  var arm_weight:=weight*(1.-wave_weight) if i and job==Work.NAVIGATOR else weight
  var wrist:=tip-palm*.047
  var pole:=pose.origin+Vector3(.345*s,-.235,.03)
  normal=instrument.basis*normal
  if i==0 and consider>0.:
   wrist=wrist.lerp(head.transform*Vector3(-.083,-.155,.091),consider)
   wrist.z+=.082*sin(PI*consider)
   palm=palm.lerp(head.basis*Vector3(.392,.857,.13),consider)
   normal=normal.lerp(head.basis*Vector3(.485,-.22,-.834),consider)
   pole.x+=.148*consider
  bind_hand(".L" if i else ".R",wrist,pole,palm,arm_weight,normal)

func bind_hand(side:String,target:Vector3,pole:Vector3,direction:Vector3,weight:float,normal:=Vector3.BACK)->void:
 var a:int=ik.bones["upper_arm"+side]
 var b:int=ik.bones["forearm"+side]
 var hand:int=ik.bones["hand"+side]
 var start:=ik.point(hand)
 ik.reach(a,b,hand,to_global(start.lerp(target,weight)),global_basis*(pole-ik.point(a)))
 var rest:=rig.get_bone_global_rest(hand).basis
 var inward:=Vector3.LEFT if side==".L" else Vector3.RIGHT
 var frame:=Wardrobe.palm_basis(rest.y.normalized(),inward)
 var aim:=Wardrobe.palm_basis(direction.normalized(),normal)
 var goal:=(aim*frame.transposed()*rest).get_rotation_quaternion()
 var local:=rig.get_bone_global_pose(b).basis.get_rotation_quaternion().inverse()*goal
 rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand).slerp(local,weight).normalized())

## The humanoid rest clip crouches and twists toward a weapon. Relax just
## the Lumi pose at the counter. Fade to the untouched foot path on a walk.
func at_counter(dt:float,speed:float)->void:
 standing=lerpf(standing,1.-smoothstep(.025,.54,speed),1.-exp(-dt*15.))
 if standing<.003:return
 var pelvis:int=ik.bones.pelvis
 var centre:=rig.get_bone_pose_position(pelvis)
 centre.y=lerpf(centre.y,.384,standing*.917)
 rig.set_bone_pose_position(pelvis,centre)
 for joint in ["pelvis","spine","chest","neck","head"]:
  var id:int=ik.bones[joint]
  var rotation_now:=rig.get_bone_pose_rotation(id)
  var neutral:=rig.get_bone_rest(id).basis.get_rotation_quaternion()
  var w:=.39 if joint=="pelvis" else .68
  rig.set_bone_pose_rotation(id,rotation_now.slerp(neutral,w*standing))
 for side in [".L",".R"]:
  var s:=1. if side==".L" else -1.
  var thigh:int=ik.bones["thigh"+side]
  var shin:int=ik.bones["shin"+side]
  var foot:int=ik.bones["foot"+side]
  var tip:=ik.point(foot).lerp(Vector3(.091*s,.0605,.029*s-.005),standing)
  var bend:=ik.point(shin)-ik.point(thigh)
  var pole:=bend.lerp(Vector3(.185*s,0.,1.),standing)
  ik.reach(thigh,shin,foot,to_global(tip),global_basis*pole)
  var flat:=Basis(Vector3.UP,s*.19-.076)*rig.get_bone_global_rest(foot).basis
  var local:=rig.get_bone_global_pose(shin).basis.transposed()*flat
  rig.set_bone_pose_rotation(foot,rig.get_bone_pose_rotation(foot).slerp(local.get_rotation_quaternion(),standing))

func step(dt:float,speed:=0.)->void:
 if not motion.ready_to_animate or not is_inside_tree():return
 clock+=dt
 var t:=clock+phase
 remaining=maxf(0.,remaining-dt);wave=maxf(0.,wave-dt)
 nod=maxf(0.,nod-dt)
 speech=maxf(0.,speech-dt)
 mood=mood.lerp(response*smoothstep(0.,.36,remaining),1.-exp(-dt*10.))
 var talk:=smoothstep(0.,.16,speech)*(.5+.5*sin(t*24.+sin(t*15.)))
 next_blink-=dt
 if next_blink<=0.:
  next_blink=3.25+1.07*sin(t*7.);blink_time=.172
 blink_time=maxf(0.,blink_time-dt)
 eyelids=smoothstep(0.,.07,minf(blink_time,.172-blink_time))
 var look:=Vector2.ZERO
 if watch.is_finite():
  var ray:=to_local(watch)-Vector3.UP*eye_height
  if ray.z>0.:look=Vector2(atan2(ray.x,ray.z),atan2(ray.y,Vector2(ray.x,ray.z).length())).limit_length(1.)
 focus=focus.lerp(look,1.-exp(-dt*7.))
 var pace:=smoothstep(.1,2.,speed)
 motion.advance(dt,speed,true)
 at_counter(dt,speed)
 var tilt:=Vector3(-focus.y*.62+.025*sin(t*2.)-.085*mood.y+.09*mood.z,focus.x*.72,.028*sin(t*1.76)+.134*mood.y)
 tilt.x+=.24*pow(sin(nod*PI/.67),2.)
 var rest:=rig.get_bone_pose_rotation(head_id)
 rig.set_bone_pose_rotation(head_id,rest*Quaternion.from_euler(tilt))
 var pose:=rig.get_bone_global_pose(head_id)
 var crown:float=[.129,.116,.127][branch]
 head.transform=pose.translated_local(Vector3.UP*(crown+.003*sin(t*2.6)))
 tick_light(dt)
 head.advance(dt,t,focus,eyelids,mood,talk,pace,pulse)
 if job==Work.NAVIGATOR:
  var knot:=rig.get_bone_global_pose(chest_id).translated_local(Vector3(-.064,.122,-.015))
  var wind:=.09*sin(t*2.92)+pace*(.58+.12*sin(t*9.))
  tails.transform=knot.rotated_local(Vector3.RIGHT,wind)
 wave_weight=move_toward(wave_weight,1. if wave>0. and speed<.1 else 0.,dt*4.6)
 carry(dt,t)
 if wave_weight>0. and (not carrying or job==Work.NAVIGATOR):
  var wrist:=Vector3(.215,.655,.113)
  var pitch:=.542+.262*sin(t*11.)
  bind_hand(".L",wrist,Vector3(.482,.357,-.08),Vector3(cos(pitch),sin(pitch),.33),
   wave_weight,Vector3(-.48,.933,.482))
