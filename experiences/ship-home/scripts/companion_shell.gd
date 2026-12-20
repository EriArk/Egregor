# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## +Z points towards the nose. All contacts are in the head frame.
const Cast=preload("res://scripts/companion_cast.gd")
const Antennae=preload("res://scripts/companion_ears.gd")
const INK:=Color("161e27")
const SHELL:=Color("455160")
const BRASS:=Color("ca8646")
const LIGHT:=Color("f7c483")
const CREAM:=Color("fff1d9")
const MINT:=Color("50efde")
const ICE:=Color("d2fff0")
const RED:=Color("ca271a")
const JOINT:=Color("31282b")
var metal:=Cast.lacquer(.21,.335,.055)
var glass:=Cast.lacquer(.24,.19)
var glow:=Cast.lacquer(.05,.29,.52)
const Lens=preload("res://scripts/companion_lens.gdshader")
var drive:=Cast.lacquer(.12,.27,.01)
var downlight:=SpotLight3D.new()
var piston:=Node3D.new()
var ears:Array[Node3D]=[]
var pupils:Array[Node3D]=[]
var apertures:Array[ShaderMaterial]=[]
var brows:Array[Node3D]=[]
var lids:Array[Node3D]=[]
var roots:=PackedVector3Array()
var normals:=PackedVector3Array()

# Continuous swept ceramic bridge. Attachment surfaces use the same profile.
func _bridge(x:float,y:float)->float:
 # A long sloping upper muzzle and a more abrupt return below the jaw.
 var width:=.20+.166*smoothstep(.09,.409,-y)
 var slope:=.325 if y>-.431 else .306
 var h:=(.66*exp(-pow((y+.431)/slope,2.))+.105*exp(-pow((y+.557)/.079,2.)))*smoothstep(-.67,-.599,y)
 return h*exp(-pow(x/width,2.))

func _z(x:float,y:float)->float:
 return .795*sqrt(maxf(.0,1.-pow((y-.068)/.738,2.)-pow(x/.91,2.)))+_bridge(x,y)

func _cowl(hull):
 var rows:=[]
 for i in 55:
  var a:=PI*(i/54.-.5)
  rows.append([0,.068+.738*sin(a),0,.91*cos(a),.795*cos(a)])
 hull.loft(rows,CREAM,88,Vector3.UP)
 for j in hull.points.size():
  var p:Vector3=hull.points[j]
  # Warm porcelain under the rolled rim, soft occlusion under the optics.
  var tint:=.18*smoothstep(-.31,-.64,p.y)
  tint+=.36*exp(-pow((absf(p.x)-.42)/.299,2.)-pow((p.y-.019)/.186,2.))*smoothstep(.29,.52,p.z)
  hull.colours[j]=CREAM.lerp(Color("955a39"),tint)
  if p.z<=0.:continue
  var w:=smoothstep(0.,.38,p.z)
  hull.points[j].z+=_bridge(p.x,p.y)*w
  if w>.01:
   var nx:=_z(p.x-.002,p.y)-_z(p.x+.002,p.y)
   var ny:=_z(p.x,p.y-.002)-_z(p.x,p.y+.002)
   hull.normals[j]=hull.normals[j].lerp(Vector3(nx,ny,.004).normalized(),w).normalized()

func build(head:Node3D):
 var hull:=Cast.new();var screen:=Cast.new();var lamps:=Cast.new()
 _cowl(hull)
 var z:=_z(0,-.357)+.011
 screen.loft([[0,-.449,z-.025,.01,.035],[0,-.408,z-.008,.058,.057],
 [0,-.365,z+.004,.104,.068],[0,-.332,z+.001,.119,.063],
 [0,-.31,z-.02,.106,.056],[0,-.283,z-.063,.016,.012]],Color("17161c"),24,Vector3.UP)
 _line(screen,Vector2(0,-.43),Vector2(0,-.456),Vector2(0,-.471),Vector2(0,-.494),.008,INK)
 for s in [-1.,1.]:
  _line(screen,Vector2(0,-.494),Vector2(.061*s,-.53),Vector2(.199*s,-.522),Vector2(.322*s,-.396),.009,JOINT)
  screen.dome(Vector3(.322*s,-.396,_z(.322,-.396)),Vector3(.014,.013,.016),JOINT)
  _line(hull,Vector2(0,.68),Vector2(.25*s,.57),Vector2(.618*s,.55),Vector2(.79*s,.105),.004,Color("966442"))
  _line(hull,Vector2(.335*s,.694),Vector2(.5*s,.64),Vector2(.609*s,.43),Vector2(.72*s,.26),.004,Color("966442"))
  _plates(hull,s)
  _eye(head,s)
 for i in [-1,0,1]:
  _mark(hull,i)
 Antennae.build(head,ears,hull,lamps,metal)
 _sockets(hull,head)
 _service(hull,lamps)
 hull.draw_on(head,"Ceramic",metal)
 screen.draw_on(head,"Muzzle",glass)
 lamps.draw_on(head,"Lightguides",glow)

