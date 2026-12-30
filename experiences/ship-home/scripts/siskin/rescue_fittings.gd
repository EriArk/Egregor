# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local +Z faces the suit. One indexed surface per rigid assembly. Only
## the seated SDK actors, the sliding shield and the change of state move.
const Metal=preload("../folds/metalwork.gd")
const Actor=preload("../lantern/performer.gd")
const Incident=preload("incident.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const INK:=Color("101b28")
const STEEL:=Color("8bafbc")
const BONE:=Color("eee1bb")
const TEAL:=Color("307779")
const RUST:=Color("94412c")
const HONEY:=Color("f69c36")
const MINT:=Color("63ffcd")
const SEAT:=Vector3(.395,.235,-.19)
var paint:=Metal.finish(MINT)
var riders:Array[Actor]=[]
var shield:Node3D
var loose:MeshInstance3D
var last_pose:=-1.
var opening:=-1.
var occupied:=false

func block(m:Metal,p:Vector3,size:Vector3,c:Color,lit:=.18,metal:=.18) -> void:
 m.box(p,X*size.x*.5,Y*size.y*.5,Z*size.z*.5,c,lit,metal)

func bolt(m:Metal,p:Vector3,r:=.032) -> void:
 m.lathe(p-Z*.018,p+Z*.007,r*1.3,r*1.3,INK,10,.1,.5,true)
 m.lathe(p+Z*.007,p+Z*.021,r,r,STEEL,6,.18,.8,true)

func battery(frame:Node3D,jumper:Node3D) -> void:
 var rack:=Metal.new()
 var link:=Metal.new()
 for side:int in [-1,1]:
  # Copper combs join the six ceramic cells behind the terminal shoes.
  for end:int in [-1,1]:
   block(rack,Vector3(side*.615,end*.522,-.2),Vector3(.77,.115,.29),INK)
   block(rack,Vector3(side*.615,end*.49,-.092),Vector3(.73,.062,.13),HONEY,.2,.68)
   bolt(rack,Vector3(side*.93,end*.49,-.025))
  for i in 3:
   var cell:=Vector3(side*(.36+i*.249),0,-.19)
   rack.lathe(cell-Y*.41,cell+Y*.41,.109,.109,BONE,14,.25,.29)
   for end:int in [-1,1]:
    var d:=Y*end
    rack.lathe(cell+d*.343,cell+d*.406,.116,.116,TEAL,14,.16,.42)
    rack.lathe(cell+d*.406,cell+d*.468,.108,.068,STEEL,14,.15,.78,true)
   block(rack,cell+Z*.106,Vector3(.066,.516,.021),INK)
   block(link,cell+Z*.12,Vector3(.03,.456,.012),MINT,1.)
  var hub:=X*side*.32
  rack.lathe(hub-Z*.135,hub-Z*.035,.187,.169,INK,16,.12,.38,true)
  rack.lathe(hub-Z*.035,hub+Z*.018,.15,.124,RUST,16,.24,.6,true)
  rack.lathe(hub+Z*.018,hub+Z*.061,.108,.095,HONEY,12,.43,.68,true)
  # The broken tips frame the actual Mender target at the origin.
  var tip:=Vector3(side*.096,-.014*side,-.031)
  rack.bar(hub-Z*.036,tip,.055,.105,HONEY,.24,.52)
  rack.bar(tip,tip+Vector3(-side*.041,.024*side,0),.062,.101,Color("402725"))
  link.lathe(hub+Z*.052,hub+Z*.109,.095,.098,STEEL,12,.22,.8,true)
  bolt(link,hub+Z*.11,.046)
  for end:int in [-1,1]:
   block(link,Vector3(side*.161,end*.04,.08),Vector3(.322,.054,.044),HONEY,.34,.72)
 # Scorched insulation remains behind the bypass after emergency repair.
 block(rack,Vector3(0,0,-.26),Vector3(.39,.82,.38),INK)
 for i in 5:
  var x:=(i-2)*.073
  var length_m:=.15+.071*cos(i*2.6)
  block(rack,Vector3(x,.35-length_m*.5,-.062),Vector3(.05,length_m,.02),Color("58362b"))
 block(link,Z*.091,Vector3(.238,.164,.065),TEAL)
 block(link,Z*.127,Vector3(.176,.046,.012),MINT,1.)
 rack.node(frame,"Accumulator",paint)
 link.node(jumper,"Bypass",paint)

func cradle(frame:Node3D,pod:Node3D,slide:Node3D) -> void:
 shield=slide
 var shell:=Metal.new()
 var belts:=Metal.new()
 var released:=Metal.new()
 var cast:=Incident.new()
 for side:int in [-1,1]:
  var seat:=Vector3(SEAT.x*side,SEAT.y,SEAT.z)
  chair(shell,belts,released,seat)
  # Veika has the left seat looking out of the pod.
  var person:Dictionary=cast.member(1 if side==1 else 0)
  passenger(pod,person,seat,side)
  var rail:=Vector3(side*.809,.5,.056)
  block(shell,rail,Vector3(.086,1.88,.286),TEAL)
  block(shell,rail+Z*.151,Vector3(.047,1.76,.026),STEEL,.22,.78)
  for y:float in [-.12,1.12]:
   var catch:=Vector3(side*.808,y,.193)
   block(shell,catch,Vector3(.143,.166,.091),HONEY,.3,.5)
   bolt(shell,catch+Z*.044)
  block(shell,Vector3(side*.438,1.355,-.13),Vector3(.815,.323,.674),BONE,.34)
  block(shell,Vector3(side*.484,1.348,.214),Vector3(.48,.11,.021),INK)
  block(shell,Vector3(side*.484,1.348,.228),Vector3(.393,.039,.016),MINT,.94)
  block(shell,Vector3(side*.69,-.84,.198),Vector3(.262,1.282,.022),TEAL)
  for y:float in [-.46,-1.25]:
   bolt(shell,Vector3(side*.69,y,.212),.047)
  for i in 5:
   block(shell,Vector3(side*.69,-.69-.077*i,.219),Vector3(.184,.042,.029),INK)
 block(shell,Vector3(0,1.351,.18),Vector3(.387,.329,.103),INK)
 for size:Vector3 in [Vector3(.238,.07,.02),Vector3(.07,.238,.02)]:
  block(shell,Vector3(0,1.352,.241),size,MINT,1.)
 # A hollow pocket behind the apron takes the glass below the seats.
 block(shell,Vector3(0,-.882,-.201),Vector3(1.64,1.402,.56),INK)
 block(shell,Vector3(0,-.881,.228),Vector3(1.1,1.387,.035),BONE,.3)
 block(shell,Vector3(0,-.224,.243),Vector3(1.614,.087,.04),HONEY,.27,.45)
 block(shell,Vector3(0,-1.517,.238),Vector3(1.614,.091,.042),STEEL,.23,.62)
 # The handle seats in the dark recess once the pressure catches let go.
 block(shell,Vector3(0,-.565,.248),Vector3(.578,.184,.009),INK)
 block(belts,Vector3(0,-.565,.261),Vector3(.476,.082,.02),HONEY,.35,.54)
 block(released,Vector3(0,-.618,.261),Vector3(.476,.052,.02),STEEL,.24,.63)
 for side:int in [-1,1]:
  bolt(shell,Vector3(side*.367,-.565,.247))
  block(shell,Vector3(side*.302,-1.295,.251),Vector3(.309,.036,.01),STEEL)
 for i in 4:
  var p:=Vector3(.152+i*.062,-.35-i*.023,.249)
  shell.bar(p,p+Vector3(.044+.027*i,.021,0),.006,.012,STEEL)
 shell.node(frame,"RecoverySeats",paint)
 belts.node(pod,"Fastened",paint)
 loose=released.node(slide.get_parent() as Node3D,"Unbuckled",paint)
 loose.hide()
 canopy()

func chair(shell:Metal,belts:Metal,released:Metal,seat:Vector3) -> void:
 block(shell,seat+Vector3(0,.284,-.232),Vector3(.637,.916,.096),TEAL)
 block(shell,seat+Vector3(0,.57,-.175),Vector3(.487,.339,.059),INK)
 block(shell,seat+Vector3(0,.148,-.144),Vector3(.47,.337,.132),STEEL)
 block(shell,seat+Vector3(0,-.056,-.016),Vector3(.532,.111,.431),TEAL)
 block(shell,seat+Vector3(0,-.201,.023),Vector3(.474,.046,.364),STEEL,.18,.58)
 # Open helmet fixed to the headrest, leaving the SDK eyes unobstructed.
 var crown:=seat+Vector3(0,.555,.058)
 shell.arc(crown,-X,Y,.236,.306,BONE,0.,PI,16,.38,.4)
 shell.arc(crown+Z*.004,-X,Y,.228,.245,INK,0.,PI,16)
 for i in 12:
  var a:=PI*i/12.
  var b:=PI*(i+1)/12.
  var centre:=crown-Z*.094
  shell.bar(centre+Vector3(cos(a),sin(a),0)*.278,centre+Vector3(cos(b),sin(b),0)*.278,.187,.051,TEAL)
 for side:int in [-1,1]:
  var cup:=seat+Vector3(side*.259,.555,.012)
  shell.lathe(cup-X*side*.046,cup+X*side*.051,.107,.103,INK,12,.13,.32,true)
  shell.lathe(cup+X*side*.05,cup+X*side*.079,.094,.081,BONE,12,.29,.6,true)
  block(shell,cup+Z*.099,Vector3(.059,.069,.016),MINT,.8)
  block(shell,cup+Vector3(side*.046,0,-.134),Vector3(.055,.111,.265),STEEL)
  var anchor:=seat+Vector3(side*.15,.343,-.1)
  var shoulder:=seat+Vector3(side*.135,.335,.088)
  var buckle:=seat+Vector3(0,.137,.149)
  block(shell,anchor,Vector3(.107,.057,.08),INK)
  belts.bar(anchor,shoulder,.054,.032,INK)
  webbing(belts,shoulder,buckle)
  var tongue:=seat+Vector3(side*.189,.093,-.05)
  webbing(released,anchor+Z*.046,tongue)
  block(released,tongue,Vector3(.072,.072,.025),STEEL,.27,.75)
  block(released,tongue+Z*.015,Vector3(.043,.019,.009),INK)
 block(belts,seat+Vector3(0,.137,.166),Vector3(.112,.084,.034),STEEL,.36,.63)
 block(belts,seat+Vector3(0,.137,.187),Vector3(.067,.047,.012),RUST,.55)

func webbing(m:Metal,a:Vector3,b:Vector3) -> void:
 var across:=a.direction_to(b).cross(Z).normalized()
 m.box((a+b)*.5,across*.031,(b-a)*.5,Z*.011,INK)
 m.box((a+b)*.5+Z*.012,across*.017,(b-a)*.5,Z*.003,HONEY,.41)

func passenger(pod:Node3D,person:Dictionary,seat:Vector3,side:int) -> void:
 var actor:=Actor.new()
 pod.add_child(actor)
 actor.position=seat
 actor.dress(person.id,person.model,person.wardrobe,person.uniform,true)
 riders.append(actor)
 for part:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
  part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  part.lod_bias=.4
  if part.name==&"Hat":part.hide()
 actor.glance(0.,.095,-side*.08,.02)
 actor.hand(false,seat+Vector3(-.173,.18,.148),-.18)
 actor.hand(true,seat+Vector3(.174,.237 if side==1 else .16,.163),.19)
 if side==1:
  var stub:=Metal.new()
  var grip:=seat+Vector3(.169,.224,.194)
  block(stub,grip,Vector3(.113,.154,.008),BONE,.52)
  block(stub,grip+Vector3(0,.045,.006),Vector3(.113,.022,.005),RUST,.44)
  stub.lathe(grip+Z*.005,grip+Z*.011,.012,.012,INK,8,.1,.0,true)
  stub.node(pod,"PunchedTicket",paint)

func canopy() -> void:
 var glass:=Metal.new()
 var lock:=Metal.new()
 var height:=Y*1.375
 for i in 16:
  var u:=(i-8)*.125
  var v:=u+.125
  var a:=Vector3(.778*u,-.18,.194-.087*u*u)
  var b:=Vector3(.778*v,-.18,.194-.087*v*v)
  var normal:=(b-a).cross(Y).normalized()
  # The tram glass uses UV.y for the seal at the top and bottom.
  var first:=glass.traits.size()
  glass.face(a,a+height,b+height,b,normal,Color.WHITE)
  glass.traits[first+1]=Vector2(0,1)
  glass.traits[first+2]=Vector2(1,1)
  glass.traits[first+3]=Vector2(1,0)
  lock.bar(a+height,b+height,.042,.057,STEEL,.24,.7)
 var film:=ShaderMaterial.new()
 film.shader=preload("res://shaders/tram_glass.gdshader")
 film.set_shader_parameter("grain",preload("../field_noise.gd").texture())
 glass.node(shield,"CurvedGlass",film)
 lock.node(shield,"Seal",paint)

func sync(empty:bool,clock:float) -> void:
 loose.visible=empty
 if empty:
  if occupied:opening=clock
  occupied=false
  var travel:=smoothstep(0.,.52,clock-opening) if opening>=0. else 1.
  shield.position.y=-1.39*travel
  shield.visible=travel<1.
  return
 occupied=true
 shield.show()
 shield.position.y=0.
 if clock>=last_pose and clock-last_pose<.08:return
 last_pose=clock
 if not shield.is_visible_in_tree():return
 var camera:=shield.get_viewport().get_camera_3d()
 if camera and camera.global_position.distance_squared_to(shield.global_position)>144.:return
 for actor in riders:
  var side:=signf(actor.position.x)
  actor.glance(clock,.095,-side*(.08+.07*sin(clock*.81+side)),.02)
