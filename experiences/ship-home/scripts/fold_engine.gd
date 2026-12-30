# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_masonry.gd"
## Only the current nested room has geometry. All transforms in this file
## are relative to its hub. Animated parts share meshes and never carry gates.
const Rooms=preload("res://scripts/fold_chambers.gd")
const MINT:=Color("78ffe2")
var root:Node3D
var layer:int
var floor_body:StaticBody3D
var material:ShaderMaterial
var wheels:Array[Node3D]=[]
var plates:Array[Node3D]=[]
var iris:Array[Node3D]=[]
var arrows:Array[Node3D]=[]
var counterweights:Array[Node3D]=[]
var latched:=-1.
var iris_center:Vector3
var pulse:=0.
var gap:float
var style:int
var flank:float

func begin_mesh() -> void:
 pen=SurfaceTool.new();pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 count=0;faces.clear()

func cast() -> ArrayMesh:
 pen.set_material(material)
 return pen.commit()

func instance(mesh:ArrayMesh,p:Vector3,parent:Node3D) -> MeshInstance3D:
 var model:=MeshInstance3D.new()
 model.mesh=mesh;model.position=p
 model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(model)
 return model

func terrace(cell:Dictionary) -> void:
 # Build directly from the guide samples. The strip has continuous, shared
 # collision edges, including the short overlap at both terminal pads.
 var path:PackedVector3Array=cell.rim
 for k in range(1,path.size()):
  var a:Vector3=path[k-1]-cell.center
  var b:Vector3=path[k]-cell.center
  var u:=Vector3(a.x,0.,a.z).normalized()
  var v:=Vector3(b.x,0.,b.z).normalized()
  quad(a-u*2.1,a+u*2.1,b+v*2.1,b-v*2.1,tile if k%4 else SLATE,true)
  for s in [-1.,1.]:
   var start:Vector3=a+u*s*2.08;var end:Vector3=b+v*s*2.08
   quad(start,end,end-U*.69,start-U*.69,BRONZE if k%4==0 else INK)
   rod(start+U*.05,end+U*.05,.12,.085,MINT,false,1.04)
   if k>3 and k<30:
    rod(start+U*.8,end+U*.8,.09,.11,gold)
    rod(start+U*.87,end+U*.87,.053,.04,glow,false,.86)
    if k%2==0:rod(start-U*.21,start+U*.81,.14,.13,stone)
  if k%4==0:
   rod(b-v*2.,b+v*2.,.063,.074,gold,false,.45)
   tube([b-U*.16,b-U*1.12,b-U*5.+v],[1.64,1.44,.04],tile,stone,6)
  if k%8==0:
   arc(b,v,U,2.83,-.18,PI+.18,.31,BRONZE)
   arc(b,v,U,2.59,-.18,PI+.18,.055,MINT,1.15)
 for s in [-1.,1.]:
  var dir:Vector3=Z*s
  var p:Vector3=dir*cell.radius
  block(p+dir*2.7-U*.49,Vector3(7.6,.98,12.6),tile,true)
  for i in 3:
   arc(p+U*.042,X,Z,1.28+i*.32,0.,TAU,.073,gold if i==1 else glow,.83)
  var crank:=p+X*flank*1.6
  tube([crank,crank+U*.6,crank+U*.86],[.45,.18,.29],SLATE,BRONZE,7)
  arc(crank+U*1.12,X,U,.43,0.,TAU,.1,gold,1.)
  for k in 4:
   var hand:=X.rotated(Z,k*PI*.5)
   rod(crank+U*1.12,crank+U*1.12+hand*.57,.087,.108,stone)
  var end:=p+dir*6.
  var tint:=MINT if s>0 else glow
  for i in 3:arc(end+U*.066,X,Z,1.42+.24*i,.3*i,TAU+.3*i,.095,tint,.86)
  for j in [-1.,1.]:
   var base:Vector3=end+X*j*2.2
   tube([base-U*.6,base+U*.44,base+U*2.66],[.46,.52,.035],BRONZE,tint,6,.58)
  if s>0 or not cell.last:
   arc(end,X,U,2.25,0.,PI,.167,tint,.91)
   arc(end,X,U,2.56,0.,PI,.29,BRONZE)
  if s>0:
   for j in [-1.,1.]:rod(end+U*.1+Z*.88,end+U*.1+X*j*.79,.13,.08,MINT,false,1.4)

