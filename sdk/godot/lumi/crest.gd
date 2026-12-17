# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Social signals are anatomy. All points are local to the moving skull.
const Form=preload("form.gd")
const FACE=preload("face.gdshader")
const PEARL=Color("ffdf8f")
const MINT=Color("6af7e9")
const AMBER=Color("ffae3d")
static var cache:={}
static var skull:SphereMesh
var skin:ShaderMaterial
var kind:int
var moving:Array[MeshInstance3D]=[]
var fixed:MeshInstance3D
var phase:=0.
var energy:=1.

func part(tag:String,builder:Callable)->MeshInstance3D:
 if not cache.has(tag):
  var g:=Form.new()
  builder.call(g)
  cache[tag]=g.bake()
 var item:=MeshInstance3D.new()
 item.mesh=cache[tag];item.name=tag
 add_child(item)
 return item

func build(branch:int)->void:
 kind=branch
 if not skull:
  skull=SphereMesh.new()
  skull.radius=1.;skull.height=2.;skull.radial_segments=48;skull.rings=28
 skin=ShaderMaterial.new()
 skin.shader=FACE;skin.set_shader_parameter("lineage",kind)
 var face:=MeshInstance3D.new()
 face.mesh=skull;face.material_override=skin
 face.scale=[Vector3(.189,.156,.156),Vector3(.168,.167,.153),Vector3(.184,.147,.156)][kind]
 face.name="Face"
 add_child(face)
 if kind==0:
  fixed=part("Crown",crown)
  var orbit:=part("Orbit",func(g):g.hoop(Vector3.ZERO,Vector3.RIGHT*.314,Vector3.BACK*.231,.00163,MINT,1.8,0.,80))
  moving.append(orbit)
  for i in 2:
   moving.append(part("Satellite",func(g):g.oval(Vector3.ZERO,Vector3.ONE*.016,PEARL,1.4,.22,Basis.IDENTITY,18)))
 elif kind==1:
  fixed=part("Crest",wave)
  for s in [-1.,1.]:
   var fin:=part("Fan"+str(int(s)),sail.bind(s))
   fin.position=Vector3(s*.14,-.018,-.018)
   moving.append(fin)
 else:
  fixed=part("Bell",bell)
  for s in [-1.,1.]:
   var lure:=part("Lure"+str(int(s)),feeler.bind(s))
   lure.position=Vector3(.227*s,.081,.092)
   moving.append(lure)

static func plume(g:Form,points:Array,widths:Array,deep:float,col:Color,tip:Color)->void:
 for i in points.size():
  var t:=float(i)/(points.size()-1)
  var v:Vector3=(points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]).normalized()
  var across:=v.cross(Vector3.BACK).normalized()
  g.ring(points[i],across*widths[i],across.cross(v)*widths[i]*deep,col.lerp(tip,t),16,.09*t)
  if i:g.join(16)

func crown(g:Form)->void:
 var base:=Color("483470")
 var lilac:=Color("ab94e7")
 plume(g,[Vector3(.068,.089,-.022),Vector3(.012,.124,-.035),Vector3(-.039,.157,-.054),Vector3(-.096,.183,-.079),Vector3(-.148,.197,-.109),Vector3(-.207,.185,-.135)],
  [.046,.058,.057,.043,.025,.001],1.93,base,lilac)
 for s in [-1.,1.]:
  plume(g,[Vector3(.066*s,-.036,-.055),Vector3(.142*s,-.041,-.058),Vector3(.193*s,-.036,-.055),Vector3(.24*s,-.012,-.078),Vector3(.263*s,.028,-.082)],
   [.048,.057,.043,.024,.001],1.61,base,lilac)
  plume(g,[Vector3(.066*s,-.054,-.091),Vector3(.118*s,-.074,-.09),Vector3(.158*s,-.085,-.096),Vector3(.21*s,-.075,-.131),Vector3(.232*s,-.058,-.154)],
   [.032,.039,.027,.016,.001],1.53,base,Color("8371ce"))

func wave(g:Form)->void:
 plume(g,[Vector3(0,.082,-.031),Vector3(.009,.119,-.057),Vector3(.051,.146,-.105),Vector3(.095,.167,-.164),Vector3(.135,.157,-.213),Vector3(.15,.109,-.236)],
  [.087,.075,.057,.038,.026,.001],1.29,Color("27797a"),Color("62dbc5"))

static func rib(s:float,t:float,k:float)->Vector3:
 var angle:=lerpf(-1.01,1.03,k)
 var scallop:=pow(absf(sin(k*PI*6.)),.68)
 var radius:=(.187+.028*sin(angle)-.029*scallop)*t
 return Vector3(s*(cos(angle)*radius+.012*t),sin(angle)*radius*.89,-.037*t+.019*scallop*t*t+.037*sin(t*PI))

