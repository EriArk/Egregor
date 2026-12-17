# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Close-range fittings in millimetres, relative to the SDK item's grip.
## One cached housing per tool plus a single, live bank of indicator LEDs.
const NIGHT=Color("12232e")
const RUBBER=Color("28404a")
const TIN=Color("90aaa9")
const CREAM=Color("eee6cf")
const BRONZE=Color("dd9451")
const AQUA=Color("75f1dc")
static var plates:Dictionary={}
var surface:=SurfaceTool.new()
var matrix:=Transform3D.IDENTITY
var lights:MultiMeshInstance3D
var last:=-1
var count:=0

func slab(x:float,y:float,z:float,width:float,height:float,depth:float,color:Color,r:=1.5):
 r=minf(r,minf(width,height)*.42)
 var w:=width*.5;var h:=height*.5
 var corners:=[Vector2(w-r,h),Vector2(-w+r,h),Vector2(-w,h-r),Vector2(-w,-h+r),Vector2(-w+r,-h),Vector2(w-r,-h),Vector2(w,-h+r),Vector2(w,h-r)]
 for i in 8:
  var a:Vector2=corners[i];var b:Vector2=corners[(i+1)%8]
  var n:Vector2=(b-a).orthogonal().normalized()
  var f:=Vector3(x+a.x,y+a.y,z+depth*.5)
  var g:=Vector3(x+b.x,y+b.y,z+depth*.5)
  var d:=Vector3.FORWARD*depth
  surface.set_color(color)
  surface.set_normal(matrix.basis*Vector3.BACK)
  for p:Vector3 in [f,g,Vector3(x,y,z+depth*.5)]:surface.add_vertex(matrix*(p*.001))
  surface.set_normal(matrix.basis*Vector3(n.x,n.y,0))
  for p:Vector3 in [f,f+d,g,g,f+d,g+d]:surface.add_vertex(matrix*(p*.001))

func readout(parent:Node3D,y:float,z:float,width:float,n:int,tint:Color):
 count=n
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.albedo_color=tint
 var led:=BoxMesh.new();led.size=Vector3(width/n*.76,5.,1.6)*.001;led.material=mat
 var bank:=MultiMesh.new();bank.transform_format=MultiMesh.TRANSFORM_3D;bank.mesh=led
 bank.instance_count=n
 for i in n:
  bank.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(width*((i+.5)/n-.5),y,z)*.001))
 bank.visible_instance_count=0
 lights=MultiMeshInstance3D.new();lights.multimesh=bank;parent.add_child(lights)

func level(value:float):
 if not is_instance_valid(lights):return
 var n:=clampi(roundi(count*value),0,count)
 if last==n:return
 last=n;lights.multimesh.visible_instance_count=n

func build(parent:Node3D,key:String):
 match key:
  "field_scanner":readout(parent,62,43,72,12,AQUA)
  "pulse_sidearm":readout(parent,84,51,51,12,Color("ffbc55"))
  "Mender":readout(parent,95,78,71,12,AQUA)
  "folding_rod","Prism":pass
  _:return
 if not plates.has(key):
  surface.begin(Mesh.PRIMITIVE_TRIANGLES)
  match key:
   "field_scanner":
    slab(0,65,-40,121,78,140,RUBBER,10)
    slab(0,65,-18,125,82,8,BRONZE,10)
    slab(0,65,30,121,78,9,CREAM,9)
    slab(0,68,36,106,60,8,NIGHT,8)
    slab(0,78,41,79,3,1,TIN)
    for i in 13:slab(6*(i-6),82,42,2,13 if i%3==0 else 6,1,AQUA)
    for i in 5:slab(-62,65,-42-i*9,4,43,4,NIGHT)
    for side in [-1,1]:slab(side*47,65,-39,8,86,98,RUBBER)
   "pulse_sidearm":
    slab(0,74,-57,75,79,202,RUBBER,9)
    slab(0,75,-112,81,84,14,BRONZE,8)
    slab(0,115,-56,43,17,185,CREAM)
    slab(0,123,-59,15,4,178,NIGHT)
    slab(0,78,46,60,53,8,NIGHT,5)
    for side in [-1,1]:
     slab(side*24,121,21,10,27,13,RUBBER)
     slab(side*24,128,28,6,4,2,BRONZE)
    for i in 6:slab(-39,81,-87+i*13,5,44,6,TIN)
    slab(0,64,51,21,3,1,BRONZE)
   "Mender":
    slab(0,98,-34,111,122,204,RUBBER,14)
    slab(0,98,-86,118,128,16,BRONZE,15)
    slab(0,98,66,105,116,9,CREAM,13)
    slab(0,104,72,89,77,8,NIGHT,10)
    slab(0,119,77,29,7,2,AQUA)
    slab(0,119,77,7,27,2,AQUA)
    for i in 5:slab(-56,106,-61+i*13,6,59,6,NIGHT)
    for i in 3:slab(0,160,-48+i*19,59,4,10,NIGHT)
    for side in [-1,1]:slab(side*37,56,71,9,9,4,BRONZE)
   "folding_rod":
    slab(0,66,-15,65,31,60,RUBBER,9)
    slab(0,78,-15,68,10,62,BRONZE,4)
    matrix.basis=Basis(Vector3.RIGHT,-.25)
    for y in [128,162,357,556,732,865]:
     slab(0,y,0,20,22,20,BRONZE)
     slab(0,y+7,0,22,6,22,NIGHT)
     slab(-12,y,0,12,5,7,TIN)
    slab(-18,480,0,1.6,780,2,CREAM)
   "Prism":
    slab(0,22,0,113,26,90,RUBBER,9)
    slab(0,38,0,107,9,83,BRONZE)
    for side in [-1,1]:slab(side*45,49,11,10,27,19,BRONZE)
  surface.index()
  var mesh:=surface.commit()
  var mat:=StandardMaterial3D.new()
  mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
  mat.roughness=.47
  mesh.surface_set_material(0,mat)
  plates[key]=mesh
 var mesh_node:=MeshInstance3D.new();mesh_node.mesh=plates[key];parent.add_child(mesh_node)
