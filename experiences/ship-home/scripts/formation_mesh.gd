# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const U:=Vector3.UP
const Target=preload("res://scripts/scan_target.gd")
var plan
var pen:=SurfaceTool.new()
var count:=0
var faces:=PackedVector3Array()
var random:=RandomNumberGenerator.new()

func vertex(p:Vector3,c:Color,uv:=Vector2.ZERO) -> void:
 pen.set_color(c.srgb_to_linear());pen.set_uv(uv);pen.add_vertex(p);count+=1

func join_rows(prev:PackedVector3Array,row:PackedVector3Array,wrap:bool,solid:bool,previous_start:=-1) -> void:
 if prev.is_empty():return
 var n:=row.size()
 for i in (n if wrap else n-1):
  var j:=(i+1)%n
  var head:=count-2*n if previous_start<0 else previous_start
  var a:=head+i;var b:=head+j
  var tail:=count-n
  for idx in [a,b,tail+i,b,tail+j,tail+i]:pen.add_index(idx)
  if solid:faces.append_array(PackedVector3Array([prev[i],prev[j],row[i],prev[j],row[j],row[i]]))

func tube(path:Array,radii:Array,low:Color,high:Color,n:=7,glow:=0.,solid:=false) -> void:
 var last:=PackedVector3Array()
 var side:=Vector3.RIGHT
 for i in path.size():
  var axis:Vector3=(path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
  if absf(axis.dot(side))>.975:side=Vector3.FORWARD
  var front:=axis.cross(side).normalized()
  side=front.cross(axis)
  var row:=PackedVector3Array()
  var t:=float(i)/(path.size()-1)
  for j in n:
   var a:=TAU*j/n
   var radial:=side*cos(a)+front*sin(a)
   var tone:=low.lerp(high,t).darkened(.16+.12*cos(a*4.)-.12*radial.y)
   var point:Vector3=path[i]+radial*radii[i]*(1.+.091*sin(j*2.31+i*.6))
   row.append(point);vertex(point,tone,Vector2(0.,t*glow))
  join_rows(last,row,true,solid);last=row

func fan(a:float) -> Vector3:return Vector3(cos(a),0.,sin(a))

func finish_mesh(layer:int,mat:Material,visibility_end:=0.) -> ArrayMesh:
 pen.set_material(mat)
 var model:=MeshInstance3D.new()
 model.visibility_range_end=visibility_end
 model.mesh=pen.commit();model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 plan.frame.add_child(model)
 var body:=StaticBody3D.new()
 body.collision_layer=layer;body.collision_mask=0
 var surface:=ConcavePolygonShape3D.new()
 surface.backface_collision=true;surface.set_faces(faces)
 var wall:=CollisionShape3D.new();wall.shape=surface
 body.add_child(wall);plan.frame.add_child(body)
 return model.mesh
