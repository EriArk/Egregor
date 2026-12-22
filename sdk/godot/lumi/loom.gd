# SPDX-License-Identifier: GPL-3.0-or-later
extends "form.gd"
## Character material, isolated from hulls and other Form users. UV is
## anchored before skinning so threads and grain cannot swim during gait.
enum { PLAIN, TWILL, LEATHER, BROCADE, CREST, MEMBRANE, ROPE, PATCH, GLASS }
static var textile:ShaderMaterial
var pattern:=PLAIN
var weave:=PackedVector2Array()

func vertex(p:Vector3,tint:Color,light:float,metal:float)->void:
 pos.append(p)
 normals.append(Vector3.ZERO)
 tint.a=pattern/8.
 palette.append(tint)
 weave.append(Vector2(p.x+.59*p.z,p.y-.34*p.z))
 effects.append(Vector2(light,metal))
 if rig:
  bones.append(joint);bones.append(second);bones.append(0);bones.append(0)
  weights.append(1.-blend);weights.append(blend);weights.append(0.);weights.append(0.)

func bake()->ArrayMesh:
 if not textile:
  textile=ShaderMaterial.new()
  textile.shader=preload("loom.gdshader")
 for i in normals.size():
  normals[i]=normals[i].normalized() if normals[i].length_squared()>0. else Vector3.UP
 var a:=[]
 a.resize(Mesh.ARRAY_MAX)
 a[Mesh.ARRAY_VERTEX]=pos;a[Mesh.ARRAY_NORMAL]=normals
 a[Mesh.ARRAY_TEX_UV]=weave
 a[Mesh.ARRAY_COLOR]=palette;a[Mesh.ARRAY_TEX_UV2]=effects
 a[Mesh.ARRAY_INDEX]=indices
 if rig:
  a[Mesh.ARRAY_BONES]=bones;a[Mesh.ARRAY_WEIGHTS]=weights
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 mesh.surface_set_material(0,textile)
 return mesh

## A curved taper with a parallel-transport frame. A line that goes from
## thin to broad to thin gives an eyelash, a curled finger or a crest.
func curve(a:Vector3,b:Vector3,c:Vector3,d:Vector3,r:Vector4,across:Vector3,ratio:float,col:Color,tip:Color,light:=0.,metal:=0.,rows:=12,n:=9)->void:
 var frame:=across
 for i in rows+1:
  var t:=float(i)/rows
  var u:=1.-t
  var centre:=a.bezier_interpolate(b,c,d,t)
  var along:=a.bezier_derivative(b,c,d,t).normalized()
  frame=frame.slide(along).normalized()
  if frame.is_zero_approx():frame=along.cross(Vector3.UP if absf(along.y)<.96 else Vector3.BACK).normalized()
  var width:=r.x*u*u*u+3.*u*t*(u*r.y+t*r.z)+r.w*t*t*t
  ring(centre,frame*width,frame.cross(along)*width*ratio,col.lerp(tip,t),n,light,metal)
  if i:join(n)
