# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Ceramic shells and luminous ribs. Forward is -Z, dimensions in metres.
const Form=preload("res://addons/avatar/lumi/form.gd")
const BRASS=Color("e29d52")
const INK=Color("181a39")
const GLASS=Color("146484")
const PEARL=Color("ffe5b8")
const JADE=Color("49ffdb")
const HONEY=Color("ffbb53")
const LEAF=Color("2e9593")
const CORAL=Color("d74749")
static var library:={}
var kind:int
var body:=MeshInstance3D.new()
var wheel:=MeshInstance3D.new()

func build(role:int)->void:
 kind=role
 if not library.has(kind):
  var g:=Form.new()
  var moving:=Form.new()
  match kind:
   -1:beacon(g,moving)
   0:skiff(g,moving)
   1:freighter(g,moving)
   2:tender(g,moving)
  library[kind]=[g.bake(),moving.bake()]
 body.mesh=library[kind][0];wheel.mesh=library[kind][1]
 for part in [body,wheel]:
  add_child(part)
  part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func shine(pulse:float,time:float)->void:
 body.set_instance_shader_parameter("pulse",.74+2.75*pulse)
 wheel.set_instance_shader_parameter("pulse",.95+4.2*pulse)
 match kind:
  -1:
   wheel.rotation=Vector3(.25*sin(time*.56),fposmod(time*.38,TAU),.18)
   body.rotation.y=fposmod(-time*.23,TAU)
  0:wheel.rotation.z=.19*sin(time*.68)
  1:wheel.rotation.x=.072*sin(time*1.12)
  2:wheel.rotation.y=fposmod(time*.4,TAU)

static func core(g:Form,at:Vector3,scale:float,dye:Color)->void:
 g.oval(at,Vector3(.76,1.21,.76)*scale,dye,1.4,.15,Basis.IDENTITY,22)
 for sign_y in [-1.,1.]:
  g.hoop(at+Vector3.UP*.78*sign_y*scale,Vector3.RIGHT*.62*scale,Vector3.BACK*.62*scale,.06*scale,BRASS,.13,.8)

static func beacon(g:Form,rings:Form)->void:
 core(g,Vector3.ZERO,1.19,JADE)
 for k in 3:
  var tilt:=Basis(Vector3.UP,TAU*k/3.)*Basis(Vector3.BACK,.39)
  var r:=3.3+.3*k
  rings.hoop(Vector3.ZERO,tilt.x*r,tilt.y*r,.085,BRASS,.12,.71,56)
  rings.hoop(Vector3.ZERO,tilt.x*(r-.15),tilt.y*(r-.15),.024,JADE,.84,.2,56)
  rings.oval(tilt.y*r,Vector3.ONE*.19,HONEY,1.)
 for s in [-1.,1.]:
  var tip:Vector3=Vector3.UP*5.*s
  g.oval(tip,Vector3(1.28,.72,1.28),INK,.06,.52)
  g.hoop(tip,Vector3.RIGHT*1.38,Vector3.BACK*1.38,.14,BRASS,.2,.6)
  for j in 6:
   var radial:=Vector3.BACK.rotated(Vector3.UP,j*TAU/6.)
   var at:=tip+radial*.86
   g.pipe([at,at+radial*.67+Vector3.UP*s*.74,tip+Vector3.UP*s*2.1],.09,BRASS,.12,.5)
   g.oval(at+Vector3.UP*.47*s,Vector3.ONE*.19,JADE,1.7)
  g.oval(tip+Vector3.UP*1.22*s,Vector3(.31,1.22,.31),HONEY,.85)

static func engine(g:Form,p:Vector3,size:float)->void:
 g.oval(p,Vector3(.46,.45,1.5)*size,INK,.07,.6)
 for i in 4:
  g.hoop(p+Vector3.BACK*(.43+.26*i)*size,Vector3.RIGHT*(.49-.03*i)*size,Vector3.UP*(.49-.03*i)*size,.063*size,JADE if i%2 else BRASS,.82 if i%2 else .07,.4)
 g.oval(p+Vector3.BACK*1.61*size,Vector3(.26,.26,.69)*size,JADE,1.35)

