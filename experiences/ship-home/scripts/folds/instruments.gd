# SPDX-License-Identifier: GPL-3.0-or-later
extends "metalwork.gd"
## The mirror normal bisects the incident and reflected vectors. At a knot
## sliding weights instead bring each standing wave down to one antinode.
const Circuit=preload("circuit.gd")
const Metal=preload("metalwork.gd")
const Ribbons=preload("ribbons.gd")
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const SIDES:=[1.,-1.]
var plan:Circuit
var drives:Array[MeshInstance3D]=[]
var lamps:Array[Array]=[]
var beams:Array[MeshInstance3D]=[]
var paints:Array[ShaderMaterial]=[]
var enamel:ShaderMaterial
var collector:MeshInstance3D
var output:MeshInstance3D
var current:=Vector2.ZERO
var desired:=Vector2.ZERO
var resolved:=false
var arrival:=PackedVector3Array([Vector3.ZERO,Vector3.ZERO])

func build(parent:Node3D,survey:Circuit)->void:
 plan=survey
 enamel=finish(plan.tint)
 for i in 2:
  var at:=plan.optic(i)
  var start:=plan.source(i)
  var aim:=start.direction_to(at)
  _plinth(at)
  _marks(parent,i)
  _emitter(start,aim)
  if plan.torn:_mirror(parent,i,at)
  else:_fork(parent,i,at)
  _line(_beam(parent,"Incident",.19),start,at)
  beams.append(_beam(parent,"ReturnRay",.26,not plan.torn))
 _plinth(plan.receiver)
 _dial(parent)
 _floor_sign(plan.middle[2*plan.QUARTER],GOLD,3)
 output=_beam(parent,"Focus",.59)
 _line(output,plan.receiver,plan.field)
 output.mesh.surface_get_material(0).set_shader_parameter("tuned",.8)
 node(parent,"OpticalBenches",enamel)

func _plinth(at:Vector3)->void:
 var p:=at-UP*plan.EYE_Y
 ring(p+UP*.013,.89,.26,BLACK,.0,.0,28)
 var last:=Vector2(.008,.81)
 var profile:=[Vector2(.12,.74),Vector2(.18,.75),Vector2(.26,.64),Vector2(.7,.49),
  Vector2(.73,.5),Vector2(.79,.49),Vector2(1.06,.43),Vector2(1.19,.56),
  Vector2(1.32,.56),Vector2(1.39,.41)]
 for k in profile.size():
  var pair:Vector2=profile[k]
  var ink:=INK if k<4 else BLUE
  if k in [1,5,7]:ink=BRASS
  if k==4:ink=GOLD
  lathe(p+UP*last.x,p+UP*pair.x,last.y,pair.y,ink,20,.72 if ink==GOLD else .0,.78)
  last=pair
 lathe(p+UP*1.39,p+UP*1.55,.41,.29,BRASS,18,0.,.81,true)
 for j in 12:
  var ray:=X.rotated(UP,TAU*j/12.)
  bar(p+ray*.69+UP*.23,p+ray*.48+UP*.69,.091,.066,SILVER,.0,.65)

func _floor_sign(foot:Vector3,ink:Color,count:int)->void:
 var p:=foot+UP*.014
 ring(p,1.27,.18,BLACK)
 ring(p+UP*.002,1.27,.052,ink,.96)
 for i in count:
  var a:=X*.19*(i-.5*(count-1))
  bar(p+a-Z*.26,p+a+Z*.26,.096,.008,ink,.91)
 for j in 12:
  arc(p,X,Z,1.41,1.52,BRASS,TAU*j/12.,.37,3,.0,.88)

