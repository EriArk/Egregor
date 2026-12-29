# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A local contact and canopy atlas. Red under the street, green on top
## of it, blue for roofs, alpha for canvas and foliage. Both shaders use
## the same local bounds. The clock moves the projection, never the data.
const SIZE := Vector2i(160,96)
const START := Vector2(4.,-14.)
const SCALE := 4.
var values := PackedByteArray()
var shade := ShaderMaterial.new()

func _init() -> void:
 values.resize(SIZE.x*SIZE.y*4)

func stamp(point:Vector2,radii:Vector2,fade:float,weight:=1.,layer:=0) -> void:
 var p:=(point-START)*SCALE
 var r:=radii*SCALE
 var border:=fade*SCALE
 var low:=Vector2i((p-r-Vector2.ONE*border).floor()).max(Vector2i.ONE)
 var high:=Vector2i((p+r+Vector2.ONE*border).ceil()).min(SIZE-Vector2i.ONE)
 for z in range(low.y,high.y):
  var dy:=maxf(0.,absf(z+.5-p.y)-r.y)
  for x in range(low.x,high.x):
   var dx:=maxf(0.,absf(x+.5-p.x)-r.x)
   var opacity:=weight*(1.-smoothstep(0.,border,sqrt(dx*dx+dy*dy)))
   var i:=(z*SIZE.x+x)*4+layer
   values[i]=maxi(values[i],roundi(opacity*255.))

func finish(parent:Node3D,surface:ShaderMaterial,ground:PackedVector3Array) -> void:
 var img:=Image.create_from_data(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8,values)
 var tex:=ImageTexture.create_from_image(img)
 surface.set_shader_parameter("contacts",tex)
 surface.set_shader_parameter("from_world",parent.global_transform.affine_inverse())
 shade.shader=preload("contact.gdshader")
 shade.set_shader_parameter("contacts",tex)
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=ground
 var draw:=MeshInstance3D.new()
 draw.name="Contact"
 draw.mesh=ArrayMesh.new()
 draw.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 draw.material_override=shade
 draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 # The visible landscape is a little below the raw collision lattice.
 draw.position.y=.012-preload("res://scripts/atlas_coast.gd").GAP
 draw.visibility_range_end=83.
 parent.add_child(draw)