# Lay a continuous thin inlay on the curved face. The perpendicular in
# the XY plane and the local depth span each little cross section.
func _line(part,a:Vector2,b:Vector2,c:Vector2,d:Vector2,r:float,tint:Color):
 var first:int=part.points.size()
 for k in 33:
  var t:=k/32.
  var pt:=a.bezier_interpolate(b,c,d,t)
  var axis:=a.bezier_derivative(b,c,d,t).normalized()
  var bx:=Vector3(axis.y,-axis.x,0.)
  var by:=Vector3.FORWARD
  var centre:=Vector3(pt.x,pt.y,_z(pt.x,pt.y)+.003)
  for j in 6:
   var direction:=bx*cos(TAU*j/6.)+by*sin(TAU*j/6.)
   part.points.append(centre+direction*r)
   part.normals.append(direction)
   part.colours.append(tint)
   if k:
    var m:=first+k*6+j
    var n:=first+k*6+(j+1)%6
    part.indices.append_array(PackedInt32Array([m-6,m,n-6,n-6,m,n]))

func _plates(hull,s:float):
 # Interlocking cheek vanes: pearl armour over a fine bronze return.
 for k in 2:
  var rows:=[]
  for j in 17:
   var f:=j/16.
   var x:float=lerpf(.36,[1.095,1.118][k],f)
   var y:float=[-.14,-.335][k]+[.115,.108][k]*pow(f,4.4)+.047*sin(1.93*PI*f)
   var z:float=[.502,.513][k]-.475*pow(f,1.4)
   var bow:=pow(maxf(0.,sin(PI*f)),.68)
   var w:float=bow*[.154,.165][k]
   rows.append([x*s,y,z,w*1.42,w*.89,CREAM.lerp(Color("b58a68"),.19*(1.-f))])
  if s<0:rows.reverse()
  hull.loft(rows,CREAM,20,Vector3.RIGHT)
 var hinge:=Vector3(.555*s,-.289,.643)
 var axis:=Vector3(.56*s,-.078,.83)
 hull.pipe(hinge-axis*.085,hinge+axis*.024,.041,BRASS,.037,16)
 hull.pipe(hinge+axis*.016,hinge+axis*.03,.02,JOINT,-1.,6)
 # Recessed service port at the temple.
 var a:=Vector3(.827*s,.109,-.187);var v:=Vector3(.969*s,.03,-.244)
 for step in [[.0,.061,.152,JOINT],[.047,.09,.128,BRASS],[.073,.105,.102,INK],[.097,.116,.061,LIGHT]]:
  hull.pipe(a+v*step[0],a+v*step[1],step[2],step[3],-1.,24)

func _mark(hull,i:int):
 var rows:=[]
 for j in 15:
  var f:=j/14.
  var x:=i*lerpf(.091,.201,f)
  var y:=lerpf(.339,.635,f)-absf(i)*(.005+.129*f)
  var radius:=pow(maxf(0.,sin(PI*f)),.86)
  rows.append([x,y,_z(x,y)+.001,radius*(.054-.013*absf(i)),radius*.035])
 hull.loft(rows,RED,16,Vector3.UP)

# Follow the cheek curvature at the corners. A simple plane leaves the
# shutters hanging outside the shell at a three-quarter angle.
func _seat(part,base:Node3D,offset:float):
 for i in part.points.size():
  var pt:Vector3=part.points[i]
  var h:Vector3=base.transform*Vector3(pt.x,pt.y,0)
  pt.z+=(_z(h.x,h.y)-h.z)*.93+offset
  part.points[i]=pt