func _marks(parent:Node3D,i:int)->void:
 var foot:=plan.middle[plan.QUARTER if i==0 else 3*plan.QUARTER]
 _floor_sign(foot,AMBER if i==0 else ICE,i+1)
 var sockets:=[]
 var n:=plan.limits[i]
 var axis:=X*float(SIDES[i])
 var panel:=plan.optic(i)-UP*(plan.EYE_Y-1.01)+axis*.48
 var edge:=Z*(.112*n+.08)
 bar(panel-edge,panel+edge,.143,.31,BRASS,.0,.86)
 panel+=axis*.066
 bar(panel-edge+Z*.028,panel+edge-Z*.028,.057,.25,INK,.0,.69)
 # The same lit apertures are visible beside the pilot and on the stand.
 for j in n:
  var center:Vector3=foot+X*SIDES[i]*.72+Z*.39*(j-.5*(n-1))
  ring(center+UP*.014,.149,.064,BLACK,.0,.0,12)
  var lamp:=panel+axis*.094+Z*.221*(j-.5*(n-1))
  lathe(lamp-axis*.085,lamp,.107,.095,BRONZE,12,.0,.77,true)
  lathe(lamp,lamp+axis*.012,.084,.073,BLACK,12,.0,.52,true)
  var pulse:=Metal.new()
  pulse.lathe(lamp+axis*.013,lamp+axis*.051,.078,.059,GREEN,12,1.,.0,true)
  pulse.lathe(center+UP*.013,center+UP*.019,.135,.12,GREEN,12,1.,0.,true)
  sockets.append(pulse.node(parent,"Step",enamel))
 lamps.append(sockets)

func _emitter(at:Vector3,d:Vector3)->void:
 var p:=at-UP*3.6
 bar(p,at-UP*.24,.19,.18,BRONZE,.0,.85)
 var mount:=plan.CENTRE-UP*7.92+plan.CENTRE.direction_to(Vector3(p.x,0.,p.z))*2.86
 rod(p,mount,.116,SLATE,.0,.66)
 lathe(p-UP*.22,p+UP*.16,.185,.193,BRASS,10,.0,.84,true)
 lathe(at-d*.94,at,.24,.51,INK,16,.0,.72,true)
 for j in 4:
  var q:=at-d*(.19*j+.06)
  var r:=.58-j*.062
  lathe(q-d*.062,q,r,r,BRASS,16,.0,.9)
 lathe(at,at+d*.12,.39,.21,ICE,16,1.,.0,true)

func _mirror(parent:Node3D,i:int,at:Vector3)->void:
 var lens:=Metal.new()
 var colour_band:=AMBER if i==0 else ICE
 lens.lathe(-Z*.069,Z*.069,1.04,1.04,BRASS,40,.0,.88,true)
 for sign_z:float in SIDES:
  var f:=Z*sign_z
  lens.lathe(f*.069,f*.131,1.028,.967,BRONZE,40,.0,.92,true)
  lens.lathe(f*.131,f*.154,.94,.913,INK,40,.0,.68,true)
  lens.lathe(f*.155,f*.168,.895,.881,SILVER,40,.0,2.,true)
  lens.arc(f*.171,X,UP,.806,.839,colour_band,0.,TAU,40,.91)
  lens.arc(f*.172,X,UP,.312,.326,ICE,0.,TAU,32,.53)
  for j in 24:
   var spoke:=X.rotated(Z,j*TAU/24.)
   lens.bar(f*.173+spoke*(.63 if j%3==0 else .732),f*.173+spoke*.795,.021,.024,WHITE,.32,.75)
   if j%2:continue
   lens.bar(f*.157+spoke*.87,f*.157+spoke*1.1,.062,.092,BRASS,.0,.86)
   lens.lathe(f*.18+spoke*.96,f*.21+spoke*.96,.041,.034,INK,6,.0,.84,true)
  lens.lathe(f*.17,f*.219,.219,.165,BRASS,16,.0,.93,true)
  lens.lathe(f*.22,f*.278,.136,.073,GOLD,12,1.,.0,true)
 lens.bar(-UP*1.24,-UP*.92,.25,.26,SLATE,.0,.81)
 var swivel:=lens.node(parent,"Mirror",enamel)
 swivel.position=at;drives.append(swivel)
 for j in 2:
  var rise:=UP*(j*2.-1.)
  lathe(at+rise*1.03,at+rise*1.34,.156,.23,BRASS,16,.0,.74,true)
  ring(at+rise*1.22,.29,.087,GOLD,.63)
 # The bearing is fixed. The polished insert pivots on the vertical pins.
 for sign_x:float in SIDES:
  var d:=plan.bearing(i)*sign_x
  var hinge:=at+d*1.215
  bar(hinge-UP*.48,hinge+UP*.48,.128,.12,INK,.0,.7)
  lathe(hinge-UP*.139,hinge+UP*.139,.127,.127,BRASS,10,.0,.89,true)
  lathe(hinge-UP*.044,hinge+UP*.044,.132,.132,colour_band,10,.83)
  for v:float in SIDES:
   var end:=at+UP*1.24*v
   var elbow:=at+d*.858+UP*.953*v
   bar(hinge+UP*.451*v,elbow,.136,.148,BRASS,.0,.84)
   bar(elbow,end,.117,.16,BRASS,.0,.74)

