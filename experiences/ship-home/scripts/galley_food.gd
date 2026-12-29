# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Original tabletop models. Positions and dimensions in millimetres.
## Ingredients follow the same component names as the Mise cookbook.
const Portions:=preload("cookware/portions.gd")
const MILK:=Portions.Carving.MILK
const SAGE:=Portions.Garden.SAGE
const YOLK:=Portions.Carving.YOLK
const PEPPER:=Portions.Garden.PEPPER
const RICE:=Portions.Carving.RICE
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
var portions:=Portions.new()
var glaze:=StandardMaterial3D.new()

func _init():
 sphere.radial_segments=20;sphere.rings=10
 cylinder.radial_segments=40;cylinder.height=1.
 glaze.vertex_color_use_as_albedo=true;glaze.vertex_color_is_srgb=true
 glaze.roughness=.64;glaze.emission_enabled=true
 glaze.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
 glaze.emission=Color.WHITE;glaze.emission_energy_multiplier=.23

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
 return _mount(parent,shape,p,d,material(c))

func relief(parent:Node3D,key:String,p:=Vector3.ZERO)->MeshInstance3D:
 return _mount(parent,portions.model(key),p,Vector3.ONE,glaze)

func _mount(parent:Node3D,shape:Mesh,p:Vector3,d:Vector3,coat:StandardMaterial3D)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=shape;n.material_override=coat
 n.position=p;n.scale=d;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);return n

func oval(parent:Node3D,p:Vector3,d:Vector3,c:Color)->MeshInstance3D:
 # The counter passes both stirrer heads as primitives. Keep their grip
 # transforms and exact envelopes without changing other steel/copper parts.
 if c==STEEL and d==Vector3(57,18,62):return piece(parent,portions.model("ladle"),p,d,c)
 return piece(parent,sphere,p,d,c)

func box(parent:Node3D,p:Vector3,d:Vector3,c:Color)->MeshInstance3D:
 if c==COPPER and d==Vector3(45,64,8):return piece(parent,portions.model("spatula"),p,d,c)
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
 relief(parent,"egg_half",at)

func herb(parent:Node3D,p:Vector3,n:int=6):
 if n>0:_mount(parent,portions.herbs(n),p,Vector3.ONE,glaze)

func protein(parent:Node3D,fish:bool,cooked:bool)->MeshInstance3D:
 var color:Color=(Color("ee9454") if fish else Color("8b4030")) if cooked else Color("db655b")
 # Only the returned instance receives the pan's private browning material.
 var shape:=portions.model("fillet" if fish else "steak")
 var meat:=piece(parent,shape,Vector3(0,10,0),Vector3(176,32,109),color)
 relief(parent,"flakes" if fish else "sear")
 return meat

func garnish(parent:Node3D,key:String,local:String)->Node3D:
 var root:=group(parent)
 match key:
  "egg_half":egg(root,Vector3.UP*8)
  "nori":box(root,Vector3(0,24,0),Vector3(44,62,4),Color("193b31")).rotation=Vector3(-.35,-.14,.24)
  "rice_mound","tomato_wedges","cucumber_slices":relief(root,key)
  "noodles","scallion_bits":
   piece(root,portions.model(key),Vector3.ZERO,Vector3.ONE,RICE if key=="noodles" else SAGE)
  "lettuce":
   relief(root,key)
   if local=="greens":herb(root,Vector3(-55,26,17))
  "pancake_stack":
   relief(root,key)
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
    relief(root,key)
    if local=="game":herb(root,Vector3(55,27,19),4)
  "greens","basil","shiso":herb(root,Vector3.UP*9)
  "daikon":oval(root,Vector3.UP*8,Vector3(36,23,31),MILK)
  "tofu_cubes":
   for i in 5:box(root,Vector3(cos(i*3.)*42,4,sin(i*3.9)*32),Vector3(30,25,30),MILK).rotation.y=i*.41
  "wakame","garlic_chips":
   piece(root,portions.model(key),Vector3.ZERO,Vector3.ONE,INK if key=="wakame" else GOLD)
 return root
