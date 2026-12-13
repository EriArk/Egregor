# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_mesh.gd"
## Stonework, the pier and both paths share one collision mesh. Animated field
## markings live on their own batches and cannot change walkable surfaces.
const Dig=preload("cluster_fields.gd")
const PALETTES:=[
 ["172e51","e2bc9f","62eafa","ffd68c"],
 ["144458","bce5cc","59ffd5","8abaff"],
 ["23385a","dbc2a4","b0fc6c","ff97a5"],
 ["3e3057","dabca8","ff92ac","96f9ff"]]
var dig:Dig

func make(site:Dig,parent:Node3D,layer:int)->Array:
 dig=site;m=site;plan=site
 m.frame=Node3D.new();parent.add_child(m.frame);m.frame.position=-U*3.9
 var colors:Array=PALETTES[dig.purpose]
 tile=Color(colors[0]);stone=Color(colors[1]);glow=Color(colors[2]);accent=Color(colors[3])
 gold=Color("e8ab6f")
 mat.shader=preload("res://shaders/city_shard.gdshader")
 mat.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 mat.set_shader_parameter("resonance",glow)
 mat.set_shader_parameter("light_filter",Vector3(.68,.77,.87))
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in 2:field(j)
 for id:int in [m.stops.gate,m.stops.crown]:
  var p:Vector3=m.nodes[id].p
  for k in 3:arc(U*2.,X,U,2.1+.14*k,.03,PI-.03,.052,glow,1.9)
  for k in 12:
   var dir:=fan(TAU*k/12.)
   vein(dir*1.55+U*.032,dir*2.12+U*.032,.062,accent)
  var glyphs:=batch(m.frame);glyphs.position=p
  dig.gates.append(glyphs);glyphs.hide()
 var crown:=dig.marker(m.stops.crown)
 jewel(crown,.6,glow)
 for k in 2:arc(crown,X,U.rotated(X,.6-k*1.2),1.04,0.,TAU,.048,accent,1.6)
 dig.relic=batch(m.frame);dig.relic.hide()
 Target.attach(dig.relic,dig.traces[2],crown)
 tower()
 for span in m.spans:
  var a:Vector3=m.nodes[span.a].p;var b:Vector3=m.nodes[span.b].p
  var d:=a.direction_to(b)
  var inset:=7. if span.a==0 else 5.2
  causeway(a+d*inset,b-d*5.2)
  if span.a!=0:arcade(a,b,span.a*10+span.b)
 for id in range(1,m.nodes.size()):
  var p:Vector3=m.nodes[id].p
  var side:int=m.nodes[id].glyph
  var r:=12.8 if side>=0 else 9.
  dais(p,r)
  tube([p-U*14.,p-U*6.,p-U*1.3],[.22,r*.49,r*.64],INK,tile,10)
  var axis:=dig.outward(id)
  if side>=0:
   inlay(p,axis,side)
   exhibit(id,side)
   debris(id,axis)
  else:
   var y:=U*2.
   arc(p+y,X,U,2.63,-.5,PI+.5,.19,stone)
   for signum:float in [-1.,1.]:
    var foot:=p+X*signum*2.62
    tube([foot,foot+y,foot+U*3.],[.44,.25,.05],SLATE,gold)
   if id==m.stops.crown:plinth(crown-U*1.53)
  hull(p-U,Vector3(r*2.,26.,r*2.))
 return [finish_mesh(layer,mat)]

func jewel(p:Vector3,r:float,c:Color)->void:
 tube([p-U*r,p,p+U*r],[.01,.57*r,.01],c.darkened(.44),c,6,2.)

func field(j:int)->void:
 var color:=Color("8deeff" if dig.laws[j]==0 else "fbe39a")
 var r:=Dig.RADIUS
 arc(U*.09,X,Z,r,0.,TAU,.065,color,1.9)
 for k in 16:
  var axis:=fan(TAU*k/16.)
  var side:=axis.cross(U)
  if dig.laws[j]==0:
   var v:=axis*r
   vein(v+U*.15,v+U*(1.+.48*(k%2)),.037,color)
   for signum:float in [-1.,1.]:
    vein(v+U*.66+side*.26*signum,v+U*1.,.045,color)
  else:
   var v:=axis*r*.91+U*.06
   for signum:float in [-1.,1.]:
    vein(v+X*.32*signum-Z*.32,v+Z*.23,.075,color)
 var shell:=batch(m.frame)
 shell.position=m.nodes[m.circuit[j]].p
 dig.fields.append(shell)

