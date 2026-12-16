# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A separate World3D. Only the solid deck and the training obstacles collide.
const STEEL:=Color("243e53")
const INSET:=Color("0c2232")
const JADE:=Color("55f5cd")
const WARM:=Color("ffc577")
const BLUE:=Color("66bff7")
var materials:={}

func finish(c:Color) -> StandardMaterial3D:
 if materials.has(c):return materials[c]
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=c;mat.roughness=.46;mat.metallic=.24
 if c.v>.67:
  mat.emission_enabled=true;mat.emission=c;mat.emission_energy_multiplier=1.55
 materials[c]=mat
 return mat

func block(p:Vector3,s:Vector3,c:Color,solid:=false) -> MeshInstance3D:
 var slab:=MeshInstance3D.new()
 var mesh:=BoxMesh.new();mesh.size=s;slab.mesh=mesh;slab.material_override=finish(c)
 slab.position=p;add_child(slab)
 if solid:
  var body:=StaticBody3D.new();var collision:=CollisionShape3D.new()
  var shape:=BoxShape3D.new();shape.size=s;collision.shape=shape
  body.add_child(collision);body.position=p;add_child(body)
 else:slab.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return slab

func ring(pos:Vector3,r:float,tone:Color) -> void:
 var circle:=MeshInstance3D.new();var mesh:=TorusMesh.new()
 mesh.inner_radius=r-.036;mesh.outer_radius=r+.036;mesh.rings=64;mesh.ring_segments=6
 circle.mesh=mesh;circle.position=pos;circle.rotation.x=PI/2;circle.material_override=finish(tone)
 add_child(circle)

func build(id:String) -> void:
 var env:=WorldEnvironment.new();env.environment=Environment.new()
 var sky:=env.environment
 sky.background_mode=Environment.BG_SKY;sky.sky=Sky.new()
 var gradient:=ProceduralSkyMaterial.new()
 gradient.sky_top_color=Color("060e27");gradient.sky_horizon_color=Color("43668f")
 gradient.ground_horizon_color=gradient.sky_horizon_color;gradient.ground_bottom_color=Color("0a0e25")
 gradient.sun_angle_max=.1;sky.sky.sky_material=gradient
 sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 sky.ambient_light_color=Color("bbdeff");sky.ambient_light_energy=.68
 sky.fog_enabled=true;sky.fog_light_color=Color("315684");sky.fog_density=.018
 add_child(env)
 var lamp:=DirectionalLight3D.new();lamp.rotation_degrees=Vector3(-52,-38,0)
 lamp.light_color=Color("ffe4ca");lamp.light_energy=1.35;lamp.shadow_enabled=true;lamp.directional_shadow_max_distance=30
 add_child(lamp)
 var free:=id=="sandbox"
 block(Vector3(0,-.24,-6),Vector3(12,.48,48),STEEL,true)
 for i in range(-4,9):
  block(Vector3(0,.002,-3.*i),Vector3(12,.004,.037),INSET)
  for side in [-1,1]:
   block(Vector3(1.65*side,.006,-3.*i),Vector3(.055,.008,.5),BLUE)
   if i>0:
    block(Vector3(.24*side,.008,-3.*i+.42),Vector3(.56,.008,.06),JADE).rotation.y=-side*.48
 for side in [-1,1]:
  block(Vector3(5.85*side,.006,-6),Vector3(.08,.012,48),JADE)
  block(Vector3(5.96*side,-.35,-6),Vector3(.12,.065,48),BLUE)
  for i in 14:
   var p:=Vector3(side*(9.+abs(sin(i*9.))*9.),-10.+sin(i*4.)*4.,14.-i*3.5)
   block(p,Vector3(2.5,18,2.5),INSET)
   block(p+Vector3.UP*8.72,Vector3(2.51,.12,2.51),BLUE if i%3 else WARM)
   block(p+Vector3(-1.26*side,5.,.9),Vector3(.03,6.,.05),JADE)
 for i in 3:ring(Vector3(0,1.95,-27.-i*2.),3.+1.2*i,[JADE,STEEL,BLUE][i])
 if id=="rail" or free:ledge(0. if not free else -3.,-3.,.67,.36)
 if id in ["grip","spring"] or free:ledge(0. if not free else 3.,-4.,1.6,2.)
 if id=="cross" or free:
  var z:=-10. if not free else -16.
  for side in [-1,1]:
   var x:float=1.45*side
   block(Vector3(x,1.5,z),Vector3(.5,3,24),INSET,true)
   for k in 12:
    var at:=Vector3(x-side*.255,1.5,z+11.-2*k)
    block(at,Vector3(.012,2.86,1.94),STEEL)
    block(at+Vector3(-side*.01,.55,0),Vector3(.015,.043,1.62),JADE if side<0 else WARM)
   block(Vector3(x-side*.262,.26,z),Vector3(.03,.03,24),BLUE)
   block(Vector3(.9*side,.01,z),Vector3(.06,.014,24),WARM)

func ledge(x:float,z:float,height:float,depth:float) -> void:
 block(Vector3(x,height/2,z),Vector3(4,height,depth),INSET,true)
 block(Vector3(x,height-.04,z),Vector3(4.01,.07,depth+.01),WARM)
 for i in range(-3,4):
  var pos:=Vector3(x+i*.55,height*.45,z+depth*.5+.01)
  block(pos,Vector3(.49,height*.56,.022),STEEL)
  for side in [-1,1]:
   block(pos+Vector3(.078*side,.02,.018),Vector3(.19,.033,.012),JADE).rotation.z=-side*.56