func _eye(head:Node3D,s:float):
 var cradle:=Node3D.new();head.add_child(cradle)
 cradle.name="OpticL" if s<0 else "OpticR"
 cradle.position=Vector3(.417*s,.008,.718)
 cradle.rotation.y=.536*s
 var pivot:=Node3D.new();cradle.add_child(pivot);pupils.append(pivot)
 var bezel:=Cast.new()
 var lens:=Cast.new()
 var upper:=[]
 var lower:=[]
 var pane:=[]
 for j in 33:
  var t:=j/32.
  var x:=s*lerpf(-.292,.297,t)
  var band:=pow(maxf(0.,sin(PI*t)),1.24)
  var lo:=lerpf(-.086,.004,t)-.096*band+.011*sin(TAU*t)
  var hi:=lerpf(-.086,.004,t)+.173*band
  var z:=.011+.04*band
  upper.append([x,hi,z,.017+.016*band,.008+.034*band])
  lower.append([x,lo,z,.014,.011])
  pane.append([x,(hi+lo)*.5,z-.009,.024*band,.5*(hi-lo)])
 upper.append([.355*s,.035,.016,.017,.014])
 upper.append([.40*s,.067,.004,.001,.001])
 if s<0:
  upper.reverse();lower.reverse();pane.reverse()
 bezel.loft(upper,Color("201c21"),12,Vector3.RIGHT)
 bezel.loft(lower,Color("37292a"),10,Vector3.RIGHT)
 _seat(bezel,cradle,0.)
 bezel.draw_on(pivot,"Enamel",glass)
 lens.loft(pane,CREAM,24,Vector3.RIGHT)
 var coating:=ShaderMaterial.new()
 coating.shader=Lens
 apertures.append(coating)
 _seat(lens,cradle,0.)
 lens.draw_on(pivot,"Iris",coating)
 var brow:=Node3D.new();cradle.add_child(brow);brows.append(brow)
 var arc:=Cast.new()
 var rows:=[]
 for j in 21:
  var t:=j/20.
  var x:=s*lerpf(-.225,.303,t)
  var y:=.211+.075*sin(t*PI)-.015*t
  var point:=Vector3(x,y,.004)
  var width:=pow(maxf(0.,sin(t*PI)),.64)*(1.42-t)
  rows.append([point.x,point.y,point.z,width*.024,width*.031])
 if s<0:rows.reverse()
 arc.loft(rows,Color("8c5237"),12,Vector3.RIGHT)
 _seat(arc,cradle,.006)
 arc.draw_on(brow,"Brow",metal)
 var shut:=Node3D.new();cradle.add_child(shut);lids.append(shut)
 var line:=Cast.new()
 rows=[]
 for j in 21:
  var t:=j/20.;var x:float=s*(t-.5)*.55
  var y:float=.126*sin(PI*t)-.104+.069*t
  rows.append([x,y,.03-.045*pow(t*2.-1.,2.),.018,.039*sin(PI*t)])
 if s<0:rows.reverse()
 line.loft(rows,INK,10,Vector3.RIGHT)
 _seat(line,cradle,.018)
 line.draw_on(shut,"Closed",metal)

func thruster(lift:float,lit:bool):
 var travel:=smoothstep(.03,.89,lift)
 piston.position.y=-.163*travel
 var power:=travel if lit else 0.
 drive.emission_energy_multiplier=power*1.86
 if downlight.visible!=(power>.01):downlight.visible=power>.01
 downlight.light_energy=power*.135

