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
# Keep the same dimmer for photo mode and the pilot's light control.
# A per-vertex gradient carries the current from graphite to green glass.
class Lightguides extends ShaderMaterial:
 var emission_energy_multiplier:=0.:
  set(power):
   emission_energy_multiplier=power
   set_shader_parameter("charge",power)

var glow:=Lightguides.new()
const Lens=preload("res://scripts/companion_lens.gdshader")
var drive:=Cast.lacquer(.12,.27,.01)
var downlight:=SpotLight3D.new()
var piston:=Node3D.new()
var ears:Array[Node3D]=[]
var pupils:Array[MeshInstance3D]=[]
var apertures:Array[ShaderMaterial]=[]
var brows:Array[MeshInstance3D]=[]
const Enamel=preload("res://scripts/companion_enamel.gdshader")
var enamel:=ShaderMaterial.new()
var roots:=PackedVector3Array()
var normals:=PackedVector3Array()

# The positive half of the shell carries a tapered muzzle, a rolled
# lower jaw and a pair of shallow eye sockets. All inlays, lids and
# eyebrow mountings use this same surface, including while blinking.
func _bridge(x:float,y:float)->float:
 var width:=.214+.16*smoothstep(.04,.406,-y)-.033*smoothstep(.54,.66,-y)
 var slope:=.311 if y>-.425 else .33
 var muzzle:=.665*exp(-pow((y+.425)/slope,2.))+.091*exp(-pow((y+.596)/.065,2.))
 var n:=absf(x)-.429
 var socket:=n*n*9.5+pow((y+.009-.18*n)*4.98,2.)
 return muzzle*exp(-pow(x/width,2.))*smoothstep(-.67,-.626,y)-.068*exp(-socket*1.3)

func _dome(x:float,y:float)->float:
 return .795*sqrt(maxf(.0,1.-pow((y-.068)/.738,2.)-pow(x/.91,2.)))

func _z(x:float,y:float)->float:
 var z:=_dome(x,y)
 return z+_bridge(x,y)*smoothstep(.0,.26,z)

# Sample the skin just once. Its vertex normals follow the final
# relief on both sides of the bridge and at the eye sockets.
func _cowl(hull):
 const SIDES=104
 const ROWS=63
 var points:=PackedVector3Array();points.resize(SIDES*ROWS)
 var tint:=PackedColorArray();tint.resize(SIDES*ROWS)
 var axes:=PackedVector3Array();axes.resize(SIDES*ROWS)
 var faces:=PackedInt32Array();faces.resize(SIDES*(ROWS-1)*6)
 var equator:=PackedVector3Array()
 for i in SIDES:
  var a:=i*TAU/SIDES
  equator.append(Vector3(.91*cos(a),.0,-.795*sin(a)))
 for i in ROWS:
  var a:=PI*(i/float(ROWS-1)-.5)
  var y:=.068+.738*sin(a)
  var r:=maxf(.0001,cos(a))
  var warmth:=.218*smoothstep(-.159,-.626,y)
  for j in SIDES:
   var k:=i*SIDES+j
   var p:=equator[j]*r
   p.y=y
   var shade:=warmth
   if p.z>0.:
    var x:=absf(p.x)
    var edge:=smoothstep(.0,.26,p.z)
    p.z+=_bridge(x,y)*edge
    # Occlusion from the rolled seals, the cheek vanes and brow ridge.
    var dx:=x-.43
    var dy:=y-.184*dx
    shade+=edge*(.438*exp(-dx*dx*11.-dy*dy*30.)+.259*exp(-dx*dx*37.-pow((y+.25)*7.,2.)))
    shade+=.28*exp(-pow((x-.54)*7.,2.)-pow((y-.38)*6.,2.))
    shade+=.20*exp(-pow((x-.32)*7.,2.)-pow((y-.69)*11.,2.))
   points[k]=p
   tint[k]=CREAM.lerp(Color("985128"),minf(shade,.8))
   if i<ROWS-1:
    var m:=i*SIDES+(j+1)%SIDES
    var f:=k*6
    faces[f]=k;faces[f+1]=k+SIDES;faces[f+2]=m
    faces[f+3]=m;faces[f+4]=k+SIDES;faces[f+5]=m+SIDES
 for j in SIDES:
  axes[j]=Vector3.DOWN;axes[j+(ROWS-1)*SIDES]=Vector3.UP
  for i in range(1,ROWS-1):
   var k:=i*SIDES+j
   var across:=points[k+1 if j<SIDES-1 else k+1-SIDES]-points[k-1 if j>0 else k-1+SIDES]
   axes[k]=across.cross(points[k+SIDES]-points[k-SIDES]).normalized()
 hull.points=points;hull.normals=axes;hull.colours=tint;hull.indices=faces

