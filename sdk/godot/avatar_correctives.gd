# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reuse the corrective shapes authored in the avatar's own animation clips.
## Retargeting and IK drive bones directly, bypassing AnimationPlayer tracks.
## Sample those tracks once, then match each joint independently to its poses.
const CLIPS:=["Step","Sit","Squat","Flex","Arms_Up","T_Pose","Twist","Wave"]
const SHAPES:={
 "upper_arm":["RaiseStart","RaiseLow","RaiseMid","RaiseHigh","CapMid","CapHigh","CapReach",
  "ReachStart","ReachLow","ReachMid","Reach","ReachDiagonalLow","ReachDiagonalHigh",
  "AxillaEarly","AxillaMid","AxillaBack","AxillaReach"],
 "forearm":["ElbowLow","ElbowHigh","ElbowSide"],
 "thigh":["HipMid","HipHigh","HipFold"]
}
var _rig:Skeleton3D
var _groups:Array=[]
var _cpu:=false
var _remaining:=0.0

class Channel:
 var instance:MeshInstance3D
 var proxy:Node
 var indices:PackedInt32Array

class Group:
 var joint:int
 var rest:Vector3
 var directions:PackedVector3Array
 var samples:Array[PackedFloat32Array]=[]
 var outputs:Array[Channel]=[]
 var weights:PackedFloat32Array
 var last:PackedFloat32Array
 var previous:=Vector3.ZERO

 func sample(clip:Animation,tracks:Dictionary,name:String,names:Array) -> void:
  if not tracks.has(name):return
  for fraction in [.06,.10,.14,.18,.22,.26,.31,.5]:
   var time:float=clip.length*fraction
   var axis:=clip.rotation_track_interpolate(tracks[name],time)*Vector3.UP
   var duplicate:=false
   for other in directions:
    if other.distance_squared_to(axis)<.0004:duplicate=true;break
   if duplicate:continue
   var pose:=PackedFloat32Array()
   for shape in names:
    var path:int=tracks.get(shape,-1)
    var value:=0.0
    if path>=0:
     if clip.track_get_type(path)==Animation.TYPE_BLEND_SHAPE:
      value=clip.blend_shape_track_interpolate(path,time)
     else:value=clip.value_track_interpolate(path,time)
    pose.append(clampf(value,0,1))
   directions.append(axis)
   samples.append(pose)

 func apply(axis:Vector3,cpu:bool) -> void:
  if previous.distance_squared_to(axis)<(.0009 if cpu else .000004) and axis.distance_squared_to(rest)>.000001:return
  previous=axis
  weights.fill(0.0)
  # Local bone direction excludes axial twist. Blend nearby native poses
  # continuously, fading out when the rig has no example for this direction.
  var total:=0.0
  var nearest:=INF
  for i in directions.size():
   var d:=axis.distance_squared_to(directions[i])
   nearest=minf(nearest,d)
   var influence:=1.0/((d+.001)*(d+.001))
   total+=influence
   if i>0:
    var pose:=samples[i]
    for j in pose.size():weights[j]+=pose[j]*influence
  var factor:=smoothstep(0,.003,axis.distance_squared_to(rest))*(1.0-smoothstep(.28,1.35,nearest))/total
  for j in weights.size():
   var value:=weights[j]*factor
   if cpu:value=snappedf(value,.05)
   if value<.004:value=0
   if value==last[j] or (value!=0 and absf(value-last[j])<.002):continue
   last[j]=value
   for channel in outputs:
    var index:=channel.indices[j]
    if index<0:continue
    if channel.proxy!=null:
     channel.proxy.values[index]=value
     channel.proxy.dirty=true
    else:channel.instance.set_blend_shape_value(index,value)

func bind(presenter:Node3D,rig:Skeleton3D) -> void:
 _rig=rig;_groups.clear();_remaining=0.0
 _fabric.clear();_legs.clear();reset_fabric()
 var player:AnimationPlayer=presenter.animation_player
 if not is_instance_valid(player):return
 var targets:Dictionary={}
 var meshes:Array=[]
 var proxies:Dictionary=presenter._cpu_correctives
 _cpu=not proxies.is_empty()
 for node in presenter.find_children("*","MeshInstance3D",true,false):
  var mesh:=node as MeshInstance3D
  if not mesh.mesh:continue
  var entry:Dictionary=proxies.get(mesh.get_instance_id(),{})
  var names:Array=entry.get("names",[])
  if entry.is_empty():
   for i in mesh.get_blend_shape_count():names.append(str(mesh.mesh.get_blend_shape_name(i)))
  if names.is_empty():continue
  var proxy:Node=entry.get("proxy")
  meshes.append([mesh,proxy,names])
  if proxy:targets[str(player.get_node(player.root_node).get_path_to(proxy))]=names
 if meshes.is_empty():return
 _bind_fabric(presenter,meshes)
 var library:Dictionary={}
 for id in CLIPS:
  if not player.has_animation(id):continue
  var clip:=player.get_animation(id)
  var tracks:Dictionary={}
  for i in clip.get_track_count():
   var path:=clip.track_get_path(i)
   if path.get_subname_count()!=1:continue
   var name:=str(path.get_subname(0))
   match clip.track_get_type(i):
    Animation.TYPE_ROTATION_3D,Animation.TYPE_BLEND_SHAPE:tracks[name]=i
    Animation.TYPE_VALUE:
     var names:Array=targets.get(str(path.get_concatenated_names()),[])
     if name.begins_with("morph_") and not names.is_empty():
      tracks[names[int(name.trim_prefix("morph_"))]]=i
  library[clip]=tracks
 for side:String in [".L",".R"]:
  for part:String in SHAPES:
   var name:=part+side
   var group:=Group.new()
   group.joint=rig.find_bone(name)
   if group.joint<0:continue
   var names:Array=[]
   for key in SHAPES[part]:names.append(key+side)
   for row in meshes:
    var channel:=Channel.new()
    channel.instance=row[0];channel.proxy=row[1]
    for shape in names:channel.indices.append(row[2].find(shape))
    if channel.indices.count(-1)!=names.size():group.outputs.append(channel)
   if group.outputs.is_empty():continue
   group.rest=rig.get_bone_rest(group.joint).basis.y.normalized()
   group.directions.append(group.rest)
   group.last.resize(names.size());group.last.fill(-1.0)
   group.weights.resize(names.size())
   group.samples.append(PackedFloat32Array())
   for clip in library:group.sample(clip,library[clip],name,names)
   if group.samples.size()>1:_groups.append(group)

