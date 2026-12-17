# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Original tabletop models. Positions and dimensions in millimetres.
## Ingredients follow the same component names as the Mise cookbook.
const MILK:=Color("fff1cf")
const SAGE:=Color("66a54a")
const YOLK:=Color("ffac24")
const PEPPER:=Color("db4637")
const RICE:=Color("ffdaad")
const STEEL:=Color("bad4da")
const COPPER:=Color("cd7143")
const INK:=Color("19303a")
const GOLD:=Color("efb954")
const GLAZE:=Color("d2ded5")
var sphere:=SphereMesh.new()
var cylinder:=CylinderMesh.new()
var cube:=BoxMesh.new()
var glazes:Dictionary={}
var profiles:Dictionary={}

func _init():
 sphere.radial_segments=20;sphere.rings=10
 cylinder.radial_segments=40;cylinder.height=1.

func group(parent:Node3D,at:=Vector3.ZERO)->Node3D:
 var n:=Node3D.new();parent.add_child(n);n.position=at
 return n

func material(c:Color)->StandardMaterial3D:
 if not glazes.has(c):
  var m:=StandardMaterial3D.new()
  m.albedo_color=c;m.roughness=.64
  if c in [STEEL,COPPER,GOLD]:m.metallic=.38;m.roughness=.26
  m.emission_enabled=true;m.emission=c;m.emission_energy_multiplier=.23
  glazes[c]=m
 return glazes[c]

func piece(parent:Node3D,shape:Mesh,p:Vector3,d:Vector3,c:Color)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=shape;n.material_override=material(c)
 n.position=p;n.scale=d;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);return n

func oval(parent:Node3D,p:Vector3,d:Vector3,c:Color)->MeshInstance3D:
 return piece(parent,sphere,p,d,c)

func box(parent:Node3D,p:Vector3,d:Vector3,c:Color)->MeshInstance3D:
 return piece(parent,cube,p,d,c)

func disk(parent:Node3D,p:Vector3,r:float,h:float,c:Color)->MeshInstance3D:
 return piece(parent,cylinder,p,Vector3(2*r,h,2*r),c)

func band(parent:Node3D,p:Vector3,r:float,w:float,c:Color)->MeshInstance3D:
 var key:=Vector2(r,w)
 if not profiles.has(key):
  var t:=TorusMesh.new();t.outer_radius=r+w;t.inner_radius=r-w;t.rings=48;t.ring_segments=10
  profiles[key]=t
 return piece(parent,profiles[key],p,Vector3.ONE,c)

# Revolve a cross section from foot to rim and back down to the inside.
func vessel(parent:Node3D,kind:String)->int:
 var dish:=kind=="plate"
 var pan:=kind=="pan"
 var pot:=kind=="pot"
 var r:=155 if dish else (138 if pan else 123)
 var h:=19 if dish else (42 if pan else (122 if pot else 79))
 var foot:=r*(.66 if dish else (.9 if pot else .72))
 var wall:=INK if pan or pot else GLAZE
 if not profiles.has(kind):
  var path:=[Vector2(0,0),Vector2(foot,0),Vector2(foot+8,3),Vector2(r-4,h-9),Vector2(r,h-4),Vector2(r-1,h),Vector2(r-5,h),Vector2(r-8,h-6),Vector2(foot,7),Vector2(0,7)]
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for i in path.size():
   for j in 57:
    var a:=TAU*j/56.
    st.add_vertex(Vector3(cos(a)*path[i].x,path[i].y,sin(a)*path[i].x))
    if i and j:
     var at:=i*57+j
     for index in [-58,-57,-1,-1,-57,0]:st.add_index(at+index)
  st.generate_normals()
  profiles[kind]=st.commit()
 var bowl:=piece(parent,profiles[kind],Vector3.ZERO,Vector3.ONE,wall)
 # The two sides of a thin rolled rim remain visible even from below.
 var shell:=material(wall).duplicate()
 shell.cull_mode=BaseMaterial3D.CULL_DISABLED
 bowl.material_override=shell
 band(parent,Vector3.UP*(h-2),r-1,2.2,COPPER if pan or pot else Color("318887"))
 if dish:band(parent,Vector3.UP*(h-6),r-17,1.5,GOLD)
 if pan or pot:
  band(parent,Vector3.UP*(h-8),r-4,3.,STEEL)
  for s in ([1,-1] if pot else [1]):
   var arm:=group(parent,Vector3(s*(r-4),h-13,0))
   arm.rotation.z=s*.10
   box(arm,Vector3(s*21,0,0),Vector3(48,13,24),STEEL)
   disk(arm,Vector3(s*31,8,0),5,4,GOLD)
   var length:=48 if pot else 117
   var handle:=disk(arm,Vector3(s*(37+length*.5),0,0),16,length,Color("743b29"))
   handle.rotation.z=PI*.5
   band(arm,Vector3(s*41,0,0),15,3,GOLD).rotation.z=PI*.5
 return h

func egg(parent:Node3D,at:Vector3):
 oval(parent,at,Vector3(59,19,45),MILK)
 oval(parent,at+Vector3.UP*9,Vector3(27,12,25),YOLK)
 oval(parent,at+Vector3(5,15,1),Vector3(9,2,5),RICE)