func _yoke(base:Vector3,axis:Vector3,across:Vector3)->void:
 # Sweep one chamfered section. Neighbouring cuts meet on the same
 # radial plane even at the tightest part of the bend.
 var profile:=[Vector2(.483,-.08),Vector2(.536,-.135),Vector2(.723,-.135),
  Vector2(.777,-.08),Vector2(.777,.08),Vector2(.723,.135),
  Vector2(.536,.135),Vector2(.483,.08)]
 var prev:=-axis
 for j in 16:
  var a:=PI+PI*(j+1)/16.
  var next:=axis*cos(a)+UP*sin(a)
  var radial:=(prev+next).normalized()
  for k in profile.size():
   var u:Vector2=profile[k-1]
   var v:Vector2=profile[k]
   var p:=base+across*u.y
   var q:=base+across*v.y
   var n:=(radial*(v.y-u.y)+across*(u.x-v.x)).normalized()
   face(p+prev*u.x,p+next*u.x,q+next*v.x,q+prev*v.x,n,BRASS,.0,.87)
  prev=next
 for sign_x:float in SIDES:
  arc(base+across*.138*sign_x,axis,UP,.579,.68,INK,PI,PI,16,.0,.58)

func _fork(parent:Node3D,i:int,at:Vector3)->void:
 var axis:=plan.fork_axis(i)
 var across:=axis.cross(UP)
 var colour_band:=AMBER if i==0 else ICE
 var sliders:=Metal.new()
 bar(at-UP*1.43,at-UP*1.13,.42,.48,SLATE,.0,.77)
 _yoke(at-UP*.63,axis,across)
 for sign_x:float in SIDES:
  var edge:=axis*sign_x
  var offset:=edge*.63
  var p:=at+offset
  lathe(p-UP*.66,p+UP*1.49,.132,.11,SILVER,12,.0,.96)
  lathe(p-UP*.74,p-UP*.54,.191,.149,INK,12,.0,.84,true)
  lathe(p+UP*1.32,p+UP*1.52,.169,.145,BRASS,12,.0,.92,true)
  lathe(p+UP*1.51,p+UP*1.62,.146,.069,colour_band,10,.91,.18,true)
  for k in 9:
   var q:=p+UP*(.193*k-.354)
   lathe(q-UP*.012,q+UP*.012,.134,.134,INK,10)
  # The fixed notches sit exactly at the physical travel of each weight.
  var gauge:=p+edge*.365
  bar(gauge-UP*.42,gauge+UP*1.24,.057,.065,BRONZE,.0,.77)
  for h:float in [-.42,1.24]:
   bar(p+UP*h,gauge+UP*h,.06,.083,BRASS,.0,.86)
  for step in plan.limits[i]+1:
   var q:=gauge+UP*(.88-step*.362)
   bar(q-edge*.063,q+edge*.088,.058,.06,colour_band,.61)
  sliders.lathe(offset-UP*.235,offset+UP*.226,.241,.241,INK,12,.0,.89,true)
  for h:float in [-.18,.14]:
   sliders.lathe(offset+UP*h,offset+UP*(h+.055),.263,.263,BRASS,12,.0,.93)
  sliders.lathe(offset-UP*.055,offset+UP*.055,.257,.257,colour_band,12,.91)
 for j in 3:
  arc(at,axis,UP,.157+.096*j,.194+.096*j,colour_band,0.,TAU,24,.76)
 drives.append(sliders.node(parent,"Weights",enamel))

