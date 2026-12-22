# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Trim uses the part's own coordinates, baked before the deck is batched.
## UV is in metres, UV2 covers the panel extents, COLOR holds dye and cut.
const SHADER=preload("res://shaders/cabin_finish.gdshader")
const MASKS=preload("res://assets/cabin/finish-masks.png")
const VENEER=preload("res://assets/cabin/walnut-veneer.png")
enum Surface { FABRIC, HIDE, WOOD, ALLOY }
enum Cut { PLAIN, RIBBED, LINEN, TURNED, RUG, QUILT, LACQUER, TABLE, PAD, SLEEVE }
var stocks:Array[ShaderMaterial]=[]

func _init() -> void:
 for kind in Surface.size():
  var mat:=ShaderMaterial.new()
  mat.shader=SHADER
  mat.set_shader_parameter("kind",kind)
  mat.set_shader_parameter("grain",MASKS)
  mat.set_shader_parameter("veneer",VENEER)
  stocks.append(mat)

func pilot_dim(amount:float) -> void:
 stocks[Surface.HIDE].set_shader_parameter("pilot_dim",amount)

func owns(mat:Material) -> bool:
 return mat is ShaderMaterial and mat.shader==SHADER

# Faces are selected explicitly so the nap and machining marks stay aligned
# with the part when the chair tilts or the whole window bay is turned.
func apply(node:MeshInstance3D,kind:Surface,cut:=Cut.PLAIN,axes:=Vector2i(0,1)) -> MeshInstance3D:
 var original:StandardMaterial3D=node.material_override
 var dye:=original.albedo_color.srgb_to_linear()
 dye.a=float(cut)/16.
 var data:=node.mesh.surface_get_arrays(0)
 var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
 var box:=node.mesh.get_aabb()
 var origin:=box.get_center()
 var u:=axes.x;var v:=axes.y
 var size:=Vector2(box.size[u],box.size[v])
 assert(size.x>.0001 and size.y>.0001)
 var uv:=PackedVector2Array();uv.resize(vertices.size())
 var uv2:=PackedVector2Array();uv2.resize(vertices.size())
 var dye_map:=PackedColorArray();dye_map.resize(vertices.size());dye_map.fill(dye)
 var other:=3-u-v
 var sleeve:=cut==Cut.SLEEVE
 var unwrap:PackedVector2Array
 if sleeve:
  assert(node.mesh is CylinderMesh)
  unwrap=data[Mesh.ARRAY_TEX_UV]
 for i in vertices.size():
  var pos:=vertices[i]-origin
  var point:=Vector2(pos[u],pos[v])
  uv2[i]=point/size*2.
  if sleeve:
   # Along a pressure vessel, both grime and brushing wrap around the
   # circumference. The two ends of the UV seam share a complete tile.
   uv[i]=Vector2(unwrap[i].x*size.x*PI,pos.y)
   uv2[i].x=0.
   continue
  # Carry grain around the small rolled edges without a world projection.
  uv[i]=point+Vector2(.37,.64)*pos[other]
 data[Mesh.ARRAY_TANGENT]=null
 data[Mesh.ARRAY_TEX_UV]=uv;data[Mesh.ARRAY_TEX_UV2]=uv2;data[Mesh.ARRAY_COLOR]=dye_map
 var shaped:=ArrayMesh.new()
 shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 node.mesh=shaped;node.material_override=stocks[kind]
 return node
