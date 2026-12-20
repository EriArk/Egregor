# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A loft is a run of elliptical stations. All the different colours on
## one rigid part share the same indexed surface. The moving arms use the
## same tool, binding their cross sections to a single lightweight rig.
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var colours:=PackedColorArray()
var indices:=PackedInt32Array()
var joints:=PackedInt32Array()
var weights:=PackedFloat32Array()

func loft(rows:Array,paint:Color,sides:=16,axis:=Vector3.BACK,bone:=-1):
 var u:=Vector3.RIGHT
 if absf(axis.x)>.8:u=Vector3.BACK
 var v:=axis.cross(u).normalized()
 u=v.cross(axis)
 var start:=points.size()
 var ring:=PackedVector2Array()
 for j in sides:ring.append(Vector2.from_angle(TAU*j/sides))
 var rays:=PackedVector3Array()
 for i in rows.size():
  # [x,y,z, width radius, height radius, optional enamel, optional bone]
  var r:Array=rows[i]
  var c:=Vector3(r[0],r[1],r[2])
  var x:=u*maxf(.0001,r[3]);var y:=v*maxf(.0001,r[4])
  for j in sides:
   var a:=ring[j]
   points.append(c+x*a.x+y*a.y)
   rays.append(y*a.x-x*a.y)
   colours.append(r[5] if r.size()>5 else paint)
   if bone>=0:
    joints.append(r[6] if r.size()>6 else bone)
    var neighbour:float=r[7] if r.size()>7 else 0.
    joints.append(int(r[6])+1 if neighbour>0 else 0);joints.append(0);joints.append(0)
    weights.append(1.-neighbour);weights.append(neighbour);weights.append(0.);weights.append(0.)
   if i:
    var p:=start+i*sides+j
    var q:=start+i*sides+(j+1)%sides
    indices.append(p-sides);indices.append(p);indices.append(q-sides)
    indices.append(q-sides);indices.append(p);indices.append(q)
 for i in rays.size():
  var p:=start+i
  var a:Vector3=(points[p]-points[p-sides]).normalized() if i>=sides else Vector3.ZERO
  var b:Vector3=(points[p+sides]-points[p]).normalized() if i+sides<rays.size() else Vector3.ZERO
  var n:=rays[i].cross(a+b).normalized()
  normals.append(n if n.length_squared()>.5 else axis)

func dome(at:Vector3,radii:Vector3,paint:Color,rings:=6,sides:=12):
 var rows:=[]
 for i in rings+1:
  var a:float=PI*(i/float(rings)-.5)
  rows.append([at.x,at.y,at.z+radii.z*sin(a),radii.x*cos(a),radii.y*cos(a)])
 loft(rows,paint,sides)

func pipe(a:Vector3,b:Vector3,r:float,shade:Color,end:=-1.,sides:=12):
 var d:=(b-a).normalized()
 if end<0:end=r
 var p:=a.lerp(b,.14);var q:=a.lerp(b,.86)
 loft([[a.x,a.y,a.z,.0,.0],[p.x,p.y,p.z,r,r],[q.x,q.y,q.z,end,end],[b.x,b.y,b.z,.0,.0]],shade,sides,d)

func draw_on(parent:Node3D,id:String,finish:Material)->MeshInstance3D:
 var mesh:=ArrayMesh.new()
 var attr:=[]
 attr.resize(Mesh.ARRAY_MAX)
 attr[Mesh.ARRAY_VERTEX]=points
 attr[Mesh.ARRAY_NORMAL]=normals
 attr[Mesh.ARRAY_COLOR]=colours
 attr[Mesh.ARRAY_INDEX]=indices
 if not joints.is_empty():
  attr[Mesh.ARRAY_BONES]=joints
  attr[Mesh.ARRAY_WEIGHTS]=weights
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,attr)
 var item:=MeshInstance3D.new()
 item.name=id;item.mesh=mesh;item.material_override=finish
 parent.add_child(item)
 return item

static func lacquer(metal:=.24,roughness:=.32,light:=0.)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true
 m.vertex_color_is_srgb=true
 m.metallic=metal;m.roughness=roughness
 m.emission_enabled=light>0.
 if m.emission_enabled:
  m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
  m.emission=Color.WHITE
  m.emission_energy_multiplier=light
 return m
