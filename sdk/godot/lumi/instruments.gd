# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A physical demonstration of each trade. Two grips stay in instrument
## coordinates so the wrists can follow a point of interest while the NPC walks.
const Form=preload("loom.gd")
const BRASS=Color("e89a38")
const INK=Color("3b2731")
const MILK=Color("fff1bc")
const MINT=Color("86ffde")
const TIN=Color("bdd2d0")
static var parts:={}
var work:=0
var case:MeshInstance3D
var detail:MeshInstance3D
var lamp:OmniLight3D
var aim:=0.
var cradle:Vector3
var lean:=0.
var handles:PackedVector3Array

func piece(key:String,make:Callable)->MeshInstance3D:
 if not parts.has(key):
  var g:=Form.new()
  make.call(g)
  parts[key]=g.bake()
 var node:=MeshInstance3D.new()
 node.name=key;node.mesh=parts[key];add_child(node)
 return node

func disc(g:Form)->void:
 const X:=Vector3.RIGHT
 const Y:=Vector3.UP
 const Z:=Vector3.BACK
 const BLUE:=Color("0f5267")
 for j in 8:
  var y:float=[-.018,-.016,-.012,.007,.012,.014,.014,.007][j]
  var w:float=[.0001,.069,.078,.079,.079,.075,.069,.067][j]
  g.ring(Y*y,X*w,Z*w,BRASS.darkened(.24 if j==2 or j==4 else 0.),32,.0,.79)
  if j:g.join(32)
 g.oval(Y*.007,Vector3(.069,.003,.069),BLUE,0.,.43,Basis.IDENTITY,24)
 g.hoop(Y*.014,X*.073,Z*.073,.0015,MILK,.0,.72,32)
 for i in 24:
  var p:=Z.rotated(Y,i*PI/12.)
  g.pipe([p*(.045 if i%3==0 else .056)+Y*.011,p*.066+Y*.011],.00135,MINT,.24,0.,4)
  if i%3==0:
   var edge:=p*.049+Y*.0115
   var side:=p.rotated(Y,PI*.5)
   var a:=g.pos.size()
   g.vertex(Y*.0115,MINT,.2,.16)
   g.vertex(edge,MILK,.24,.21)
   g.vertex(p*.011+Y*.0115+side*.009,MINT,.26,.21)
   g.vertex(p*.011+Y*.0115-side*.009,MINT,.26,.21)
   g.tri(a,a+1,a+2);g.tri(a,a+3,a+1)
 g.pipe([Vector3(-.029,.008,-.077),Vector3(.029,.008,-.077)],.0061,BRASS,.0,.7,10)
 var b:=Basis(X,-1.78)
 var p:=Vector3(0.,.008,-.077)+b.z*.064
 g.oval(p,Vector3(.066,.009,.066),BRASS,0.,.73,b,24)
 var inside:=p-b.y*.009
 g.hoop(inside,b.x*.059,b.z*.059,.0035,BRASS,.0,.64)
 for i in 4:
  var axis:=b.x.rotated(b.y,i*PI*.25)
  g.pipe([inside-axis*.056,inside+axis*.056],.00092,INK,0.,.39,4)
 g.oval(inside,Vector3.ONE*.006,BRASS,.0,.72,b,8)
 g.hoop(p+b.z*.07,b.x*.013,b.z*.013,.0025,BRASS,.0,.61,14)
 var badge:=p+b.y*.008
 g.oval(badge,Vector3(.051,.005,.051),BLUE,0.,.41,b,22)
 g.hoop(badge+b.y*.003,b.x*.047,b.z*.047,.002,MILK,.15)
 g.hoop(badge+b.y*.005,b.x*.034+b.z*.011,b.z*.012,.0014,MINT,.56)
 g.oval(badge+b.y*.006,Vector3(.005,.003,.023),MILK,.5,.0,b)

func needle(g:Form)->void:
 g.oval(Vector3.ZERO,Vector3(.004,.003,.061),MILK,.43,.26)
 g.oval(Vector3(0,0,.043),Vector3(.008,.004,.018),MINT,.69)
 g.oval(Vector3.ZERO,Vector3.ONE*.008,BRASS,0.,.64)

func casket(g:Form)->void:
 var ink:=Color("58301c")
 g.pattern=Form.LEATHER
 g.box(Vector3.ZERO,Vector3(.102,.061,.051),Color("d97518"))
 g.box(Vector3.UP*.033,Vector3(.103,.004,.051),ink)
 g.box(Vector3.UP*.048,Vector3(.104,.016,.052),Color("eda72d"))
 g.pattern=Form.PLAIN
 g.pipe([Vector3(-.031,.062,0),Vector3(-.031,.078,0),Vector3(.031,.078,0),Vector3(.031,.062,0)],.006,ink)
 for s in [-1.,1.]:
  var p:=Vector3(.064*s,.032,.052)
  g.box(p,Vector3(.012,.023,.005),TIN,.75)
  g.box(p+Vector3.UP*.004+Vector3.BACK*.004,Vector3(.009,.008,.002),ink,.24)
  g.box(p+Vector3.UP*.003+Vector3.BACK*.006,Vector3(.006,.005,.003),TIN,.61)
  g.box(Vector3(.101*s,0,0),Vector3(.006,.011,.032),ink)
  g.box(Vector3(.064*s,.061,0),Vector3(.012,.004,.049),TIN,.61)
  g.box(Vector3(.084*s,-.056,.044),Vector3(.011,.007,.007),BRASS,.53)
 for i in 3:
  var p:=Vector3.UP.rotated(Vector3.BACK,i*TAU/3.)*.016+Vector3.BACK*.051-Vector3.UP*.009
  g.oval(p,Vector3(.009,.009,.003),ink,0.,0.,Basis.IDENTITY,10)

