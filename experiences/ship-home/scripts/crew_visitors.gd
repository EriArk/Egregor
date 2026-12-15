# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Local presentation only. Remotes have no physics, inventory, camera or input.
const Resident=preload("res://scripts/port_resident.gd")
const Presenter=preload("res://addons/avatar/avatar_presenter.gd")
const Motion=preload("res://addons/avatar/avatar_locomotion.gd")
const TONES=[Color("70dbcb"),Color("f5c77a"),Color("afa5de"),Color("73b3d7")]
var bridge
var h
var net
var actors:={}
var pending:=""
var tag:=""
var serial:=0
var retry_at:=0

func setup(owner):
 bridge=owner;net=owner.net;h=owner.h

func bind_client():
 h.avatar_client.recipe_resolved.connect(_resolved)
 h.avatar_client.recipe_failed.connect(_failed)

func clear():
 for id in actors.keys():_drop(id)
 pending="";tag=""

func _drop(id):
 var root=actors[id].root
 root.hide();root.queue_free();actors.erase(id)
 if id==pending:pending="";tag=""

func _spawn(id:String,shore:bool):
 var root=Node3D.new()
 var parent=h if shore else h.cabin
 parent.add_child(root)
 var label=Label3D.new();root.add_child(label)
 label.text=str(net.members.get(id,"Crew")).replace("\n"," ").left(20)
 label.position.y=1.56;label.pixel_size=.003;label.font_size=30;label.outline_size=9
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.visibility_range_end=22
 var index=posmod(net.members.keys().find(id),4)
 label.modulate=TONES[index]
 var avatar=Node3D.new();root.add_child(avatar)
 Resident.dress(avatar,["OldClassy_Male","Casual_Female","Kimono_Female","Casual_Female"][index],TONES[index],1.43)
 actors[id]={"root":root,"body":avatar,"label":label,"shore":shore,"motion":null,"player":avatar.find_child("AnimationPlayer",true,false),
 "rig":avatar.find_children("*","Skeleton3D",true,false)[0],"sit":-1,"recipe":{},"fresh":true}

func _resolved(key:String,descriptor:Dictionary):
 if key!=tag or not tag or not actors.has(pending):return
 var id=pending
 pending="";tag=""
 var actor=actors[id]
 if actor.recipe!=bridge.details.get(id,{}).get("recipe",{}):return
 var model=Presenter.from_descriptor(descriptor)
 if not model:return
 actor.root.add_child(model)
 model.scale=Vector3.ONE*(ShipWalker.AVATAR_EYE_HEIGHT/maxf(.5,model.eye_height))
 var motion=Motion.new();model.add_child(motion)
 motion.compact_stride=true;motion.balance_joints=true
 if not motion.bind(model):
  model.queue_free();return
 actor.body.hide();actor.body.queue_free();actor.body=model;actor.motion=motion
 actor.rig=model.find_children("*","Skeleton3D",true,false)[0]
 actor.sit=-1

func _failed(key:String,_message:String):
 if tag==key:tag="";pending=""

func _appearance(id,actor):
 var client=h.avatar_client
 if pending or not client.recipe_supported or client.resolving_key or Time.get_ticks_msec()<retry_at or h.fitting.active:return
 var recipe=bridge.details.get(id,{}).get("recipe",{})
 if recipe.is_empty() or actor.recipe==recipe:return
 serial+=1
 var key="crew/"+str(serial)
 if client.resolve_recipe(recipe,key):
  pending=id;tag=key;actor.recipe=recipe;retry_at=Time.get_ticks_msec()+1100

func _animate(actor,sitting:int,speed:float,dt:float,airborne:bool):
 if actor.sit!=sitting:
  actor.sit=sitting;actor.body.position=Vector3.ZERO
  actor.label.position.y=1.46 if sitting else 1.59
  if sitting:
   var rig:Skeleton3D=actor.rig
   var hip=rig.find_bone("Hips")
   if is_instance_valid(actor.motion):
    actor.motion.pose_at_rest("Sitting_Idle")
    var pose=preload("res://scripts/pilot_pose.gd").new()
    pose.bind(rig);hip=pose.bones["pelvis"]
   else:
    var player=actor.player
    player.play("SitDown");player.seek(player.get_animation("SitDown").length,true);player.pause()
   if hip>=0:
    var offset=actor.root.to_local(rig.to_global(rig.get_bone_global_pose(hip).origin))
    actor.body.position=Vector3(0,.07,.025)-offset
   actor.label.position.y=1.03 if is_instance_valid(actor.motion) else 1.32
 if sitting:return
 if is_instance_valid(actor.motion):
  actor.motion.advance(dt,speed,true,false,not airborne)
 else:
  var clip="Walk" if speed>.12 else "Idle"
  if actor.player.current_animation!=clip:actor.player.play(clip,.14)

func step(dt:float):
 var present={}
 for id in net.poses:
  var packet=net.poses[id]
  if packet.size()!=14 or not net.members.has(id):continue
  var p=packet[13]
  if p[0]==bridge.ABSENT:continue
  var shore=p[0]==bridge.SHORE or (p[0]==bridge.LOCK and p[2]<(h.Art.LOWER_Y+h.flight.GROUND_Y)*.5)
  if shore!=h.viewing_exterior or (shore and (h.fold_space or int(p[8])!=h.visit_berth())):continue
  var pos=Vector3(p[1],p[2],p[3])
  var yaw:float=p[5]
  var sit=int(p[7])
  if sit==1:
   if id!=net.host:continue
   pos=h.art.helm_root.to_global(Vector3(0,.55,.38));yaw=PI
  elif sit in [2,3]:
   if bridge.crew.seats.size()<sit-1 or bridge.crew.roles[sit-1]!=id:continue
   var chair=bridge.crew.seats[sit-2]
   pos=chair.get_node("Seat").global_position;yaw=chair.rotation.y+PI
  if shore and pos.distance_squared_to(h.walker.position)>150.*150.:continue
  present[id]=true
  if actors.has(id) and actors[id].shore!=shore:_drop(id)
  if not actors.has(id):_spawn(id,shore)
  var actor=actors[id]
  _appearance(id,actor)
  var node:Node3D=actor.root
  var snap=actor.fresh or actor.sit!=sit or node.position.distance_squared_to(pos)>9.
  var alpha=1. if snap else 1.-exp(-dt*15.)
  node.position=node.position.lerp(pos,alpha)
  node.rotation.y=lerp_angle(node.rotation.y,yaw,alpha)
  actor.fresh=false
  _animate(actor,sit,p[6],dt,bool(p[4]))
 for id in actors.keys():
  if not present.has(id):_drop(id)
