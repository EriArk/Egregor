# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Opt-in Lumi actor. The caller owns identity, position and simulation tick.
## Add to the scene, call configure once, then step with speed in metres/s.
const Rig=preload("skeleton.gd")
const Look=preload("crest.gd")
const Wardrobe=preload("wardrobe.gd")
const Motion=preload("../avatar_locomotion.gd")
const Instruments=preload("instruments.gd")
const IK=preload("../limb_ik.gd")
enum Lineage { ASTRA, MARE, LUMEN }
enum Work { NAVIGATOR, MERCHANT, KEEPER }
enum Phrase { CALL, REPLY }
# A short pair and a sustained note. The inverse cadence confirms reception.
const FLASHES=[[Vector2(0.,.19),Vector2(.32,.51),Vector2(.66,1.11)],
 [Vector2(0.,.45),Vector2(.6,.79),Vector2(.92,1.11)]]
static var wardrobe:={}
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
var instrument:Instruments
var tails:MeshInstance3D
var carrying:=false
var hold:=0.
var watch:=Vector3.INF
var phase:=0.
var head_id:int
var chest_id:int

func _init()->void:
 # Own every node even if configuration fails or the caller cancels a spawn.
 add_child(ground)
 add_child(rig)
 rig.add_child(outfit)
 add_child(head)
 add_child(motion)

func configure(lineage:int,work:int,seed_id:="")->bool:
 if not is_inside_tree() or branch!=-1 or lineage<0 or lineage>=Lineage.size() or work<0 or work>=Work.size():return false
 branch=lineage
 phase=float((seed_id+str(lineage)).hash()&65535)/65536.*TAU
 next_blink=1.6+phase*.39
 if not shadow_mesh:
  shadow_mesh=PlaneMesh.new()
  shadow_mesh.size=Vector2(.73,.49)
  var mat:=ShaderMaterial.new()
  mat.shader=preload("../fauna/shadow.gdshader")
  shadow_mesh.material=mat
 ground.mesh=shadow_mesh
 ground.position.y=.016
 ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 head.name="Expression"
 head.build(branch);head.phase=phase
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
 wave=0.
 wave_weight=0.
 var key:=Vector2i(branch,job)
 if not wardrobe.has(key):wardrobe[key]=Wardrobe.new().suit(rig,branch,job)
 outfit.mesh=wardrobe[key]
 if not tails and work==Work.NAVIGATOR:
  tails=MeshInstance3D.new()
  tails.mesh=Wardrobe.scarf_tails()
  tails.name="Pennant"
  add_child(tails)
 if tails:tails.visible=work==Work.NAVIGATOR
 if instrument:instrument.free()
 instrument=Instruments.new()
 instrument.build(job)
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
 pulse=0.
 if phrase<0 or phrase>=FLASHES.size():return
 elapsed+=dt
 for window:Vector2 in FLASHES[phrase]:
  if elapsed>=window.x and elapsed<=window.y:
   pulse=smoothstep(0.,.075,minf(elapsed-window.x,window.y-elapsed))
 if elapsed>=1.11:phrase=-1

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
 # Keep a filled case level and clear of both the waist and the chin.
 var origin:=pose.origin+Vector3(0.,.009 if job==0 else -.035 if job==1 else -.015,.189)
 origin.y+=.004*sin(2.47*t)-.105*(1.-weight)
 if job==Work.NAVIGATOR:origin.x-=.094*wave_weight
 instrument.position=origin
 instrument.rotation=Vector3(-.16 if job==0 else .0,.12*focus.x,0.)
 var bearing:=t*.28
 if job==Work.NAVIGATOR and watch.is_finite():
  var target:=instrument.to_local(watch)
  bearing=atan2(target.x,target.z)
 instrument.advance(t,dt,bearing,head.energy)
 for i in 2:
  var s:=1. if i==1 else -1.
  var tip:=instrument.transform*instrument.handles[i]
  var palm:=Vector3(-.53*s,.36,.78).normalized()
  var arm_weight:=weight*(1.-wave_weight) if i and job==Work.NAVIGATOR else weight
  bind_hand(".L" if i else ".R",tip-palm*.047,pose.origin+Vector3(.345*s,-.235,.03),palm,arm_weight)

func bind_hand(side:String,target:Vector3,pole:Vector3,direction:Vector3,weight:float)->void:
 var a:int=ik.bones["upper_arm"+side]
 var b:int=ik.bones["forearm"+side]
 var hand:int=ik.bones["hand"+side]
 var start:=ik.point(hand)
 ik.reach(a,b,hand,to_global(start.lerp(target,weight)),global_basis*(pole-ik.point(a)))
 var wrist:=rig.get_bone_global_pose(hand).basis
 var goal:=Quaternion(wrist.y.normalized(),direction.normalized())*wrist.get_rotation_quaternion()
 var local:=rig.get_bone_global_pose(b).basis.get_rotation_quaternion().inverse()*goal
 rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand).slerp(local,weight).normalized())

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
 var tilt:=Vector3(-focus.y*.62+.025*sin(t*2.)-.085*mood.y+.09*mood.z,focus.x*.72,.028*sin(t*1.76)+.134*mood.y)
 tilt.x+=.24*pow(sin(nod*PI/.67),2.)
 var rest:=rig.get_bone_pose_rotation(head_id)
 rig.set_bone_pose_rotation(head_id,rest*Quaternion.from_euler(tilt))
 var pose:=rig.get_bone_global_pose(head_id)
 head.transform=pose.translated_local(Vector3.UP*(.133+.003*sin(t*2.6)))
 tick_light(dt)
 head.advance(dt,t,focus,eyelids,mood,talk,pace,pulse)
 if job==Work.NAVIGATOR:
  var knot:=rig.get_bone_global_pose(chest_id).translated_local(Vector3(-.068,.103,-.015))
  var wind:=.09*sin(t*2.92)+pace*(.58+.12*sin(t*9.))
  tails.transform=knot.rotated_local(Vector3.RIGHT,wind)
 wave_weight=move_toward(wave_weight,1. if wave>0. and speed<.1 else 0.,dt*4.6)
 carry(dt,t)
 if wave_weight>0. and (not carrying or job==Work.NAVIGATOR):
  var wrist:=Vector3(.296,.664,.095)
  bind_hand(".L",wrist,Vector3(.36,.41,0.),Vector3(.56*sin(t*13.),1.,.18),wave_weight)
