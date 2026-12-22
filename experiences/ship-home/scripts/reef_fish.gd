# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One painted surface per specimen, shared across the six natural morphs.
## Local +X points towards the nose. Colours are baked in linear space.
static var models:Dictionary={}
var vertices:=PackedVector3Array()
var paint:=PackedColorArray()
var bends:=PackedVector2Array()
var indices:=PackedInt32Array()
var ray:=false
var loach:=false
var tint:Color
const INK:=Color("102335")
const PEARL:=Color("fff8d6")

static func mount(body:Node3D,species:String,hue:Color):
 var key:=species+hue.to_html()
 if not models.has(key):
  var builder=new()
  models[key]=builder.build(species,hue)
 var skin:=MeshInstance3D.new()
 skin.mesh=models[key]
 skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 body.add_child(skin)

func point(pos:Vector3,col:Color):
 vertices.append(pos)
 paint.append(col.srgb_to_linear())
 bends.append(Vector2(smoothstep(.015,.20,-pos.x),smoothstep(.034,.155,absf(pos.z))))

# Join the last two rows of a grid. All surfaces are two-sided.
func row(width:int):
 var start:=vertices.size()-2*width
 for i in width-1:
  var a:=start+i
  indices.append_array(PackedInt32Array([a,a+1,a+width,a+width,a+1,a+width+1]))

func oval(at:Vector3,r:Vector3,c:Color):
 for i in 7:
  var angle:float=PI*(i/6.-.5)
  for j in 11:
   var arc:float=j*TAU/10.
   point(at+r*Vector3(cos(arc)*cos(angle),sin(angle),sin(arc)*cos(angle)),c)
  if i:row(11)

func flank(u:float,y:float)->Color:
 var c:=tint.lerp(tint.darkened(.48),smoothstep(.38,1.,y))
 if loach:
  var band:=cos(u*TAU*5.+.6*y)
  if u<.70:c=c.lerp(Color("89413a"),smoothstep(-.42,.55,band)*smoothstep(-.4,.4,y))
 elif not ray:
  c=c.lerp(Color("3684a2"),smoothstep(.0,.2,y)*smoothstep(.57,.29,y))
 c=c.lerp(PEARL,.82*smoothstep(.04,-.58,y))
 c=c.lerp(PEARL,.42*smoothstep(.065,.0,absf(y-.10))*smoothstep(.88,.58,u))
 return c.lerp(Color.WHITE,.42*smoothstep(.18,.0,absf(y-.72))*sin(u*PI))

func torso():
 var radii:=Vector3(.10,.052,.033)
 if loach:radii=Vector3(.14,.039,.031)
 if ray:radii=Vector3(.111,.034,.055)
 for i in 41:
  var u:=i/40.
  var r:=sqrt(1.-pow(u*2.-1.,2.))*(.49+.72*u)
  for j in 25:
   var angle:float=j*TAU/24.
   var h:=sin(angle)
   point(radii*Vector3(2.*u-1.,r*h,r*cos(angle)),flank(u,h))
  if i:row(25)
 for s in [-1.,1.]:
  var p:=radii*Vector3(.615,.245,.72*s)
  var r:=Vector3(.013,.013,.007)
  if ray:p=radii*Vector3(.65,.62,.42*s)
  oval(p,r*1.18,PEARL)
  oval(p+Vector3(.001,0,.002*s),r,INK)
  oval(p+Vector3(.005,.005,.008*s),r*.295,Color.WHITE)
  if ray:
   for k in 4:
    oval(Vector3(-.012+.017*k,.030,.019*s),Vector3(.004,.002,.004),PEARL)
  else:
   # Paired pectoral fins, folded back below the gills.
   for i in 9:
    var u:=i/8.
    var pos:=Vector3(.038-.061*u,-.004-.022*u,s*(.028+.027*u))
    var width:=.012*sin(PI*u)
    point(pos+Vector3.UP*width,tint.lightened(.45))
    point(pos,tint)
    point(pos-Vector3.UP*width,tint.darkened(.38))
    if i:row(3)

func wings():
 for s in [-1.,1.]:
  for i in 17:
   var u:=i/16.
   var depth:=1.-pow(u,1.45)
   for j in 13:
    var v:=j/12.
    var x:float=-.093-.012*u+depth*(.18*v-.024*sin(u*PI))
    var y:float=.018*depth*sin(v*PI)+.028*u*u
    var c:=tint.lerp(tint.darkened(.45),v*.8+u*.18)
    if j==0 or j==12:c=PEARL
    elif j==2 or j==10:c=tint.lightened(.5)
    point(Vector3(x,y,s*(.016+.148*u)),c)
   if i:row(13)
  for i in 5:
   var u:=.18+i*.13
   oval(Vector3(-.093-.012*u+(1.-pow(u,1.45))*(.09-.024*sin(PI*u)),.018*(1.-pow(u,1.45))+.028*u*u,s*(.016+.148*u)),Vector3.ONE*.004,PEARL)
 for i in 19:
  var u:=i/18.
  var p:=Vector3(-.074-.216*u,-.026*u*u,0)
  for j in 9:
   var a:=TAU*j/8.
   point(p+Vector3(0,cos(a),sin(a))*(.003+.012*pow(1.-u,4)),tint.lerp(PEARL,u*u))
  if i:row(9)

func fins():
 var x:float=-.120 if loach else -.082
 for i in 17:
  var u:=i/16.
  var h:=2.*u-1.
  var span:=.041 if loach else .064
  var tip:float=(.80+.2*sin(PI*u)) if loach else (.59+.5*absf(h))
  for j in 6:
   var v:=j/5.
   var c:=tint.lerp(tint.darkened(.40),v)
   if j==5:c=PEARL
   elif i%3==1:c=c.lightened(.32)
   point(Vector3(x-.095*v*tip,h*lerpf(.012,span,v),0),c)
  if i:row(6)
 for i in 15:
  var u:=i/14.
  var p:=Vector3(-.077+.113*u,.024 if loach else .031,0)
  point(p,tint.darkened(.43))
  point(p+Vector3(-.025,.032 if loach else .054,0)*sin(PI*u),tint.lightened(.37))
  if i:row(2)

func build(species:String,hue:Color)->ArrayMesh:
 ray=species=="ribbon";loach=species=="loach";tint=hue
 torso()
 if ray:wings()
 else:fins()
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_COLOR]=paint
 arrays[Mesh.ARRAY_TEX_UV]=bends;arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var shader:=ShaderMaterial.new()
 shader.shader=preload("res://shaders/reef_fish.gdshader")
 mesh.surface_set_material(0,shader)
 return mesh