func build(head:Node3D):
 enamel.shader=Enamel
 glow.shader=Enamel
 var hull:=Cast.new();var screen:=Cast.new();var lamps:=Cast.new()
 _cowl(hull)
 var z:=_z(0,-.358)+.017
 screen.loft([[0,-.454,z-.038,.009,.021],[0,-.416,z-.026,.049,.052],
  [0,-.384,z-.009,.082,.067],[0,-.365,z+.006,.111,.073],
  [0,-.334,z-.003,.123,.071],[0,-.312,z-.021,.114,.052],
  [0,-.293,z-.036,.092,.045],[0,-.277,z-.074,.016,.012]],Color("1e1820"),28,Vector3.UP)
 _line(screen,Vector2(0,-.43),Vector2(0,-.45),Vector2(0,-.463),Vector2(0,-.483),.008,INK)
 _line(hull,Vector2(0,.64),Vector2(0,.451),Vector2(0,.011),Vector2(0,-.324),.0024,Color("b88960"))
 for s in [-1.,1.]:
  _line(screen,Vector2(0,-.483),Vector2(.069*s,-.514),Vector2(.242*s,-.511),Vector2(.316*s,-.431),.008,Color("241617"))
  screen.dome(Vector3(.316*s,-.431,_z(.316,-.431)),Vector3(.012,.011,.013),JOINT)
  _line(hull,Vector2(0,.641),Vector2(.23*s,.602),Vector2(.682*s,.487),Vector2(.78*s,.054),.0042,Color("986137"))
  var join:=Vector2(0,.641).bezier_interpolate(Vector2(.23*s,.602),Vector2(.682*s,.487),Vector2(.78*s,.054),.5)
  _line(hull,Vector2(.362*s,.694),Vector2(.381*s,.606),Vector2(.412*s,.553),join,.004,Color("976B46"))
  _line(hull,Vector2(.78*s,.054),Vector2(.717*s,-.164),Vector2(.633*s,-.19),Vector2(.477*s,-.304),.0044,Color("855635"))
  _line(hull,Vector2(.477*s,-.304),Vector2(.347*s,-.342),Vector2(.395*s,-.613),Vector2(.0,-.614),.0036,Color("b98159"))
  _plates(hull,s)
  _eye(head,s)
 for i in [-1,0,1]:
  _mark(hull,i)
 Antennae.build(head,ears,hull,lamps,enamel)
 _sockets(hull,head)
 _service(hull,lamps)
 hull.draw_on(head,"Ceramic",enamel)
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
 # Paired swept vanes. The shadow in the return between them is baked
 # into the ceramic so it survives the mobile settings without SSAO.
 for k in 2:
  var rows:=[]
  for j in 25:
   var f:=j/24.
   var x:float=lerpf([.457,.433][k],[1.086,1.137][k],f)
   var y:float=[-.261,-.347][k]+[.301,.21][k]*pow(f,3.81)+.033*sin(2.*PI*f)
   var z:float=[.598,.599][k]-.478*pow(f,1.34)
   var bow:=pow(maxf(0.,sin(PI*f)),.661)
   var w:float=bow*[.104,.128][k]
   rows.append([x*s,y,z,w*1.54,w,CREAM])
  if s<0:rows.reverse()
  var first:int=hull.points.size()
  hull.loft(rows,CREAM,20,Vector3.RIGHT)
  for j in range(first,hull.points.size()):
   var normal:Vector3=hull.normals[j]
   var f:float=absf(hull.points[j].x)
   var shade:=.29*(1.-smoothstep(.52,.739,f))+.279*smoothstep(.0,.88,-normal.y)+.16*smoothstep(.05,-.36,normal.z)
   if k==1:shade+=.353*smoothstep(.4,.91,normal.y)
   hull.colours[j]=CREAM.lerp(Color("a95627"),shade)
 var hinge:=Vector3(.478*s,-.319,.649)
 var axis:=Vector3(.53*s,-.061,.846)
 hull.pipe(hinge-axis*.082,hinge+axis*.018,.036,BRASS,.032,18)
 hull.pipe(hinge+axis*.012,hinge+axis*.023,.019,JOINT,-1.,6)
 hull.pipe(hinge+axis*.019,hinge+axis*.024,.013,LIGHT,-1.,6)
 # Recessed service port at the temple.
 var a:=Vector3(.827*s,.109,-.187);var v:=Vector3(.969*s,.03,-.244)
 for step in [[.0,.061,.152,JOINT],[.047,.09,.128,BRASS],[.073,.105,.102,INK],[.097,.116,.061,LIGHT]]:
  hull.pipe(a+v*step[0],a+v*step[1],step[2],step[3],-1.,24)