func plinth(p:Vector3)->void:
 tube([p,p+U*.18,p+U*.25,p+U*.66,p+U*.74],[.83,.75,.44,.54,.67],INK,stone,10)
 arc(p+U*.76,X,Z,.59,0.,TAU,.044,glow,1.6)

func exhibit(id:int,j:int)->void:
 var p:=dig.marker(id)
 plinth(p-U*1.53)
 var x:=dig.outward(id).cross(U)
 # What survived the earlier layer is different from what was fitted later.
 var form:=(dig.purpose*2+j)
 match form:
  0,3,7:
   var end:=TAU-.047*dig.age
   arc(p,x,U,.69,.0,end,.088,stone)
   arc(p,x,U,.54,.0,end,.032,glow,1.7)
   for k in (4 if form==0 else 11):
    var v:=x*cos(k*.53)+U*sin(k*.53)
    vein(p+v*.42,p+v*.61,.032,gold)
   if form!=0:vein(p,p+x*.25+U*.33,.05,accent)
  2,4:
   for k in 7:
    var v:=fan(TAU*k/7.)
    var h:=p+v*.43
    tube([p-U*.77,h-U*.4,h,h+v.cross(U)*.35+U*.5],[.058,.085,.043,.016],stone,accent,5,.64)
    if form==4:jewel(h+U*.36,.16,glow)
  6:
   for signum:float in [-1.,1.]:
    var v:=p+x*signum*.31
    rod(p-U*.65,v-U*.3,.13,.12,stone)
    rod(v-U*.3,v+U*.66,.13,.13,gold)
    vein(v,v+U*.71,.069,accent)
  _:
   for k in 3:arc(p,x.rotated(U,k*.9),U,.73,0.,TAU,.036,stone)
   if form==1:
    for k in 7:jewel(p+fan(.9*k)*.53,.12,glow)
 jewel(p,.37,glow)
 Target.attach(m.frame,dig.traces[j],p)

func debris(id:int,axis:Vector3)->void:
 var edge:Vector3=m.nodes[id].p+axis*8.
 var side:=axis.cross(U)
 for k in range(-3,4):
  var base:=edge+side*k*2.
  var a:=dig.sample("fracture/%d/%d"%[id,k])
  var h:=2.+(15.-dig.age)*a
  if k==0:h=1.
  var end:=base+U*h
  tooth(base-U*1.6,end,.74,axis*a*3.,tile)
  if k!=0:
   for n in 2+floori(dig.age*.25):
    var p:=end+U*(1.+n*1.45)+axis*(a*4.+n*.6)
    block(p,Vector3(.5,.6,.52),stone,false,.0,Basis(side,a*1.4+n))
   vein(end-U*h*.6-axis*.71,end-axis*.32,.044,accent)