func _dial(parent:Node3D)->void:
 var crown:=Metal.new()
 var p:=plan.receiver
 for s:float in SIDES:
  bar(p+X*.55*s-UP*1.43,p+X*1.41*s,.24,.23,BRASS,.0,.84)
  lathe(p+X*1.14*s,p+X*1.56*s,.18,.16,SLATE,12,.0,.79,true)
  var c:=Z*.072*s
  crown.arc(c,X,UP,.95,1.18,BRASS,0.,TAU,56,.0,.92)
  crown.arc(c,X,UP,.831,.89,GREEN,0.,TAU,56,.91)
  crown.arc(c,X,UP,.45,.52,SILVER,0.,TAU,36,.25,.56)
 for k in 18:
  var ray:=X.rotated(Z,k*TAU/18.)
  if k%3==0:
   crown.bar(ray*.15,ray*1.01,.047,.081,BRONZE,.0,.81)
   crown.lathe(ray*1.025-Z*.107,ray*1.025+Z*.107,.058,.058,BRASS,8,.0,.84,true)
  crown.bar(ray*.95,ray*(1.2 if k%3 else 1.32),.143,.12,INK,.0,.86)
  crown.bar(ray*.53,ray*.81,.089,.063,GOLD,.76)
 crown.lathe(-Z*.21,Z*.21,.19,.19,ICE,12,1.,.0,true)
 collector=crown.node(parent,"Combiner",enamel)
 collector.position=p

func _beam(parent:Node3D,label:String,radius:float,waves:=false)->MeshInstance3D:
 var cord:=Ribbons.new()
 # Only a standing wave displaces the ray along its length.
 var segments:=64 if waves else 1
 for v:Vector3 in [X,UP]:
  for j in segments+1:
   var t:=float(j)/segments
   cord.pair(-Z*t-v*radius,-Z*t+v*radius,t,Color.WHITE)
 var mat:=ShaderMaterial.new()
 mat.shader=preload("ray.gdshader")
 paints.append(mat)
 var beam:=MeshInstance3D.new()
 beam.name=label;beam.mesh=cord.resource(mat)
 beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 beam.extra_cull_margin=1.
 parent.add_child(beam)
 return beam

func _line(beam:MeshInstance3D,a:Vector3,b:Vector3)->void:
 var aim:=Basis.looking_at(a.direction_to(b),UP)
 beam.transform=Transform3D(aim*Basis.from_scale(Vector3(1.,1.,a.distance_to(b))),a)

func _adjust(i:int)->void:
 var p:=plan.optic(i)
 var incoming:=plan.source(i).direction_to(p)
 var offset:float=plan.limits[i]-current[i]
 var outgoing:=p.direction_to(plan.receiver)
 var mat:=beams[i].mesh.surface_get_material(0) as ShaderMaterial
 if plan.torn:
  outgoing=outgoing.rotated(UP,-SIDES[i]*offset*.206)
  drives[i].basis=Basis.looking_at((incoming-outgoing).normalized(),UP)
 else:
  drives[i].position=p+UP*(.88-offset*.362)
  mat.set_shader_parameter("pitch",1.+offset*2.)
 arrival[i]=p+outgoing*p.distance_to(plan.receiver)
 _line(beams[i],p,arrival[i])
 mat.set_shader_parameter("tuned",1.-smoothstep(.0,.42,offset))

func configure(n:Vector2i,done:bool,immediate:bool)->void:
 desired=Vector2(n);resolved=done
 output.visible=done
 enamel.set_shader_parameter("power",1. if done else .16*(n.x+n.y))
 for i in 2:
  for j in lamps[i].size():lamps[i][j].visible=j<n[i]
  if immediate:
   current[i]=desired[i]
   _adjust(i)

func tick(dt:float,age:float)->void:
 for m in paints:m.set_shader_parameter("time",age)
 for i in 2:
  if current[i]!=desired[i]:
   current[i]=move_toward(current[i],desired[i],dt*2.76)
   _adjust(i)
 collector.rotation.z=age*.09+(.22 if resolved else .0)*sin(age*2.3)