func _mark(hull,i:int):
 var rim:=[];var stone:=[]
 for j in 17:
  var f:=j/16.
  var x:=i*lerpf(.086,.204,f)
  var y:=lerpf(.338,.631,f)-absf(i)*(.005+.119*f)
  var r:=pow(maxf(0.,sin(PI*f)),.826)
  var w:=r*(.057-.017*absf(i))
  var z:=_z(x,y)
  rim.append([x,y,z,w*1.18,r*.023,Color("8f4217")])
  stone.append([x,y,z+.007,w,r*.036,RED.lerp(Color("ed4d13"),.5*f)])
 hull.loft(rim,BRASS,12,Vector3.UP)
 hull.loft(stone,RED,16,Vector3.UP)

# Share each mesh across both sockets, while gaze, involuntary blinks
# and the brow pivots stay independently addressable.
func _eye(head:Node3D,s:float):
 var coating:=ShaderMaterial.new()
 coating.shader=Lens;apertures.append(coating)
 coating.set_shader_parameter("side",s)
 var optic:=MeshInstance3D.new()
 optic.name="OpticL" if s<0 else "OpticR"
 optic.mesh=_vision() if pupils.is_empty() else pupils[0].mesh
 optic.material_override=coating
 optic.position=Vector3(.433*s,0,.718)
 optic.scale.x=s
 head.add_child(optic);pupils.append(optic)
 var brow:MeshInstance3D
 if brows.is_empty():
  var arc:=Cast.new()
  var rows:=[]
  for j in 25:
   var t:=j/24.
   var v:=Vector2(.203,.203).bezier_interpolate(Vector2(.267,.34),Vector2(.496,.364),Vector2(.693,.196),t)
   var point:=Vector3(v.x,v.y,_z(v.x,v.y)+.012)-Vector3(.438,.255,.701)
   var width:=pow(maxf(0.,sin(t*PI)),.572)*(1.43-1.19*t)
   rows.append([point.x,point.y,point.z,width*.044,width*.036])
  arc.loft(rows,Color("754027"),12,Vector3.RIGHT)
  brow=arc.draw_on(head,"BrowL",enamel)
 else:
  brow=MeshInstance3D.new();brow.name="BrowR"
  brow.mesh=brows[0].mesh;brow.material_override=enamel
  head.add_child(brow)
 brow.position=Vector3(.438*s,.255,.701)
 brow.scale.x=s
 brows.append(brow)