## After the last solver. Use delta=0 for a one-off seated pose.
func apply(delta:=0.0) -> void:
 if not is_instance_valid(_rig):return
 if not _fabric.is_empty():_animate_fabric(delta)
 if _groups.is_empty():return
 if _cpu:
  _remaining-=delta
  if delta>0 and _remaining>.00001:return
  _remaining=.05
 for group:Group in _groups:
  group.apply(_rig.get_bone_pose_rotation(group.joint)*Vector3.UP,_cpu)

## Independent garment channels, evaluated once after locomotion and IK.
## The artist's vertex masks live in the pack, never on the avatar body.
const FABRIC:=["ClothLeft","ClothRight","ClothBack","ClothFront","ClothKneeL","ClothKneeR"]
var _fabric:Array[Channel]=[]
var _pivot:Node3D
var _last_frame:=Transform3D.IDENTITY
var _sampled:=false
var _offset:=Vector2.ZERO
var _velocity:=Vector2.ZERO
var _knees:=Vector2.ZERO
var _legs:Array[Vector2i]=[]

func reset_fabric() -> void:
 _sampled=false
 _offset=Vector2.ZERO
 _velocity=Vector2.ZERO
 _knees=Vector2.ZERO

func _bind_fabric(presenter:Node3D,meshes:Array) -> void:
 _pivot=presenter
 for row in meshes:
  if not row[2].has(FABRIC[0]):continue
  var channel:=Channel.new()
  channel.instance=row[0];channel.proxy=row[1]
  for name in FABRIC:channel.indices.append(row[2].find(name))
  if not channel.indices.has(-1):_fabric.append(channel)
 if _fabric.is_empty():return
 for side in [".L",".R"]:
  _legs.append(Vector2i(_rig.find_bone("thigh"+side),_rig.find_bone("shin"+side)))

func _animate_fabric(dt:float) -> void:
 var frame:=_pivot.global_transform
 var travel:=frame.origin-_last_frame.origin
 var basis:=frame.basis.orthonormalized()
 var snap:=not _sampled or dt<=0.0 or dt>.15 or travel.length_squared()>.64
 if snap:reset_fabric()
 else:
  var local:=basis.inverse()*travel/dt
  var yaw:=_last_frame.basis.z.signed_angle_to(basis.z,Vector3.UP)/dt
  var drag:=Vector2(-local.x*.29-clampf(yaw*.09,-.45,.45),-local.z*.29).limit_length()
  # Bounded spring steps keep the same response on a handheld at 30 Hz.
  var steps:=ceili(dt*120.0)
  var h:=dt/steps
  for i in steps:
   _velocity+=((drag-_offset)*125.0-_velocity*17.0)*h
   _offset+=_velocity*h
 _last_frame=frame
 _sampled=true
 for i in _legs.size():
  var leg:=_legs[i]
  if leg.x<0 or leg.y<0:continue
  var knee:=_rig.get_bone_global_pose(leg.y).origin-_rig.get_bone_global_pose(leg.x).origin
  var lift:=smoothstep(.045,.19,knee.z)
  _knees[i]=lift if snap else lerpf(_knees[i],lift,1.0-exp(-23.0*dt))
 var values:=[-_offset.x,_offset.x,-_offset.y,_offset.y,_knees.x,_knees.y]
 for channel in _fabric:
  for j in values.size():
   var index:=channel.indices[j]
   var value:=clampf(values[j],0.0,1.0)
   if value<.002:value=0
   if channel.proxy!=null:
    value=snappedf(value,.05)
    if is_equal_approx(channel.proxy.values[index],value):continue
    channel.proxy.values[index]=value
    channel.proxy.dirty=true
   else:channel.instance.set_blend_shape_value(index,value)