# Curved glazing and structural frames share a single ellipsoid so that
# the lines stay attached to the windows while the vessel banks.
static func cockpit(g:Form,centre:Vector3,radius:Vector3,dye:Color)->void:
 g.oval(centre,radius,dye,.17,.6,Basis.IDENTITY,36)
 for lat in [-.18,.18,.84]:
  var cap:=centre+Vector3.UP*radius.y*sin(lat)
  g.hoop(cap,Vector3.RIGHT*radius.x*(cos(lat)+.009),Vector3.BACK*radius.z*(cos(lat)+.009),.052 if lat<.8 else .033,BRASS,.16,.62,48)
 for i in 12:
  var angle:float=TAU*(i+.5)/12.
  var line:=PackedVector3Array()
  for j in 11:
   var lat:=-.18+j*.102
   line.append(centre+radius*Vector3(sin(angle)*cos(lat),sin(lat),cos(angle)*cos(lat))*1.009)
  g.pipe(line,.046,BRASS,.16,.63)
  var pt:=centre+radius*Vector3(sin(angle),0.,cos(angle))*1.014
  g.oval(pt,Vector3(.14,.065,.085),JADE,.94,.19,Basis(Vector3.UP,angle))
 g.oval(centre+Vector3.UP*radius.y*.76,Vector3(radius.x*.65,.11,radius.z*.65),INK,.1,.48)
 g.hoop(centre+Vector3.UP*(radius.y*.76+.07),Vector3.RIGHT*radius.x*.51,Vector3.BACK*radius.z*.51,.035,JADE,.99)

static func skiff(g:Form,sail:Form)->void:
 g.oval(Vector3.ZERO,Vector3(2.56,1.13,5.1),PEARL,.13,.41,Basis.IDENTITY,36)
 cockpit(g,Vector3(0,.76,-1.39),Vector3(2.06,1.04,3.25),GLASS)
 for i in 24:
  var angle:=TAU*i/24.
  g.oval(Vector3(sin(angle)*2.54,-.18,cos(angle)*5.02),Vector3(.13,.071,.097),INK,.07,0.,Basis(Vector3.UP,angle))
 g.hoop(Vector3.DOWN*.32,Vector3.RIGHT*2.46,Vector3.BACK*4.9,.036,JADE,.93,.2,44)
 g.hoop(Vector3.ZERO,Vector3.RIGHT*2.61,Vector3.BACK*5.2,.12,BRASS,.18,.77,48)
 sail.hoop(Vector3.ZERO,Vector3.RIGHT*4.9,Vector3.BACK*6.07,.046,JADE,1.05,.0,64)
 for sign_x in [-1.,1.]:
  engine(g,Vector3(sign_x*.96,0,3.79),1.08)
  sail.oval(Vector3(sign_x*4.9,0,0),Vector3.ONE*.28,HONEY,1.23)
  for i in 3:
   var base:=Basis(Vector3.UP,sign_x*(.47+.16*i))*Basis(Vector3.RIGHT,-.4+.4*i)
   var start:=Vector3(sign_x*1.3,0,1.4)
   sail.oval(start+base.z*2.48,Vector3(.67,.18,2.95),[PEARL,BRASS,LEAF][i],.17,.35,base,22)
   sail.pipe([start,start+base.z*3.+base.y*.18,start+base.z*5.29],.043,JADE,.88)