# Each section spans the lower bezel, the glass and the upper shutter.
# UV and UV2 hold the two shut profiles, one relaxed and one smiling.
func _vision()->ArrayMesh:
 var shape:=Cast.new()
 var sleep:=PackedVector2Array()
 var smile:=PackedVector2Array()
 var pivot:=Vector3(.433,.0,.718)
 var cocoa:=Color("292029")
 const N=40
 var count:=0
 for j in N+9:
  var t:=minf(j/float(N),1.)
  var flick:=maxf(0.,(j-N)/8.)
  var x:=lerpf(.171,.673,t)+flick*.114
  var bow:=pow(maxf(.0,sin(PI*t)),.91)
  var line:=lerpf(-.088,.033,t)+flick*(.109*flick-.031)
  var fall:=line-.108*bow
  var rise:=line+.15*bow+.012*sin(TAU*t)
  var shut:=line-.073*bow
  var joy:=line+.112*bow
  var fade:=smoothstep(-.02,.09,t)*(1.-flick)
  var width:=(.008+.017*bow+.014*t)*fade
  var profile:=[
   [fall-.022,-.022,-.002,Color("814934")],[fall-.015,-.015,.027,cocoa],
   [fall-.007,-.007,.034,cocoa],[fall,.0,.012,INK]]
  for k in 11:
   var u:=float(k)*.1
   var tint:float=(.294+.706*smoothstep(1.,.47,u))*(.29+.71*bow)
   profile.append([lerpf(fall,rise,u),0.,.017+.078*bow*sin(PI*u),Color(tint,0,0,0)])
  profile.append_array([[rise,0.,.016,cocoa],[rise+.003,.002,.048,INK],
    [rise+width,width*.75,.059,cocoa],[rise+width*1.58,width*1.28,.047,Color("563526")],
    [rise+width*1.99,width*1.45,.024,cocoa],[rise+width*2.25,width*1.63,-.009,Color("914e28")]])
  count=profile.size()
  var first:int=shape.points.size()
  for i in count:
   var row:Array=profile[i]
   var y:float=row[0] if i>=4 else fall+(row[0]-fall)*fade
   var z:float=row[2]*fade+.005*(1.-fade)
   var low:float=shut+row[1]*(fade if i<4 else 1.)
   var high:float=joy+row[1]*(fade if i<4 else 1.)
   var folded:float=clampf(z,.0,.043)
   shape.points.append(Vector3(x,y,_z(x,y)+z)-pivot)
   shape.colours.append(row[3])
   sleep.append(Vector2(low,_z(x,low)+folded-pivot.z))
   smile.append(Vector2(high,_z(x,high)+folded-pivot.z))
   if i>0 and j>0:
    var a:=first+i
    var b:=a-count
    shape.indices.append_array(PackedInt32Array([b-1,b,a-1,b,a,a-1]))
 for j in N+9:
  var first:=j*count
  for i in count:
   var k:=first+i
   var tangent:Vector3=shape.points[first+mini(count-1,i+1)]-shape.points[first+maxi(0,i-1)]
   var across:Vector3=shape.points[k+count if j<N+8 else k]-shape.points[k-count if j>0 else k]
   var axis:Vector3=across.cross(tangent).normalized()
   shape.normals.append(axis if axis.length_squared()>.5 else Vector3.BACK)
 var mesh:=ArrayMesh.new()
 var data:=[]
 data.resize(Mesh.ARRAY_MAX)
 data[Mesh.ARRAY_VERTEX]=shape.points;data[Mesh.ARRAY_NORMAL]=shape.normals
 data[Mesh.ARRAY_COLOR]=shape.colours;data[Mesh.ARRAY_INDEX]=shape.indices
 data[Mesh.ARRAY_TEX_UV]=sleep;data[Mesh.ARRAY_TEX_UV2]=smile
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 return mesh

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
 var wink:=maxf(blink,maxf(smoothstep(.26,.792,rest),smile))
 for i in 2:
  var s:=float(2*i-1)
  var ear:=ears[i]
  var twitch:=sin(t*16.+i)*pow(maxf(0.,cos(t*1.39+float(i)*1.74)),12.)
  ear.rotation.z=s*(-.59*rest+interest*.09+.095*twitch-.155*smile)
  ear.rotation.x=.17*interest-.32*rest+.07*twitch+.05*focus.x*s
  ear.rotation.y=s*(.093+.237*interest)+focus.x*.21
  brows[i].rotation.z=s*(.061*smile-.093*interest-.055*rest)+.031*focus.x
  brows[i].position.y=.255+.019*interest-.019*wink
  apertures[i].set_shader_parameter("gaze",Vector2(focus.x*.048-s*.009,focus.y*.021-.012))
  apertures[i].set_shader_parameter("shutters",Vector2(wink,smile))
 glow.emission_energy_multiplier=lerpf(.68,.137,rest)+(.065*sin(t*2.2)+interest*.35 if pulse else 0.)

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
