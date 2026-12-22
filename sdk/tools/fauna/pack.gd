# SPDX-License-Identifier: GPL-3.0-or-later
# Offline conversion of the five generated rigs. Only .scn files ship.
extends SceneTree

var factor:float
func transform_of(m:Array)->Transform3D:
 return Transform3D(Vector3(m[0],m[1],m[2]),Vector3(m[4],m[5],m[6]),Vector3(m[8],m[9],m[10]),Vector3(m[12],m[13],m[14])*factor)

func vectors(s:String,unit:float)->PackedVector3Array:
 var raw:=Marshalls.base64_to_raw(s).to_float32_array()
 var a:=PackedVector3Array()
 for k in range(0,raw.size(),3):a.append(Vector3(raw[k],raw[k+1],raw[k+2])*unit)
 return a

func surface(d:Dictionary)->ArrayMesh:
 var xyz:=vectors(d.pos,factor)
 var normals:=vectors(d.nrm,1.)
 var indices:=Marshalls.base64_to_raw(d.index).to_int32_array()
 var raw:=Marshalls.base64_to_raw(d.skinIndex)
 var weights:=Marshalls.base64_to_raw(d.skinWeight).to_float32_array()
 var tint:=Marshalls.base64_to_raw(d.tint).to_float32_array()
 var colors:=PackedColorArray()
 var joints:=PackedInt32Array()
 var uv:=PackedVector2Array()
 var box:=AABB(xyz[0],Vector3.ZERO)
 for p in xyz:box=box.expand(p)
 for i in range(0,indices.size(),3):
  var t:=indices[i];indices[i]=indices[i+2];indices[i+2]=t
 for i in range(0,raw.size(),2):joints.append(raw.decode_u16(i))
 for i in xyz.size():
  var p:Vector3=(xyz[i]-box.position)/box.size
  uv.append(Vector2(p.z,p.y))
  var c:=Color(tint[4*i],tint[4*i+1],tint[4*i+2])
  colors.append(c.linear_to_srgb())
 # Eye domes share the surface and are rigidly bound to the correct head.
 for e in d.eyes:
  assert(e.bone>=0)
  var eye:=Vector3(e.c[0],e.c[1],e.c[2])*factor
  for y in 7:
   var theta:=PI*y/6.
   var start:=xyz.size()
   for x in 10:
    var phi:=TAU*x/10.
    var n:=Vector3(sin(theta)*cos(phi),cos(theta),sin(theta)*sin(phi))
    xyz.append(eye+n*float(e.r)*factor*1.46)
    normals.append(n);colors.append(Color.WHITE);uv.append(Vector2(2.,n.y))
    joints.append_array(PackedInt32Array([int(e.bone),0,0,0]))
    weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
    if y==0:continue
    var a:=start+x;var b:=start+(x+1)%10
    indices.append_array(PackedInt32Array([a-10,a,b,b,b-10,a-10]))
 var arr:=[]
 arr.resize(Mesh.ARRAY_MAX)
 arr[Mesh.ARRAY_VERTEX]=xyz;arr[Mesh.ARRAY_NORMAL]=normals
 arr[Mesh.ARRAY_INDEX]=indices;arr[Mesh.ARRAY_COLOR]=colors
 arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_BONES]=joints;arr[Mesh.ARRAY_WEIGHTS]=weights
 var model:=ArrayMesh.new()
 model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
 return model

func clip_for(d:Dictionary,clip:Dictionary,action:String)->Animation:
 var anim:=Animation.new()
 anim.length=clip.duration
 anim.loop_mode=Animation.LOOP_LINEAR
 var count:int=clip.frames.size()
 for b in d.bones.size():
  var path:=NodePath(".:"+str(d.bones[b]))
  var pos:=anim.add_track(Animation.TYPE_POSITION_3D)
  var rot:=anim.add_track(Animation.TYPE_ROTATION_3D)
  var stretch:=anim.add_track(Animation.TYPE_SCALE_3D)
  for i in [pos,rot,stretch]:anim.track_set_path(i,path)
  for frame in count:
   var x:=transform_of(clip.frames[frame][b])
   var t:=anim.length*frame/count
   anim.position_track_insert_key(pos,t,x.origin)
   anim.rotation_track_insert_key(rot,t,x.basis.get_rotation_quaternion())
   anim.scale_track_insert_key(stretch,t,x.basis.get_scale())
 # Godot expects integer decimal precision. Rounding to zero places
 # previously collapsed sub-metre translations to a single key.
 anim.optimize(.00015,.001,5)
 # Validate positions and rotations at the original sample times.
 for b in d.bones.size():
  var path:=NodePath(".:"+str(d.bones[b]))
  var pos:=anim.find_track(path,Animation.TYPE_POSITION_3D)
  var rot:=anim.find_track(path,Animation.TYPE_ROTATION_3D)
  for frame in count:
   var expected:=transform_of(clip.frames[frame][b])
   var t:=anim.length*frame/count
   if pos<0 or rot<0 or expected.origin.distance_to(anim.position_track_interpolate(pos,t))>.001 \
     or expected.basis.get_rotation_quaternion().angle_to(anim.rotation_track_interpolate(rot,t))>.005:
    push_error("Lost motion for %s/%s/%s at sample %d"%[d.id,action,d.bones[b],frame])
    return null
 return anim

func save_animal(d:Dictionary,dir:String)->bool:
 factor=d.scale
 var root_bone:=Skeleton3D.new()
 root_bone.name="Body"
 root_bone.set_meta("pace",d.clips.move.stride*factor)
 var skin:=Skin.new()
 # Independent global frames are intentional. A rotated child of a breathing,
 # non-uniformly scaled parent cannot be faithfully represented by local TRS.
 for i in d.bones.size():
  var m:=transform_of(d.rest[i])
  var bone_index:=root_bone.add_bone(d.bones[i])
  assert(bone_index==i)
  root_bone.set_bone_rest(i,m)
  skin.add_bind(i,m.affine_inverse())
 root_bone.reset_bone_poses()
 var model:=MeshInstance3D.new()
 model.name="Surface";model.mesh=surface(d)
 model.skin=skin;model.skeleton=NodePath("..")
 model.extra_cull_margin=1.5
 root_bone.add_child(model);model.owner=root_bone
 var player:=AnimationPlayer.new()
 player.name="Gait"
 root_bone.add_child(player);player.owner=root_bone
 var lib:=AnimationLibrary.new()
 for k in d.clips:
  var clip:=clip_for(d,d.clips[k],k)
  if not clip:
   root_bone.free()
   return false
  lib.add_animation(k,clip)
 player.add_animation_library("",lib)
 var scene:=PackedScene.new()
 var result:=scene.pack(root_bone)
 if result==OK:result=ResourceSaver.save(scene,dir.path_join(d.id+".scn"),ResourceSaver.FLAG_COMPRESS)
 root_bone.free()
 return result==OK

func _initialize():
 var args:=OS.get_cmdline_user_args()
 var input:=FileAccess.open(args[0],FileAccess.READ)
 var count:=0
 while not input.eof_reached():
  var line:=input.get_line()
  if line.is_empty():continue
  var d:Dictionary=JSON.parse_string(line)
  if not save_animal(d,args[1]):quit(1);return
  print("PACKED ",d.id)
  count+=1
 quit(int(count!=5))
