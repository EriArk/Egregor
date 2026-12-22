# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run in the temporary project containing the streams from make.py.
## One indexed surface per house. The material selector occupies UV2.x,
## so the trim, shutters, flowers and roof require one draw at every LOD.
func _read(src:FileAccess,kind:int,n:int,stride:int)->Variant:
 var bytes:=PackedByteArray()
 bytes.resize(8)
 bytes.encode_u32(0,kind)
 bytes.encode_u32(4,n)
 bytes.append_array(src.get_buffer(n*stride))
 return bytes_to_var(bytes)

func bake(key:String)->void:
 var src:=FileAccess.open("res://"+key+".bin",FileAccess.READ)
 assert(src and src.get_32()==0x334b4344)
 var points:=PackedVector3Array()
 var norms:=PackedVector3Array()
 var uv:=PackedVector2Array()
 var atlas:=PackedVector2Array()
 var colors:=PackedColorArray()
 var index:=PackedInt32Array()
 for i in src.get_32():
  var material:=src.get_32()
  var count:=src.get_32()
  var elems:=src.get_32()
  var start:=points.size()
  points.append_array(_read(src,TYPE_PACKED_VECTOR3_ARRAY,count,12))
  norms.append_array(_read(src,TYPE_PACKED_VECTOR3_ARRAY,count,12))
  uv.append_array(_read(src,TYPE_PACKED_VECTOR2_ARRAY,count,8))
  colors.append_array(_read(src,TYPE_PACKED_COLOR_ARRAY,count,16))
  var indices:=src.get_buffer(elems*4).to_int32_array()
  for j in indices:index.append(start+j)
  for j in count:atlas.append(Vector2(material,.5))
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=norms
 arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=atlas
 arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=index
 var builder:=ImporterMesh.new()
 builder.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays)
 builder.generate_lods(53.,26.,[])
 var lods:={}
 var counts=[index.size()/3]
 for j in mini(5,builder.get_surface_lod_count(0)):
  var reduced:=builder.get_surface_lod_indices(0,j)
  if reduced.size()*8<index.size() and j==0:break
  lods[(.011 if key=="arrival" else .0049)*pow(2.42,j)]=reduced
  counts.append(reduced.size()/3)
 var result:=ArrayMesh.new()
 result.resource_name="Echo Orchard · "+key
 result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,builder.get_surface_arrays(0),[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
 var path:="res://"+key+".res"
 var uid:=("Pier03/village/"+key).sha256_text().left(15).hex_to_int()
 if ResourceSaver.save(result,path,ResourceSaver.FLAG_COMPRESS)!=OK or ResourceSaver.set_uid(path,uid)!=OK:
  push_error("Could not pack "+path);quit(1);return
 print(key," ",counts)

func _initialize()->void:
 for i in 6:bake("plot%d"%i)
 for part:String in ["arrival","summit","road"]:bake(part)
 quit()