func tower()->void:
 var base:=Dig.HUB
 var h:=45.+dig.sample("mast")*24.
 var head:=base+U*h*.58
 var drop:=-U*38.
 hull(base+U*14.,Vector3(61.,159.,61.))
 tube([base+drop,base-U*9.,base,base+U*11.,head],[.18,9.,12.,7.,2.],INK,tile,12)
 for k in 12:
  var v:=fan(TAU*k/12.)
  var root:=base+v*14.
  var wear:=dig.sample("crown/"+str(k))
  var reach:=h*(.48+wear*.67)
  if dig.purpose==1:reach*=.52
  var bend:=v.cross(U)*(6.*wear)+v*(6. if dig.purpose==2 else -5.)
  tooth(root+drop*(.4+wear),root+U*reach,3.,bend,tile if k%2 else SLATE)
  vein(root-U*7.-v*3.,head+v*6.,.19,glow)
  if dig.purpose==2:
   for j in 3:
    var p:=root+U*(reach*.51+3.*j)
    tooth(p,p+v*7.+U*6.,1.6,v.cross(U)*2.,stone)
    jewel(p+v*8.+U*6.,1.22,accent)
 jewel(head,8.,glow)
 for j in 3:
  var d:=X.rotated(U,j*.66)
  var b:=U.rotated(d,[.42,1.42,1.2,.0][dig.purpose]+.12*j)
  var center:=head-U*j*7.
  var r:=21.+3.*j
  for n in 6:
   var angle:=(n+.065*j)*TAU/6.
   var tip:=angle+.97-dig.age*.048*dig.sample("break/%d/%d"%[j,n])
   arc(center,d,b,r,angle,tip,1.05,stone)
   arc(center,d,b,r-1.45,angle,tip,.18,glow,1.55)
   var spur:=d*cos(angle)+b*sin(angle)
   tooth(center+spur*r,center+spur*(r+3.),1.,d.cross(b)*1.4,gold)
 if dig.purpose==3:
  for j in 4:arc(head-U*(15.+3*j),X,Z,13.+j*2.,0.,TAU,.78,BRONZE)

# The field controls are inlaid into the floor. Broken pavers stop before
# the walking surface, so their apparent depth never catches the capsule.
func inlay(p:Vector3,axis:Vector3,j:int)->void:
 var side:=axis.cross(U)
 var ink:=accent if dig.laws[j]==0 else gold
 for k in 12:
  var a:=TAU*k/12.
  var v:=fan(a)
  var tangent:=v.cross(U)
  var start:=p+U*.024+v*2.25
  var mid:=p+U*.024+v*4.35
  var end:=p+U*.024+v*7.67
  rod(start,mid+tangent*.92,.085,.023,BRONZE)
  rod(mid+tangent*.92,end,.063,.023,stone)
  if k%3==0:vein(start,mid+tangent*.92,.036,ink)
  var q:=p+U*.05+v*6.94
  rod(q-v*.55,q+v*.55,.24,.035,ink,false,.68)
 arc(p+U*.05,X,Z,2.21,0.,TAU,.059,BRONZE)
 arc(p+U*.05,X,Z,1.72,0.,TAU,.035,ink,.91)
 for signum:float in [-1.,1.]:
  var q:=p+side*signum*3.42+axis*3.9
  var v:=axis*.87+side*signum*.42
  for n in 4:
   var leaf:=q+v*n*.69
   var tip:=leaf+U*(.75+dig.sample("leaf/%d/%d"%[j,n])*1.7)
   tube([leaf,leaf+U*.62,tip+side*signum*.42],[.36,.23,.01],tile,ink,5,.51)
   jewel(tip+side*signum*.42,.23,ink)

func arcade(a:Vector3,b:Vector3,branch:int)->void:
 var d:=a.direction_to(b)
 var side:=d.cross(U)
 for k in 3:
  var p:=a.lerp(b,.26+.24*k)
  var height:=3.4+4.*dig.sample("arch/%d/%d"%[branch,k])
  var roof:=p+U*height
  var broken:=dig.sample("loss/%d/%d"%[branch,k])<dig.age*.065
  for signum:float in [-1.,1.]:
   var dir:=side*signum
   var root:=p+dir*3.52
   var cap:=root+U*height
   if broken and signum>0.:cap-=U*height*.59
   tube([root-U*6.,root-U*.72,root,cap-U*.62,cap],[.05,.77,.57,.34,.65],tile,stone,7)
   vein(root-dir*.48,cap-dir*.48,.052,glow)
   rod(root-U*.29,p-U*.91,.74,.6,SLATE)
   tube([cap-U*.24,cap],[.58,.73],gold,stone,7,.14)
  var start:=1.87 if broken else 0.
  arc(roof,side,U,3.53,start,PI,.37,stone)
  arc(roof,side,U,3.03,start,PI,.059,glow,1.6)
  if not broken:
   jewel(roof+U*2.62,.56,accent)
   for signum:float in [-1.,1.]:
    var tip:=roof+side*signum*3.54
    tooth(tip,tip+U*3.,.38,side*signum*.6,SLATE)
  hull(p+U*2.,Vector3(10.,21.,10.))