static func freighter(g:Form,fins:Form)->void:
 g.oval(Vector3.ZERO,Vector3(3.3,1.77,5.16),LEAF,.14,.6,Basis.IDENTITY,34)
 cockpit(g,Vector3(0,.63,-3.),Vector3(2.43,1.23,2.44),INK)
 g.hoop(Vector3.ZERO,Vector3.RIGHT*3.46,Vector3.BACK*5.55,.18,BRASS,.1,.61,48)
 for s in [-1.,1.]:
  engine(g,Vector3(s*1.68,0,3.68),1.31)
  for i in 3:
   var p:=Vector3(s*2.36,-.69,i*1.84-1.7)
   g.box(p,Vector3(.96,.85,.83),Color("bc6232"),.42)
   g.box(p+Vector3(s*.94,0,0),Vector3(.06,.16,.5),HONEY)
   g.oval(Vector3(1.01*s,.86+.14*i,-4.74+.23*i),Vector3(.22,.13,.2),JADE,1.)
  for k in 6:
   var base:=Basis(Vector3.UP,s*(1.83-.34*k))*Basis(Vector3.RIGHT,-.12-.038*k)
   var start:=Vector3(1.54*s,.53,-.76)
   var size:=5.78+.96*sin(k*PI/5.)
   for j in 15:
    var t:=j/14.
    var p:=start+base.z*size*t+Vector3.UP*1.12*sin(t*PI)
    var w:=.016+.98*sin(t*PI*.94)
    fins.ring(p,base.x*w,base.y*(.045+.075*w),LEAF.lerp(Color("ff9766"),smoothstep(.56,1.,t)),12,.16)
    if j:fins.join(12)
   var edge:=PackedVector3Array()
   for j in 15:
    var t:=j/14.
    edge.append(start+base.z*size*t+Vector3.UP*(1.12*sin(t*PI)+.092))
   fins.pipe(edge,.041,PEARL,.88)

static func tender(g:Form,rotor:Form)->void:
 g.oval(Vector3.ZERO,Vector3(4.02,1.38,4.02),INK,.16,.51,Basis.IDENTITY,36)
 core(g,Vector3.UP*2.73,1.13,HONEY)
 for i in 12:
  var base:=Basis(Vector3.UP,TAU*i/12.)
  var at:=base.z*3.01+Vector3.UP*.68
  var tilt:=base*Basis(Vector3.RIGHT,.33)
  g.oval(at,Vector3(1.22,.68,3.13),CORAL if i%2 else Color("eb614f"),.11,.38,tilt,24)
  g.hoop(at,tilt.x*1.23,tilt.z*3.16,.06,BRASS,.42,.4,32)
  var trim:=PackedVector3Array()
  for j in 16:
   var u:=j*PI/15.
   trim.append(at+tilt.y*(.69*sin(u))+tilt.z*(3.135*cos(u)))
  g.pipe(trim,.043,BRASS,.29,.6)
  var glass:=at+tilt.z*2.72+tilt.y*.335
  g.oval(glass,Vector3(.372,.094,.44),INK,.1,.26,tilt)
  g.oval(glass+tilt.y*.078,Vector3(.21,.067,.21),HONEY,1.04,.1,tilt)
  g.oval(base.z*3.87-Vector3.UP*.44,Vector3(.37,.19,.31),HONEY,1.)
  if i%3==0:
   var end:=base.z*4.53-Vector3.UP*2.51
   rotor.pipe([base.z*5.86,base.z*5.78-Vector3.UP*1.29,end],.063,BRASS,.45)
   core(rotor,end,.51,HONEY)
 for k in 6:
  var axis:=Vector3.BACK.rotated(Vector3.UP,k*PI/3.)
  rotor.pipe([axis*1.54+Vector3.UP*1.97,axis*1.31+Vector3.UP*3.46,Vector3.UP*4.26],.072,BRASS,.26,.51)
 rotor.oval(Vector3.UP*4.26,Vector3(.41,.21,.41),HONEY,1.2)
 for y in [1.97,3.46]:
  rotor.hoop(Vector3.UP*y,Vector3.RIGHT*1.53,Vector3.BACK*1.53,.11,BRASS,.69,.3)
 for s in [-1.,1.]:engine(g,Vector3(s*1.61,-.71,3.11),1.21)
