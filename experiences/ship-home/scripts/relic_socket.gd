# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The index identifies a station in m.nodes. Circuit order belongs to the machine.
const Masonry=preload("res://scripts/relic_masonry.gd")
const U:=Vector3.UP

static func center(m,i:int) -> Vector3:
 return m.nodes[i].p+U*3.39

# Shared with the static batch. In particular, the halo is a faceted tube
# with an uneven section. The central cartridge is solid on both faces.
static func glyph(art:Masonry,p:Vector3,side:Vector3,id:int,c:Color) -> void:
 if id==1:art.arc(p,side,U,.7,0.,TAU,.086,c,1.65)
 else:
  for x in [-1.,1.]:
   for y in [-1.,1.]:art.rod(p+side*.56*x,p+U*.86*y,.1,.1,c,false,1.45)
 # A 40 cm contact with a recessed band stays legible on handheld screens.
 var face:=Basis(side,U,side.cross(U))
 art.block(p,Vector3(.44,.44,.11),Masonry.BRONZE,false,.22,face)
 art.block(p,Vector3(.34,.34,.16),c,false,1.5,face)
 art.block(p,Vector3(.14,.14,.2),Color("fff0bd"),false,1.75,face)

# Keep only CPU positions and indices, local to this machine's lifetime.
# No scene or collision body is needed, even before the frame is mounted.
static func _surface(m,i:int) -> Array:
 var key:=StringName("_relic_socket_%d"%i)
 if m.has_meta(key):return m.get_meta(key)
 var art:=Masonry.new()
 art.pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 var d:Vector3=m.nodes[i-1].p.direction_to(m.nodes[i].p)
 glyph(art,center(m,i),d.cross(U),m.nodes[i].glyph,Color.WHITE)
 var arrays:=art.pen.commit_to_arrays()
 var surface:=[arrays[Mesh.ARRAY_VERTEX],arrays[Mesh.ARRAY_INDEX]]
 m.set_meta(key,surface)
 return surface

static func hit(m,i:int,origin:Vector3,direction:Vector3,reach:float) -> float:
 if i<=0 or i>=m.nodes.size() or m.nodes[i].glyph<0:return -1.
 if not origin.is_finite() or not direction.is_normalized() or not is_finite(reach) or reach<=0.:return -1.
 # Both outlines lie inside one metre. Only the actual triangles accept a hit.
 var delta:=center(m,i)-origin
 var along:=clampf(delta.dot(direction),0.,reach)
 if (delta-direction*along).length_squared()>1.:return -1.
 var surface:=_surface(m,i)
 var vertices:PackedVector3Array=surface[0]
 var indices:PackedInt32Array=surface[1]
 var nearest:=-1.
 for j in range(0,indices.size(),3):
  var point=Geometry3D.ray_intersects_triangle(origin,direction,
   vertices[indices[j]],vertices[indices[j+1]],vertices[indices[j+2]])
  if point==null:continue
  var distance:=origin.distance_to(point)
  if distance<=reach and (nearest<0. or distance<nearest):nearest=distance
 return nearest
