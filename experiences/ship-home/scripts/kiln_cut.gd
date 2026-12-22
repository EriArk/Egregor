# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Continuous spiral road blasted into the caldera. Interior faces carry the
## walking surface. Mineral bands weather outwards without moving that surface.
const Plan=preload("res://scripts/kiln_plan.gd")
const U:=Vector3.UP
const BEDS:=["452f39","573637","914636","b75f3a","6d3f38","443644","51404c","d78348"]
var pen:=SurfaceTool.new()
var faces:=PackedVector3Array()

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,up:=false) -> void:
 var first:=true
 for tri in [[a,b,c],[a,c,d]]:
  var n:Vector3=(tri[2]-tri[0]).cross(tri[1]-tri[0])
  if n.length_squared()<.0000001:continue
  n=n.normalized()
  if (up and n.y<0) or (not up and n.dot(Plan.PIT-tri[0])<0):
   n=-n;tri.reverse()
  for pt:Vector3 in tri:
   pen.set_normal(n)
   pen.set_color(tint if first or up else tint.lightened(.024))
   pen.add_vertex(pt)
   faces.append(pt)
  first=false

func edge(row:int,a:Vector3,h:Vector3,i:int,j:int) -> Vector3:
 if j==0:return h
 if j==8:return a
 var aspect:=sin(i*.32+row*2.4+j*.36)
 var f:=(j+.37*aspect+.13*cos(i*2.98+j*.5))/8.
 var v:=h.lerp(a,f)
 var dir:=Vector3(Plan.PIT.x-v.x,0,Plan.PIT.z-v.z).normalized()
 return v+dir*minf(1.,a.y-h.y)*(.177+.125*cos(j*1.57)+.137*aspect+.063*sin(i*5.15))

func build(parent:Node3D,layer:int) -> void:
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 for row in range(1,4):
  var r:=5.+4.*row
  # Neighbouring bands share their boundary along the entire spiral.
  var seams:=PackedVector3Array()
  var stride:=BEDS.size()+1
  for i in Plan.STEPS+1:
   var top:=Plan.bench(row,r,i)
   var base:=Plan.bench(row-1,r,i)
   for j in stride:seams.append(edge(row,top,base,i,j))
  for i in Plan.STEPS:
   var a:=Plan.bench(row,r,i)
   var b:=Plan.bench(row,r,i+1)
   var c:=Plan.bench(row,r+4.,i+1)
   var d:=Plan.bench(row,r+4.,i)
   if a.y==0 and b.y==0:continue
   face(a,b,c,d,Color("ae7251").darkened(.035*sin(i*.65)),true)
   for j in 8:
    var color:=Color(BEDS[j]).lightened(.071*sin(row*6.3+i*.32+j*.51))
    var k:=i*stride+j
    face(seams[k],seams[k+stride],seams[k+stride+1],seams[k+1],color)
   if row==3:
    face(c,d,Vector3(d.x,-1.,d.z),Vector3(c.x,-1.,c.z),Color("653e39"))
   if i==Plan.STEPS-1:
    for j in row*4:
     var low:=U*(.9*j)
     face(b-low,c-low,c-low-U*.9,b-low-U*.9,Color(BEDS[j%8]))
 var surface:=MeshInstance3D.new()
 surface.name="Quarry benches"
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 mat.roughness=.97;mat.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
 pen.set_material(mat);pen.index();surface.mesh=pen.commit()
 parent.add_child(surface)
 var body:=StaticBody3D.new();body.collision_layer=layer;body.collision_mask=0
 var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(faces)
 var collider:=CollisionShape3D.new();collider.shape=shape
 body.add_child(collider);surface.add_child(body)
