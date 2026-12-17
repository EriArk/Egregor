# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Folded ribbon leaves, rosettes and pebble beds in one mesh. Keep the front
## and the middle open so that the tank can also be used to select specimens.
var mesh:=SurfaceTool.new()
var count:=0

func point(p:Vector3,tint:Color,sway:float=0.):
 mesh.set_color(tint.srgb_to_linear())
 mesh.set_uv(Vector2(sway,0))
 mesh.add_vertex(p)
 count+=1

func leaf(base:Vector3,height:float,width:float,lean:float,seed:float,tip:Color):
 for i in 13:
  var t:=i/12.
  var curve:=.085*sin(t*4.+seed)*t
  var mid:=base+Vector3(height*(curve+t*t*lean),height*t,.035*sin(3.*t+seed)*t)
  var r:=width*pow(maxf(0.,sin(t*PI)),.74)
  var colour:=Color("103948").lerp(tip,t)
  for j in 3:
   var pos:=mid+Vector3((j-1)*r,0,.014*sin(t*PI) if j==1 else 0.)
   point(pos,colour.darkened(.28) if j==0 else (colour.lightened(.09) if j==1 else colour),t*t*height)
  if i:join(3)

func join(width:int):
 for j in width-1:
  var a:=count-width*2+j
  for k in [0,1,width,width,1,width+1]:mesh.add_index(a+k)

func stone(base:Vector3,radii:Vector3,tone:Color):
 for i in 5:
  var angle:=PI*i/8.
  for j in 11:
   var arc:=TAU*j/10.
   var v:=Vector3(cos(arc)*cos(angle),sin(angle),sin(arc)*cos(angle))
   point(base+v*radii,Color("102a35").lerp(tone,sin(angle)*(.77+.2*v.x)))
  if i:join(11)

func plant(tank:Node3D):
 mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 14:
  var x:float=-1.18+.179*i
  var size:float=.17+.32*pow(absf(x),1.8)+.055*sin(i*2.3)
  for k in 6:
   var tall:=.73+.25*sin(i*6.+k*1.4)
   var tone:Color=[Color("55d8be"),Color("348e99"),Color("72c380")][(i+k)%3]
   leaf(Vector3(x+.034*(k-2),.81,-.20+.017*k),size*tall,.018+.015*tall,(k-2.5)*.17,k+i,tone)
 for i in 8:
  var x:float=-1.12+i*.32
  var z:float=-.075+.085*cos(4.6*i)
  stone(Vector3(x,.808,z),Vector3(.134,.08+.043*sin(i*4.2),.118),Color("608d96"))
  for j in 7:
   var r:=.031+.018*sin(i+j*1.97)
   stone(Vector3(x+.14*cos(j*5.),.818,z+.12*sin(j*5.)),Vector3(r,.72*r,r),Color("a3b8ae"))
  if i in [0,2,5,7]:
   for k in 7:
    leaf(Vector3(x-.11,.817,z+.102),.097+.046*sin(k*3.7),.023,.37*(k-3),k,Color("f9b17e") if i in [2,7] else Color("c4e986"))
 var display:=MeshInstance3D.new()
 display.name="WaterGarden"
 display.mesh=mesh.commit()
 var material:=ShaderMaterial.new()
 material.shader=preload("res://shaders/aquarium_garden.gdshader")
 display.material_override=material
 display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 tank.add_child(display)
