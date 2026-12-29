# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://tools/pier03/village/bake.gd"
## Reuse Pier 03's typed stream reader. Each material carries its selector
## in UV2.x. Each artist-authored LOD is an index set on one opaque surface.

func pack(key:String, span:Array) -> bool:
 var src:=FileAccess.open("res://"+key+".bin",FileAccess.READ)
 if not src or src.get_32()!=0x334b4344:return false
 var points:=PackedVector3Array()
 var norms:=PackedVector3Array()
 var uv:=PackedVector2Array()
 var finish:=PackedVector2Array()
 var colors:=PackedColorArray()
 var groups:Array[PackedInt32Array]=[]
 for i in 6:groups.append(PackedInt32Array())
 for i in src.get_32():
  var channel:=src.get_32()
  var count:=src.get_32()
  var elems:=src.get_32()
  var start:=points.size()
  points.append_array(_read(src,TYPE_PACKED_VECTOR3_ARRAY,count,12))
  norms.append_array(_read(src,TYPE_PACKED_VECTOR3_ARRAY,count,12))
  uv.append_array(_read(src,TYPE_PACKED_VECTOR2_ARRAY,count,8))
  colors.append_array(_read(src,TYPE_PACKED_COLOR_ARRAY,count,16))
  var indices:=src.get_buffer(elems*4).to_int32_array()
  var group:=floori(channel/9.)
  for j in indices:groups[group].append(start+j)
  for j in count:finish.append(Vector2(channel%9,.5))
 if src.get_position()!=src.get_length():return false
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=norms
 arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=finish
 arrays[Mesh.ARRAY_COLOR]=colors
 var close:=groups[0]+groups[1]+groups[2]
 var middle:=groups[0]+groups[1]+groups[3]+groups[5]
 var far:=groups[0]+groups[3]+groups[4]
 arrays[Mesh.ARRAY_INDEX]=close
 var lods:={}
 if middle.size()<close.size():lods[.018]=middle
 if far.size()<middle.size():lods[.088]=far
 preload("silhouette.gd").trim(points,close,lods)
 var result:=ArrayMesh.new()
 result.resource_name="Island artisans · "+key
 if span:result.set_meta("span",Vector2(span[0],span[1]))
 result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
 var path:="res://out/"+key+".res"
 var uid:=("Egregore/village/v1/"+key).sha256_text().left(15).hex_to_int()
 print(key,"  ",close.size()/3," triangles; reduced ",lods.values().map(func(ids):return ids.size()/3))
 return result.get_surface_count()==1 and ResourceSaver.save(result,path,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(path,uid)==OK

func _initialize()->void:
 var plan:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://modules.json"))
 for key:String in plan:
  if not pack(key,plan[key]):
   push_error("Failed to pack "+key)
   quit(1)
   return
 quit()
