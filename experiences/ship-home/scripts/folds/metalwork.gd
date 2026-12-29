# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Indexed, flat-cut profiles. One surface per rigid assembly, independent
## of the number of deck panels, glazing bars, collars and light sockets.
const UP:=Vector3.UP
const BLACK:=Color("0a1425")
const INK:=Color("192c40")
const BLUE:=Color("32546a")
const SLATE:=Color("476478")
const WHITE:=Color("e8e1cb")
const SILVER:=Color("9db9ca")
const BRASS:=Color("d99652")
const BRONZE:=Color("854931")
const GOLD:=Color("ffcf84")
const ICE:=Color("93fbff")
const GREEN:=Color("57ffc1")
const AMBER:=Color("ffac54")
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var colour:=PackedColorArray()
var traits:=PackedVector2Array()
var indices:=PackedInt32Array()

static func finish(tint:Color)->ShaderMaterial:
 var mat:=ShaderMaterial.new()
 mat.shader=preload("enamel.gdshader")
 mat.set_shader_parameter("grain",preload("res://scripts/field_noise.gd").texture())
 var c:=tint.srgb_to_linear()
 mat.set_shader_parameter("accent",Vector3(c.r,c.g,c.b))
 return mat

func node(parent:Node3D,label:String,paint:Material)->MeshInstance3D:
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=points
 arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_COLOR]=colour
 arrays[Mesh.ARRAY_TEX_UV]=traits
 arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 # Instruments remain live for the whole walk. Only the mesh is needed
 # after upload, including for the fixed assembly and detent indicators.
 arrays.clear()
 points.clear();normals.clear();colour.clear();traits.clear();indices.clear()
 var part:=MeshInstance3D.new()
 part.name=label
 part.mesh=mesh
 part.material_override=paint
 part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(part)
 return part

func _index(a:int,b:int,c:int)->void:
 indices.append(a);indices.append(b);indices.append(c)

func _surface(p:Vector3,n:Vector3,c:Color,uv:Vector2)->void:
 points.append(p);normals.append(n);colour.append(c);traits.append(uv)

func triangle(a:Vector3,b:Vector3,c:Vector3,n:Vector3,ink:Color,glow:=0.,metal:=0.)->void:
 var i:=points.size()
 var rgb:=ink.srgb_to_linear()
 var uv:=Vector2(glow,metal)
 _surface(a,n,rgb,uv);_surface(b,n,rgb,uv);_surface(c,n,rgb,uv)
 _index(i,i+1,i+2)

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,ink:Color,glow:=0.,metal:=0.)->void:
 var i:=points.size()
 var rgb:=ink.srgb_to_linear()
 var uv:=Vector2(glow,metal)
 _surface(a,n,rgb,uv);_surface(b,n,rgb,uv);_surface(c,n,rgb,uv);_surface(d,n,rgb,uv)
 _index(i,i+1,i+2);_index(i,i+2,i+3)

func box(at:Vector3,x:Vector3,y:Vector3,z:Vector3,ink:Color,glow:=0.,metal:=0.)->void:
 for d in 3:
  for sign_z:float in [-1.,1.]:
   var mid:=at+z*sign_z
   face(mid-x-y,mid+x-y,mid+x+y,mid-x+y,z.normalized()*sign_z,ink,glow,metal)
  var side:=x
  x=y;y=z;z=side

func bar(a:Vector3,b:Vector3,width:float,height:float,ink:Color,glow:=0.,metal:=0.)->void:
 var dir:=a.direction_to(b)
 var side:=dir.cross(UP if absf(dir.y)<.996 else Vector3.BACK).normalized()
 box((a+b)*.5,side*width*.5,side.cross(dir)*height*.5,(b-a)*.5,ink,glow,metal)

# An annular strip in any plane, including raised or cylinder-side bands.
func arc(at:Vector3,x:Vector3,y:Vector3,inner:float,outer:float,ink:Color,
 first:=0.,span:=TAU,n:=40,glow:=0.,metal:=0.)->void:
 var axis:=y.cross(x).normalized()
 var last:=x*cos(first)+y*sin(first)
 for i in n:
  var a:=first+span*(i+1)/n
  var step:=x*cos(a)+y*sin(a)
  face(at+last*inner,at+last*outer,at+step*outer,at+step*inner,axis,ink,glow,metal)
  last=step

func ring(at:Vector3,radius:float,width:float,ink:Color,glow:=0.,metal:=0.,steps:=48)->void:
 arc(at,Vector3.RIGHT,Vector3.BACK,radius-width*.5,radius+width*.5,ink,0.,TAU,steps,glow,metal)

# Turn a profile between two stations on an arbitrary axis. Radii are in metres.
func lathe(a:Vector3,b:Vector3,r0:float,r1:float,ink:Color,n:=12,glow:=0.,metal:=0.,caps:=false)->void:
 var axis:=a.direction_to(b)
 var x:=axis.cross(UP if absf(axis.y)<.97 else Vector3.BACK).normalized()
 var y:=axis.cross(x)
 var bias:=axis*(r0-r1)/a.distance_to(b)
 var last:=x
 for i in n:
  var t:=TAU*(i+1)/n
  var v:=x*cos(t)+y*sin(t)
  var normal:=((last+v)*.5+bias).normalized()
  face(a+r0*last,b+r1*last,b+r1*v,a+r0*v,normal,ink,glow,metal)
  if caps:
   triangle(a,a+last*r0,a+v*r0,-axis,ink,glow,metal)
   triangle(b,b+v*r1,b+last*r1,axis,ink,glow,metal)
  last=v

func rod(a:Vector3,b:Vector3,r:float,ink:Color,glow:=0.,metal:=0.,n:=7)->void:
 lathe(a,b,r,r,ink,n,glow,metal)

func cable(a:Vector3,b:Vector3,sag:float,r:float,ink:Color,glow:=0.,n:=12)->void:
 var prev:=a
 for i in n:
  var t:=float(i+1)/n
  var p:=a.lerp(b,t)-UP*sag*4.*t*(1.-t)
  rod(prev,p,r,ink,glow,.54,5)
  prev=p