func skyline(cell:Dictionary) -> void:
 var radius:float=cell.radius+13.
 var crowns:=PackedVector3Array()
 # Swept tracery, rising like a section of a much larger machine.
 for i in 44:
  var phi:=TAU*i/44.
  var v:=Z.rotated(U,phi);var t:=X.rotated(U,phi)
  var base:=v*(radius+sin(phi*7.)*1.71)
  var tip:=base+U*(13.+9.*cos(phi*(3.+style)))+t*4.6
  var crest:=tip-v*5.2+U*6.
  if style==1:
   crest=tip+U*6.+t*4.-v*3.
  elif style==2:
   crest=tip.rotated(U,.53)-v*3.+U*8.
  if i%4==0:crowns.append(crest)
  tube([base-U*24.,base-U*3.,tip,crest],[.26,2.14,1.16,.08],INK,tile,6)
  rod(base-v*2.-U*2.88,tip-v*1.1,.119,.147,glow,false,.79)
  rod(tip-v*1.1,crest,.092,.12,gold,false,.58)
  if i%4==0:
   arc(tip,t,U,3.62,0.,PI,.29,stone)
 for i in crowns.size():
  var a:=crowns[i];var b:=crowns[(i+1)%crowns.size()]
  var elbow:=a.lerp(b,.5)+U*2.
  rod(a,elbow,.37,.27,BRONZE);rod(elbow,b,.37,.27,BRONZE)
  rod(a+U*.19,elbow+U*.19,.057,.052,glow,false,.81)
  rod(elbow+U*.19,b+U*.19,.057,.052,glow,false,.81)
 for i in 5:
  var r:=radius-3.+i*.43
  arc(U*(-4.4+i*.6),X,Z,r,0.,TAU,.33 if i%2 else .067,SLATE if i%2 else glow,.17 if i%2 else .65)
 for i in 4:
  var p:=U*(22.+i*1.29)
  arc(p,X,Z,15.-i*2.,.7*i,.7*i+5.96,.27,gold if i%2==0 else glow,.44)

func gear(teeth:int) -> ArrayMesh:
 begin_mesh()
 arc(Vector3.ZERO,X,U,4.72,0.,TAU,.51,BRONZE)
 arc(Vector3.ZERO,X,U,4.34,0.,TAU,.083,glow,1.1)
 arc(Vector3.ZERO,X,U,1.21,0.,TAU,.29,gold,.36)
 for i in teeth:
  var angle:=TAU*i/teeth
  var v:=X.rotated(Z,angle);var t:=U.rotated(Z,angle)
  block(v*5.04,Vector3(.81,.46,.55),stone,false,0.,Basis(Z,angle))
  rod(v*4.09,v*4.53,.088,.11,gold,false,1.)
  if i%4==0:
   var inner:=v*1.17
   var outer:=v*4.55+t*1.16
   rod(inner,outer,.31,.49,BRONZE)
   rod(inner+Z*.29,outer+Z*.29,.085,.107,glow,false,.96)
   rod(outer,inner+t*1.23,.12,.14,gold)
 return cast()