func sail(g:Form,s:float)->void:
 var sea:=Color("218a90")
 var shell:=Color("ff9872")
 for row in 10:
  var t:=.001+row/9.
  for i in 49:
   var k:=float(i)/48.
   var hue:=sea.lerp(Color("89edcc"),smoothstep(.08,.76,t)).lerp(shell,smoothstep(.51,1.08,t+k*.09))
   g.vertex(rib(s,t,k),hue,.06+t*t*.24,.07)
  if row:g.join(49,false,s>0.)
 for j in 7:
  var line:=PackedVector3Array()
  for i in 10:line.append(rib(s,float(i)/9.,j/6.)+Vector3.BACK*.001)
  g.pipe(line,.0018 if j in [0,6] else .0012,PEARL,.41)
 var hem:=PackedVector3Array()
 for i in 49:hem.append(rib(s,1.,i/48.))
 g.pipe(hem,.00163,Color("ffc58c"),.4)
 g.oval(Vector3(s*.009,0,.024),Vector3(.014,.043,.017),Color("68d7be"),.22)

static func petal(a:float,t:float)->Vector3:
 var ripple:=cos(a*10.+.5)
 var r:=(.315+.013*ripple)*t
 return Vector3(r*sin(a),.205-.156*t*t+.027*ripple*t*t+.029*cos(a)*t,r*cos(a)*.872-.013)

func bell(g:Form)->void:
 var top:=Color("962650")
 var edge:=Color("fc6251")
 for row in 15:
  var t:=.001+row/14.
  for j in 100:
   var a:=TAU*j/100.
   var tint:=top.lerp(edge,t*t*.8+.16*cos(10.*a+.5))
   g.vertex(petal(a,t),tint,t*t*.14,.09)
  if row:g.join(100,true,true)
 var hem:=PackedVector3Array()
 for i in 100:hem.append(petal(TAU*i/100.,1.))
 g.pipe(hem,.006,Color("f36d51"),.28,0.,7,true)
 for row in 8:
  var t:=lerpf(.24,1.,row/7.)
  for j in 100:
   var a:=TAU*j/100.
   g.vertex(petal(a,t)-Vector3.UP*.034*(1.-t),Color("e67134").lerp(AMBER,.42*cos(a*20.)),.36,.0)
  if row:g.join(100)
 for i in 10:
  var a:=TAU*i/10.-.05
  var line:=PackedVector3Array()
  for j in 8:line.append(petal(a,lerpf(.23,1.,j/7.))+Vector3.UP*.001)
  g.pipe(line,.0028,Color("ee6556"),.13)
  if i%2:continue
  var seat:=petal(a,.37+.068*sin(a*2.))
  g.oval(seat,Vector3(.033,.024,.033),Color("b74529"),.1,.3)
  g.oval(seat+Vector3.UP*.013,Vector3(.022,.025,.022),AMBER,1.44)
 g.oval(Vector3(0,.197,-.013),Vector3(.081,.015,.078),top)

func feeler(g:Form,s:float)->void:
 var line:=PackedVector3Array()
 for i in 16:
  var t:=i/15.
  line.append(Vector3(s*(.033*sin(4.*t)-.005*t),-.199*t,.026*sin(2.*t)))
 g.pipe(line,.0037,AMBER,.66)
 g.oval(line[-1]+Vector3.UP*.012,Vector3(.014,.02,.014),Color("ed792a"),.36)
 g.oval(line[-1],Vector3.ONE*.018,PEARL,1.51,0.,Basis.IDENTITY,16)

func advance(dt:float,clock:float,eyes:Vector2,lids:float,mood:Vector3,talk:float,pace:float,pulse:float)->void:
 var curious:=mood.y
 var shy:=mood.z
 var joy:=mood.x
 energy=1.+.13*sin(clock*2.65)+.8*joy+.61*curious-.55*shy+talk*.52+2.3*pulse
 skin.set_shader_parameter("light_level",energy)
 skin.set_shader_parameter("feeling",mood)
 skin.set_shader_parameter("gaze",eyes)
 skin.set_shader_parameter("blink",lids)
 skin.set_shader_parameter("speaking",talk)
 fixed.set_instance_shader_parameter("pulse",energy)
 for node in moving:node.set_instance_shader_parameter("pulse",energy)
 var flutter:=sin(clock*3.2)+pace*.65*sin(clock*8.)
 if kind==0:
  phase=fposmod(phase+dt*(.93+2.78*curious+.84*joy-.59*shy+1.1*pulse),TAU)
  var rail:=moving[0]
  rail.position.y=.078+.007*flutter+.025*curious
  rail.rotation=Vector3(-.13+.048*sin(clock),0.,.16+sin(.72*clock)*.072+eyes.x*.06)
  for i in 2:
   var a:=phase+i*PI
   moving[i+1].position=rail.transform*Vector3(.314*cos(a),0,.231*sin(a))
 elif kind==1:
  for i in 2:
   var s:=1. if i else -1.
   moving[i].rotation=Vector3(.043*flutter,s*(.16+.75*shy-.25*curious+.096*flutter+.31*pace),s*(.04+.25*curious+.13*joy+.11*pulse-.44*shy+.06*flutter))
 else:
  fixed.rotation.x=sin(clock*2.1)*.026
  for i in 2:
   var s:=1. if i else -1.
   moving[i].rotation=Vector3(-.11-.15*pace+.093*sin(3.2*clock+i),0.,s*(.13+.23*joy+.26*curious+.107*flutter+.106*eyes.x*s))