func herb(parent:Node3D,p:Vector3,n:int=6):
 for i in n:
  var a:=TAU*i/n
  var leaf:=oval(parent,p+Vector3(19*cos(a),i%3,19*sin(a)),Vector3(42,9,20),SAGE if i%2 else Color("93c947"))
  leaf.rotation=Vector3(.25,-a,.23)

func protein(parent:Node3D,fish:bool,cooked:bool)->MeshInstance3D:
 var color:Color=(Color("ee9454") if fish else Color("8b4030")) if cooked else Color("db655b")
 var meat:=oval(parent,Vector3(0,10,0),Vector3(176,32,109),color)
 for i in range(-3,4):
  var line:=oval(parent,Vector3(19*i,25.-i*i*.59,0),Vector3(6,6,87-4*i*i),RICE if fish else Color("602d23"))
  line.rotation.y=-.28
 if fish:
  disk(parent,Vector3(45,29,-19),23,6,YOLK)
  for i in 8:
   var a:=TAU*i/8
   oval(parent,Vector3(45+11*cos(a),32,-19+11*sin(a)),Vector3(16,2,7),MILK).rotation.y=-a
 return meat

func garnish(parent:Node3D,key:String,local:String)->Node3D:
 var root:=group(parent)
 match key:
  "egg_half":egg(root,Vector3.UP*8)
  "nori":box(root,Vector3(0,24,0),Vector3(44,62,4),Color("193b31")).rotation=Vector3(-.35,-.14,.24)
  "rice_mound","noodles":
   if key=="rice_mound":
    oval(root,Vector3.ZERO,Vector3(159,91,139),RICE)
    for i in 30:
     var a:=2.4*i;var r:=sqrt(i/30.)*68.
     oval(root,Vector3(r*cos(a),45*sqrt(1.-r*r/6000.),r*sin(a)),Vector3(12,7,6),MILK if i%3 else COPPER).rotation.y=a
   else:
    for i in 9:
     var noodle:=band(root,Vector3(sin(i*1.7)*18,i*.6,cos(i)*9),49+2.*i,3.,RICE)
     noodle.scale.z=.62;noodle.rotation.y=i*.48
  "tomato_wedges","cucumber_slices":
   var tomato:=key=="tomato_wedges"
   for i in (3 if tomato else 6):
    var x:float=36*(i-1) if tomato else 20*(i-2.5)
    var sl:=group(root,Vector3(x,19+i*1.4,8*cos(i)));sl.rotation.z=.24
    disk(sl,Vector3.ZERO,19,10,PEPPER if tomato else SAGE)
    disk(sl,Vector3.UP*5,15,2,Color("fc9a6a") if tomato else Color("d1e497"))
    for j in 3:oval(sl,Vector3(7*cos(j*2.),7,7*sin(j*2.)),Vector3(5,2,4),MILK)
  "lettuce":
   for i in 9:
    var a:=TAU*i/9.
    oval(root,Vector3(52*cos(a),3,52*sin(a)),Vector3(82,34,51),Color("70aa39") if i%2 else Color("96c95c")).rotation=Vector3(0,-a,.3)
   if local=="greens":herb(root,Vector3(-55,26,17))
  "pancake_stack":
   for i in 4:
    disk(root,Vector3(3*sin(i),6+i*12,0),77,11,Color("cf7533"))
    oval(root,Vector3(3*sin(i),10+i*12,0),Vector3(154,8,154),Color("eda64b"))
   if local=="milk":band(root,Vector3.UP*53,40,5,MILK)
  "butter":box(root,Vector3.UP*60,Vector3(33,14,28),Color("ffe799")).rotation.y=.26
  "syrup","cream":
   var syrup:=key=="syrup"
   var c:=Color("a54d15") if syrup else MILK
   for i in 3:
    var swirl:=band(root,Vector3(i*4,(53 if syrup else 0)+i,0),22+i*16,4.,c)
    swirl.scale.z=.66;swirl.rotation.y=.37*i
  "tamago_slices","steak_slices":
   if key=="steak_slices" and local=="fillet":protein(root,true,true)
   else:
    var meat:=key=="steak_slices"
    for i in 6:
     var slice:=group(root,Vector3((i-2.5)*20,11,0))
     slice.rotation.z=-.28
     oval(slice,Vector3.ZERO,Vector3(25,29,88),Color("743227") if meat else Color("e28e32"))
     oval(slice,Vector3.UP*11.,Vector3(17,7,74),Color("b95139") if meat else Color("ffcf60"))
    if local=="game":herb(root,Vector3(55,27,19),4)
  "greens","basil","shiso":herb(root,Vector3.UP*9)
  "daikon":oval(root,Vector3.UP*8,Vector3(36,23,31),MILK)
  "tofu_cubes":
   for i in 5:box(root,Vector3(cos(i*3.)*42,4,sin(i*3.9)*32),Vector3(30,25,30),MILK).rotation.y=i*.41
  "scallion_bits","wakame","garlic_chips":
   var elevation:=46 if key=="garlic_chips" else 12
   for i in 12:
    var pos:=Vector3(sin(i*3.4)*52,elevation-i%3,cos(i*2.3)*27)
    if key=="scallion_bits":band(root,pos,5,2,SAGE)
    else:oval(root,pos,Vector3(15,4,10),INK if key=="wakame" else GOLD).rotation.y=i
 return root
