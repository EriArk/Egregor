# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lofted rings for clothing, tools and living ornaments. A single indexed
## surface carries tint, metal and bioluminescence, plus optional skin weights.
const SURFACE=preload("surface.gdshader")
static var lit:ShaderMaterial
var pos:=PackedVector3Array()
var normals:=PackedVector3Array()
var palette:=PackedColorArray()
var effects:=PackedVector2Array()
var indices:=PackedInt32Array()
var bones:=PackedInt32Array()
var weights:=PackedFloat32Array()
var rig:Skeleton3D
var joint:=0
var second:=0
var blend:=0.

func bind(label:String,other:="",mix:=0.)->void:
 joint=rig.find_bone(label)
 second=joint if other.is_empty() else rig.find_bone(other)
 blend=mix
 assert(joint>=0 and second>=0)

func vertex(p:Vector3,tint:Color,light:float,metal:float)->void:
 pos.append(p)
 normals.append(Vector3.ZERO)
 palette.append(tint.srgb_to_linear())
 effects.append(Vector2(light,metal))
 if rig:
  bones.append_array(PackedInt32Array([joint,second,0,0]))
  weights.append_array(PackedFloat32Array([1.-blend,blend,0.,0.]))

func tri(a:int,b:int,c:int)->void:
 var n:=(pos[c]-pos[a]).cross(pos[b]-pos[a])
 if n.length_squared()<1.e-22:return
 indices.append(a);indices.append(b);indices.append(c)
 normals[a]+=n;normals[b]+=n;normals[c]+=n

func join(count:int,loop:=true,reverse:=false)->void:
 var base:=pos.size()-count*2
 for i in count if loop else count-1:
  var a:=base+i
  var b:=base+(i+1)%count
  if reverse:
   tri(a,b,a+count);tri(b,b+count,a+count)
  else:
   tri(a,a+count,b);tri(b,a+count,b+count)

func ring(p:Vector3,x:Vector3,z:Vector3,col:Color,segments:int,light:=0.,metal:=0.,square:=1.)->void:
 for i in segments:
  var a:=TAU*i/segments
  var u:=sin(a);var v:=cos(a)
  if square!=1.:
   u=signf(u)*pow(absf(u),square);v=signf(v)*pow(absf(v),square)
  vertex(p+x*u+z*v,col,light,metal)

func oval(p:Vector3,r:Vector3,col:Color,light:=0.,metal:=0.,basis:=Basis.IDENTITY,n:=12)->void:
 var rows:=maxi(5,n/2)
 for j in rows+1:
  var a:=PI*(float(j)/rows-.5)
  var w:=maxf(.001,cos(a))
  ring(p+basis.y*sin(a)*r.y,basis.x*w*r.x,basis.z*w*r.z,col,n,light,metal)
  if j:join(n)

func pipe(line:PackedVector3Array,r:float,col:Color,light:=0.,metal:=0.,n:=7,loop:=false)->void:
 var x:=Vector3.ZERO
 for i in line.size():
  var a:=line[i-1] if i or loop else line[i]
  var b:=line[(i+1)%line.size()] if i+1<line.size() or loop else line[i]
  var axis:=(b-a).normalized()
  x=x.slide(axis).normalized()
  if x.is_zero_approx():x=axis.cross(Vector3.BACK if absf(axis.z)<.85 else Vector3.RIGHT).normalized()
  ring(line[i],x*r,x.cross(axis)*r,col,n,light,metal)
  if i:join(n)
 if loop:
  var base:=pos.size()-n*line.size()
  for i in n:
   var a:=base+i
   var b:=base+(i+1)%n
   var k:=n*(line.size()-1)
   tri(a+k,a,b+k);tri(b+k,a,b)

func hoop(p:Vector3,x:Vector3,z:Vector3,r:float,col:Color,light:=0.,metal:=0.,n:=32)->void:
 var line:=PackedVector3Array()
 for i in n:
  var a:=TAU*i/n
  line.append(p+x*cos(a)+z*sin(a))
 pipe(line,r,col,light,metal,6,true)

func box(p:Vector3,r:Vector3,col:Color,metal:=0.,basis:=Basis.IDENTITY)->void:
 for j in 6:
  var y:float=[-1.,-.985,-.8,.8,.985,1.][j]
  var k:float=[.003,.86,1.,1.,.86,.003][j]
  ring(p+basis.y*r.y*y,basis.x*k*r.x,basis.z*k*r.z,col,16,0.,metal,.33)
  if j:join(16)

func bake()->ArrayMesh:
 if not lit:
  lit=ShaderMaterial.new()
  lit.shader=SURFACE
 for i in normals.size():
  normals[i]=normals[i].normalized() if normals[i].length_squared()>0. else Vector3.UP
 var a:=[]
 a.resize(Mesh.ARRAY_MAX)
 a[Mesh.ARRAY_VERTEX]=pos;a[Mesh.ARRAY_NORMAL]=normals
 a[Mesh.ARRAY_COLOR]=palette;a[Mesh.ARRAY_TEX_UV2]=effects
 a[Mesh.ARRAY_INDEX]=indices
 if rig:
  a[Mesh.ARRAY_BONES]=bones;a[Mesh.ARRAY_WEIGHTS]=weights
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 mesh.surface_set_material(0,lit)
 return mesh
