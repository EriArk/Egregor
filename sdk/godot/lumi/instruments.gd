# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A physical demonstration of each trade. Two grips stay in instrument
## coordinates so the wrists can follow a point of interest while the NPC walks.
const Form=preload("form.gd")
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
 g.oval(Vector3.ZERO,Vector3(.088,.024,.088),BRASS,0.,.68,Basis.IDENTITY,28)
 g.hoop(Vector3.UP*.018,Vector3.RIGHT*.077,Vector3.BACK*.077,.005,MILK,0.,.4)
 g.oval(Vector3.UP*.018,Vector3(.075,.007,.075),Color("124765"),0.,.36,Basis.IDENTITY,24)
 for i in 16:
  var p:=Vector3.BACK.rotated(Vector3.UP,i*PI/8.)
  g.pipe([p*(.048 if i%4==0 else .059)+Vector3.UP*.025,p*.067+Vector3.UP*.025],.002,MINT,.5)
 g.hoop(Vector3(0,.015,-.095),Vector3.RIGHT*.017,Vector3.BACK*.017,.004,BRASS,.0,.55,14)
 g.pipe([Vector3(-.034,0.,.079),Vector3(.034,0.,.079)],.007,BRASS,.0,.56)
 var lid:=Basis(Vector3.RIGHT,1.12)
 var p:=Vector3(0.,.009,.074)-lid.z*.078
 g.oval(p,Vector3(.081,.012,.081),BRASS,0.,.74,lid,24)
 g.hoop(p-lid.y*.008,lid.x*.052,lid.z*.052,.003,INK)
 g.hoop(p-lid.y*.01,lid.x*.038+lid.z*.025,lid.z*.012,.002,MILK,.16)
 g.oval(p-lid.y*.012,Vector3.ONE*.012,MINT,.66)

 # The maker's mark is on the outward face of the hinged cover.
 var badge:=p+lid.y*.011
 g.oval(badge,Vector3(.066,.006,.066),Color("114264"),0.,.41,lid,32)
 g.hoop(badge+lid.y*.003,lid.x*.061,lid.z*.061,.003,MILK,.15)
 g.hoop(badge+lid.y*.007,lid.x*.049+lid.z*.015,lid.z*.014,.0018,MINT,.78)
 g.oval(badge+lid.y*.009,Vector3(.007,.004,.031),MILK,.77,.0,lid)
 for i in 3:
  var mark:=lid.x.rotated(lid.y,PI*.5+TAU*i/3.)
  g.oval(badge+mark*.046+lid.y*.007,Vector3.ONE*.005,MINT,.74)

func needle(g:Form)->void:
 g.oval(Vector3.ZERO,Vector3(.008,.004,.065),MILK,.52,.22)
 g.oval(Vector3(0,0,.045),Vector3(.012,.006,.021),MINT,1.26)
 g.oval(Vector3.ZERO,Vector3.ONE*.012,BRASS,0.,.6)

func casket(g:Form)->void:
 var r:=Vector3(.143,.066,.073)
 g.box(Vector3.ZERO,r,Color("df7a19"))
 g.box(Vector3.UP*.029,Vector3(.144,.004,.074),INK)
 g.box(Vector3.UP*.048,Vector3(.146,.021,.075),Color("ffad2e"))
 g.pipe([Vector3(-.044,.063,0),Vector3(-.044,.088,0),Vector3(.044,.088,0),Vector3(.044,.063,0)],.009,INK)
 for s in [-1.,1.]:
  var p:=Vector3(.088*s,.029,.074)
  g.box(p,Vector3(.016,.021,.005),TIN,.71)
  g.box(p+Vector3.UP*.011,Vector3(.018,.006,.008),INK)
  g.box(Vector3(.141*s,0,0),Vector3(.008,.014,.042),INK)
 g.hoop(Vector3(0,0,.077),Vector3.RIGHT*.041,Vector3.UP*.041,.003,BRASS,.07,.53)
 for i in 3:
  var p:=Vector3.UP.rotated(Vector3.BACK,i*TAU/3.)*.024+Vector3.BACK*.074
  g.oval(p,Vector3(.013,.013,.003),INK)

func seal(g:Form)->void:
 for i in 3:
  var p:=Vector3.UP.rotated(Vector3.BACK,i*TAU/3.)*.024+Vector3.BACK*.077
  g.oval(p,Vector3(.008,.008,.002),MINT,1.1)

func lantern(g:Form)->void:
 g.oval(Vector3(0,-.043,0),Vector3(.077,.016,.052),INK,0.,.49)
 g.oval(Vector3(0,-.03,0),Vector3(.079,.014,.054),BRASS,.05,.66)
 g.hoop(Vector3(0,-.021,0),Vector3.RIGHT*.046,Vector3.BACK*.031,.004,MILK,.74)
 for s in [-1.,1.]:
  for i in 13:
   var t:=i/12.
   var w:=.002+.012*(1.-t)+.006*sin(t*PI)
   g.ring(Vector3(s*(.043+.031*sin(PI*t)-.014*t),-.032+t*.157,0),Vector3.RIGHT*w,Vector3.BACK*w*1.45,BRASS,12,t*.27,.6)
   if i:g.join(12)
  g.oval(Vector3(.07*s,-.03,0),Vector3.ONE*.008,MINT,1.)

func spark(g:Form)->void:
 for i in 17:
  var t:=i/16.
  var w:=.0001+.032*pow(sin(pow(t,.76)*PI),.87)
  g.ring(Vector3(.011*t*t,t*.098-.049,0),Vector3.RIGHT*w,Vector3.BACK*w,Color("ff952d").lerp(MILK,t),16,1.9)
  if i:g.join(16)
 g.hoop(Vector3.ZERO,Vector3.RIGHT*.045,Vector3.UP*.063,.0018,BRASS,.65)

func build(role:int)->void:
 work=role
 match work:
  0:
   case=piece("Compass",disc)
   detail=piece("Needle",needle)
   detail.position.y=.032
   handles=[Vector3(-.07,-.01,0),Vector3(.07,-.01,0)]
  1:
   case=piece("Shipment",casket)
   detail=piece("Seal",seal)
   handles=[Vector3(-.148,0,0),Vector3(.148,0,0)]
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
   handles=[Vector3(-.072,-.04,0),Vector3(.072,-.04,0)]

func advance(t:float,dt:float,bearing:float,energy:float)->void:
 case.set_instance_shader_parameter("pulse",energy)
 detail.set_instance_shader_parameter("pulse",energy)
 if work==0:
  aim=rotate_toward(aim,bearing,dt*4.)
  detail.rotation.y=aim+.028*sin(3.*t)
 elif work==2:
  lamp.light_energy=.24*energy
  detail.position.y=.054+.01*sin(t*2.5)
  detail.rotation.y=t*1.4