func seal(g:Form)->void:
 for i in 3:
  var p:=Vector3.UP.rotated(Vector3.BACK,i*TAU/3.)*.016+Vector3.BACK*.054-Vector3.UP*.009
  g.oval(p,Vector3(.004,.004,.002),Color("b76a23"),.36,.28,Basis.IDENTITY,8)

func lantern(g:Form)->void:
 const X:=Vector3.RIGHT
 const Y:=Vector3.UP
 const Z:=Vector3.BACK
 for j in 8:
  var y:float=[-.056,-.053,-.048,-.043,-.032,-.025,-.019,-.016][j]
  var w:float=[.002,.064,.079,.079,.078,.079,.072,.001][j]
  g.ring(Y*y,X*w,Z*w*.73,BRASS if j>=3 else INK,24,.0,.67)
  if j:g.join(24)
 g.hoop(Y*-.024,X*.079,Z*.057,.0024,MILK,.13,.62)
 g.hoop(Y*-.017,X*.044,Z*.033,.0043,MILK,.68)
 for s in [-1.,1.]:
  var a:=Vector3(.042*s,-.023,0)
  var b:=Vector3(.096*s,.0,0)
  var c:=Vector3(.063*s,.074,0)
  var d:=Vector3(.022*s,.107,0)
  g.curve(a,b,c,d,Vector4(.017,.024,.016,.001),X,1.28,BRASS.darkened(.23),BRASS,.013,.76,17,12)
  var hinge:=Vector3(.065*s,.03,.019)
  g.oval(hinge,Vector3(.008,.008,.005),INK,.0,.52)
  g.oval(hinge+Z*.003,Vector3(.005,.005,.003),MILK,.04,.58)
 g.oval(Y*-.036+Z*.057,Vector3(.011,.01,.003),INK,.0,.48)
 g.oval(Y*-.036+Z*.06,Vector3(.007,.007,.003),BRASS,.13,.67)

func spark(g:Form)->void:
 for i in 17:
  var t:=i/16.
  var w:=.0001+.028*pow(sin(pow(t,.74)*PI),1.19)
  g.ring(Vector3(.013*t*t,t*.093-.044,0),Vector3.RIGHT*w,Vector3.BACK*w,Color("ff8f13").lerp(Color("ffc761"),t),16,1.54)
  if i:g.join(16)
 g.oval(Vector3(.005,.0,.021),Vector3(.009,.021,.009),MILK,2.84)

func hold_parcel(grip:int)->void:
 # Each variant has a matched pair of actual contact points. The wrist
 # solver follows these through turns, gait changes and the greeting nod.
 match grip:
  1:
   cradle=Vector3(-.025,-.014,.161)
   handles=[Vector3(-.061,-.071,.016),Vector3(.112,.021,.024)]
   lean=-.117
  2:
   cradle=Vector3(.027,-.009,.159)
   handles=[Vector3(-.112,.019,.023),Vector3(.064,-.072,.013)]
   lean=.089
  3:
   cradle=Vector3(-.027,.0,.16)
   handles=[Vector3(-.017,.087,.001),Vector3(.069,-.071,.014)]
   lean=.057
  _:
   cradle=Vector3(.0,-.026,.152)
   handles=[Vector3(-.105,-.048,.027),Vector3(.105,-.048,.027)]
   lean=.056

func build(role:int,grip:=0)->void:
 work=role
 match work:
  0:
   case=piece("Compass",disc)
   detail=piece("Needle",needle)
   detail.position.y=.016
   handles=[Vector3(-.059,-.032,.014),Vector3(.059,-.032,.014)]
  1:
   case=piece("Shipment",casket)
   detail=piece("Seal",seal)
   hold_parcel(grip)
  2:
   case=piece("Relay",lantern)
   detail=piece("Ember",spark)
   lamp=OmniLight3D.new()
   lamp.light_color=Color("ffb357")
   lamp.position=Vector3(0.,.076,.016)
   lamp.omni_range=.88
   lamp.omni_attenuation=.79
   lamp.shadow_enabled=false
   lamp.distance_fade_enabled=true
   lamp.distance_fade_begin=4.
   lamp.distance_fade_length=2.
   add_child(lamp)
   handles=[Vector3(-.069,-.055,.028),Vector3(.069,-.055,.028)]

func advance(t:float,dt:float,bearing:float,energy:float)->void:
 case.set_instance_shader_parameter("pulse",energy)
 detail.set_instance_shader_parameter("pulse",energy)
 if work==0:
  aim=rotate_toward(aim,bearing,dt*4.)
  detail.rotation.y=aim+.028*sin(3.*t)
 elif work==2:
  if lamp.light_cull_mask!=case.layers:lamp.light_cull_mask=case.layers
  lamp.light_energy=.24*energy
  detail.position.y=.044+.006*sin(t*2.5)
  detail.rotation.y=t*1.4
