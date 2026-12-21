# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Floor contact only. Local lights and sun shadows remain dynamic.
## One small, single-channel mask per deck instead of a decal per chair.
const SIZE:=256
const DENSITY:=16.
const ORIGIN:=Vector2.ONE*(SIZE*.5)
var fixed:=Image.create(SIZE,SIZE,false,Image.FORMAT_L8)
var texture:=ImageTexture.new()

func stamp(image:Image,box:AABB,floor_y:float) -> void:
 # Ignore painted markings, loose cables, overheads and the floor itself.
 if box.position.y>floor_y+.26 or box.end.y<floor_y+.055 or box.position.y<floor_y-.28:return
 var span:=Vector2(box.size.x,box.size.z)
 if maxf(span.x,span.y)>4. or minf(span.x,span.y)<.055:return
 var center:=box.get_center()
 var pixel:=ORIGIN+Vector2(center.x,center.z)*DENSITY
 # Inscribe the footprint to keep diagonal trim from stamping a square corner.
 var half:=(span*.39+Vector2.ONE*.055)*DENSITY
 var start:=Vector2i((pixel-half).floor())
 var end:=Vector2i((pixel+half).ceil())
 image.fill_rect(Rect2i(start,end-start).intersection(Rect2i(0,0,SIZE,SIZE)),Color.WHITE)

func refresh(finish:ShaderMaterial,props:Node3D=null) -> void:
 var mask:=fixed.duplicate() as Image
 if props:
  var inverse:=props.global_transform.affine_inverse()
  for part:MeshInstance3D in props.find_children("*","MeshInstance3D",true,false):
   # Original parts already delimit the footprint in both hulls.
   if part.get_meta(&"wayfarer_variant",&"")==&"wayfarer":continue
   stamp(mask,inverse*part.global_transform*part.get_aabb(),0.)
 mask.generate_mipmaps()
 if texture.get_width():texture.update(mask)
 else:
  texture.set_image(mask)
  finish.set_shader_parameter("contacts",texture)