func clockwork(cell:Dictionary) -> void:
 var ring:=gear(24+style*4)
 var anchor:=U*(7.8+style)+X*flank*4.2
 if style==1:anchor+=U*3.7
 for i in 3:
  var pivot:=Node3D.new()
  root.add_child(pivot)
  pivot.position=anchor+Z*(i-1)*3.2
  pivot.rotation.y=(i-1)*.34
  if style==0:
   pivot.position=anchor
   pivot.rotation=Vector3((i-1)*.86,(i-1)*.85,0.)
  elif style==1:
   pivot.position=anchor+X*flank*(i-1)*6.87+Z*(i-1)*2.7
   pivot.rotation.y=-.39*flank
  elif style==2:
   pivot.position=anchor+U*(i-1)*2.38
   pivot.rotation.x=.64+.39*i
  var wheel:=instance(ring,Vector3.ZERO,pivot)
  wheel.scale=Vector3.ONE*([.54,1.,.77][i] if style==0 else (1. if i==1 else .63 if style==1 else .78))
  wheels.append(wheel)
 begin_mesh()
 tube([anchor-U*3.,anchor,anchor+U*3.],[.08,1.12,.08],glow,gold,8,1.21)
 for i in 6:
  var v:=X.rotated(Z,PI*i/3.)
  arc(anchor,v,Z,1.87,0.,TAU,.058,glow,1.1)
 instance(cast(),Vector3.ZERO,root)
 # The last hall has its own surveyable, moving aperture.
 var aim:=Vector3(0,2.34,-cell.radius-8.24)
 if not cell.last:aim.y=4.51
 iris_center=aim
 begin_mesh()
 tube([aim-U*1.22,aim,aim+U*1.22],[.024,.68,.024],gold,glow,6,1.37)
 arc(aim,X,U,1.34,0.,TAU,.068,gold,1.)
 instance(cast(),Vector3.ZERO,root)
 begin_mesh()
 tube([X*1.62,X*2.19+U*.52,X*3.04+U*2.02],[.09,.38,.045],gold,stone,6,.25)
 rod(X*1.61+Z*.24,X*2.21+U*.59+Z*.24,.073,.1,glow,false,1.4)
 var petal:=cast()
 for i in 12:iris.append(instance(petal,aim,root))

func indicators() -> void:
 # The moving span has no walk surface until latched. Point to the rim
 # until then, including while a plate rises through its final few cm.
 begin_mesh()
 for i in 3:
  var tip:=Z*(1.86+i*.54)+U*.102
  for s in [-1.,1.]:rod(tip,tip-Z*.33+X*s*.61,.105,.07,MINT,false,1.32)
 var glyph:=cast()
 for s in [1.,-1.]:
  arrows.append(instance(glyph,Z*s*(gap+Rooms.LIP),root))

# A single, continuous timing chain below the outer lip of the moving
# deck. Both capstans and the regulator share this run. None of the
# rollers become floor geometry when the bridge opens.
func train(radius:float) -> void:
 var rail:=X*flank*2.12-U*.04
 var links:=ceili(radius*2./.48)
 var pitch:=radius*2./links
 var start:=rail+Z*radius
 var end:=rail-Z*radius
 rod(start-U*.17,end-U*.17,.29,.16,INK)
 for i in links:
  var hub:=start-Z*i*pitch
  var shoe:=hub-Z*pitch*.5
  var wide:=.11 if i%2==0 else .074
  for side in [-1.,1.]:
   var at:Vector3=shoe+X*wide*side
   block(at,Vector3(.035,.103,pitch+.047),stone if i%2 else gold,false,.18)
  rod(hub-X*.15,hub+X*.15,.12,.16,gold,false,.34)
 for foot:Vector3 in [start,end]:
  var base:=foot-X*flank*.52
  rod(foot+U*.04,base+U*.04,.165,.095,BRONZE)
  rod(base-U*.23,base+U*.33,.17,.18,gold)
 # Two low inlaid rails carry the train under the ankles to the case.
 for offset in [-.082,.082]:
  var axle:Vector3=end+X*offset+U*.075
  rod(axle,axle+X*flank*.31-Z*3.94,.062,.04,gold,false,.48)