func _sockets(hull,head):
 for pair in [[Vector3(.39,-.56,-.08),Vector3(.39,-.9,.16)],
  [Vector3(.47,-.32,-.61),Vector3(.62,-.34,-.71)]]:
  for s in [-1.,1.]:
   var mirror:=Vector3(s,1,1)
   var u:Vector3=(pair[1]*mirror).normalized()
   var anchor:Vector3=pair[0]*mirror
   hull.pipe(anchor-u*.22,anchor+u*.046,.295,JOINT,.277,24)
   hull.pipe(anchor-u*.04,anchor+u*.113,.267,BRASS,.256,24)
   hull.pipe(anchor+u*.076,anchor+u*.16,.249,INK,.237,24)
   roots.append(anchor+u*.12);normals.append(u)
 # The telescoping throat tucks into the socket when the head settles.
 piston.name="Compensator";head.add_child(piston)
 var rim:=Cast.new();var d:=Cast.new()
 hull.loft([[0,-.676,0,.24,.24,INK],[0,-.63,0,.288,.288,BRASS],[0,-.585,0,.28,.28,BRASS]],INK,32,Vector3.UP)
 rim.loft([[0,-.807,0,.002,.002,INK],[0,-.805,0,.18,.18,INK],[0,-.801,0,.216,.216,BRASS],
 [0,-.777,0,.229,.229,LIGHT],[0,-.715,0,.234,.234,BRASS],[0,-.702,0,.244,.244,INK],
 [0,-.677,0,.224,.224,INK],[0,-.669,0,.205,.205,BRASS],[0,-.61,0,.205,.205,JOINT],[0,-.59,0,.213,.213,BRASS],[0,-.57,0,.213,.213,BRASS],[0,-.55,0,.20,.20,JOINT],[0,-.469,0,.199,.199,JOINT]],INK,32,Vector3.UP)
 rim.draw_on(piston,"Nozzle",metal)
 d.loft([[0,-.782,0,.23,.23],[0,-.772,0,.231,.231],[0,-.754,0,.232,.232]],MINT,32,Vector3.UP)
 d.loft([[0,-.792,0,.127,.127],[0,-.819,0,.141,.141],[0,-.82,0,.165,.165],[0,-.805,0,.182,.182],[0,-.799,0,.18,.18]],MINT,32,Vector3.UP)
 drive.emission_operator=BaseMaterial3D.EMISSION_OP_ADD
 drive.emission=Color("53ffe1")
 d.draw_on(piston,"LevitationRing",drive)
 downlight.name="RingLight"
 downlight.position=Vector3(0,-.815,0)
 downlight.rotation.x=-PI*.5
 downlight.spot_range=.49
 downlight.spot_angle=32.
 downlight.spot_attenuation=1.75
 downlight.light_color=Color("46edd8")
 downlight.light_specular=.25
 downlight.shadow_enabled=false
 piston.add_child(downlight)

func pose(t:float,rest:float,focus:Vector2,interest:float,pulse:bool,smile:float):
 var phase:=fposmod(t+2.05,4.19)
 var blink:=maxf(smoothstep(.095,.0,absf(phase-.13)),smoothstep(.07,.0,absf(phase-.368))*.72)
 var wink:=maxf(blink,maxf(rest,smile))
 for i in 2:
  var s:=float(2*i-1)
  var ear:=ears[i]
  var twitch:=sin(t*16.+i)*pow(maxf(0.,cos(t*1.39+float(i)*1.74)),12.)
  ear.rotation.z=s*(-.59*rest+interest*.09+.095*twitch-.155*smile)
  ear.rotation.x=.17*interest-.32*rest+.07*twitch+.05*focus.x*s
  ear.rotation.y=s*.24*interest+focus.x*.21
  brows[i].rotation.z=s*(.09*smile-.18*interest-.08*rest)+.053*focus.x
  brows[i].position.y=.035*interest-.019*wink
  apertures[i].set_shader_parameter("gaze",Vector2(focus.x*.048-s*.009,focus.y*.017-.009))
  pupils[i].visible=wink<.81;lids[i].visible=not pupils[i].visible
  pupils[i].scale.y=lerpf(1.,.14,wink)
 glow.emission_energy_multiplier=lerpf(.43,.068,rest)+(.068*sin(t*2.2)+interest*.29 if pulse else 0.)

# Rounded panel spanning the back of the ceramic case. Each edge follows
# the curvature of the head so the gasket remains flush at grazing angles.
func _service(hull,lamps):
 var centre:=Vector3(0,.068,0)
 var radii:=Vector3(.91,.738,.795)
 for s in [-1.,1.]:
  var rows:=[]
  for i in 37:
   var t:=i/36.
   var a:float=lerpf(-.61,1.37,t)
   var b:float=s*(.26+.283*smoothstep(.0,.75,t))
   var point:=centre+Vector3(cos(a)*sin(b),sin(a),-cos(a)*cos(b))*radii
   rows.append([point.x,point.y,point.z,.008,.009])
  hull.loft(rows,Color("97674a"),8,Vector3.UP)
  for j in 3:
   var strip:=[]
   for i in 11:
    var t:=i*.1
    var x:float=s*(.049+t*(.147-.021*j))
    var y:float=.021-.054*j-.037*t
    var z:float=-_z(x,y)+_bridge(x,y)
    var r:=.014*pow(maxf(.0,sin(PI*t)),.38)
    strip.append([x,y,z,r,r])
   if s<0:strip.reverse()
   hull.loft(strip,JOINT,10,Vector3.RIGHT)
 var point:=Vector3(0,.182,-.778)
 var u:=Vector3(0,.17,-.985)
 hull.pipe(point-u*.018,point+u*.029,.104,BRASS,.101,24)
 hull.pipe(point+u*.014,point+u*.037,.084,INK,.085,20)
 lamps.pipe(point+u*.029,point+u*.042,.045,MINT,.044,16)