func drawbridge(cell:Dictionary) -> void:
 gap=cell.radius-Rooms.LIP
 indicators()
 # Moving yokes on the pendulum chamber make an arch above the span.
 # Their sweep stays outside both walk surfaces even at maximum travel.
 if style==1:
  begin_mesh()
  arc(Vector3.ZERO,X,U,3.31,0.,PI,.31,BRONZE)
  arc(Vector3.ZERO,X,U,3.09,0.,PI,.069,glow,1.)
  for side in [-1.,1.]:
   var foot:Vector3=X*side*3.31
   rod(foot,foot-U*10.,.32,.37,stone)
   tube([foot-U*7.8,foot-U*9.,foot-U*11.],[.25,.93,.11],tile,gold,6)
  var arch:=cast()
  for i in 3:counterweights.append(instance(arch,Z*(i-1)*gap*.54,root))
 var pieces:=8+style*2
 var pitch:=gap*2./pieces
 begin_mesh()
 block(U*-.28,Vector3(4.,.56,pitch-.03),tile)
 block(U*-.64,Vector3(3.42,.23,pitch*.84),SLATE)
 for s in [-1.,1.]:
  var p:Vector3=X*1.81*s
  rod(p-Z*pitch*.5,p+Z*pitch*.5,.22,.12,BRONZE)
  var line:Vector3=p-X*.21*s+U*.066
  rod(line-Z*pitch*.49,line+Z*pitch*.49,.088,.064,glow,false,1.19)
  rod(U*.04-Z*.43,U*.04+X*s*.84+Z*.1,.072,.048,gold,false,.6)
 var part:=cast()
 for i in pieces:plates.append(instance(part,Vector3.ZERO,root))
 floor_body=StaticBody3D.new()
 floor_body.collision_layer=0;floor_body.collision_mask=0
 var floor_box:=CollisionShape3D.new()
 var box:=BoxShape3D.new()
 box.size=Vector3(4.,.56,gap*2.)
 floor_box.shape=box;floor_box.position.y=-.28
 floor_body.add_child(floor_box);root.add_child(floor_body)

func pose(progress:float,dt:float) -> void:
 pulse=fmod(pulse+dt,TAU*20.)
 for i in wheels.size():
  wheels[i].rotation.z=pulse*(.2 if i==1 else -.3)+progress*(1. if i==1 else -1.5)
 for i in iris.size():
  var angle:=i*PI/6.+pulse*.1
  iris[i].rotation.z=angle+progress*.81
  iris[i].position=iris_center+X.rotated(Z,angle)*progress
 if latched==progress:return
 latched=progress
 for i in arrows.size():
  arrows[i].rotation.y=(PI if i==0 else 0.) if progress>=1. else -flank*PI*.5
 for i in counterweights.size():
  counterweights[i].position.y=.64+(1.-progress)*(3.+absf(i-1.)*2.5)
 for i in plates.size():
  var t:=(i+.5)/plates.size()
  var slide:=1.-smoothstep(absf(t-.5)*.7,.65+absf(t-.5)*.7,progress)
  var signum:=1. if i%2 else -1.
  plates[i].rotation=Vector3(signum*.19,0.,signum*.82)*slide
  plates[i].position=Vector3(signum*slide*(2.+sin(t*PI)*4.),-slide*(2.4+2.3*sin(t*PI)),gap*(1.-2.*t))

func build(field,cell:Dictionary,mask:int) -> void:
 layer=mask;flank=-cell.side;style=cell.style
 root=Node3D.new();field.frame.add_child(root);root.position=cell.center
 tile=[Color("16405b"),Color("364271"),Color("4a3067")][style]
 glow=[Color("69f5ff"),Color("88ffe0"),Color("ff94df")][style]
 stone=Color("cd9866");gold=Color("ffdb83")
 material=ShaderMaterial.new()
 material.shader=preload("res://shaders/city_shard.gdshader")
 material.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 material.set_shader_parameter("resonance",glow)
 material.set_shader_parameter("light_filter",Vector3(.6,.66,.84))
 plan={"frame":root}
 begin_mesh();terrace(cell);skyline(cell)
 if cell.has("regulator"):train(cell.radius)
 finish_mesh(layer,material)
 clockwork(cell);drawbridge(cell)
 if cell.last:Target.attach(root,field.heart_id(cell.wing),Vector3(0,2.34,-cell.radius-8.24))
