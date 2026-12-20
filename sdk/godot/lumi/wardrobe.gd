# SPDX-License-Identifier: GPL-3.0-or-later
extends "tailcoat.gd"
## Sleeves and hip kit reflect the trade. Boot and trouser options fit all
## three trades and both leg cuts. All rigid trim shares local skin weights.
static var pennants:={}
var wide:bool
var shoe:int

static func scarf_tails(style:int)->ArrayMesh:
 if pennants.has(style):return pennants[style]
 var g:=preload("loom.gd").new()
 g.pattern=TWILL
 for k in 2:
  for i in 22:
   var t:=i/21.
   for j in 7:
    var u:=(j-3)/3.
    var v:=t-.052*(1.-absf(u))*t*t*t
    var x:=-v*(.304-k*.064-.053*style)
    var y:=-v*(.066+k*.059)+.037*sin(v*5.4)+(.025+.007*sin(PI*v))*u
    var z:=-v*.148-.026*u+.013*cos(PI*u)+.014*k
    var tint:=SCARF.darkened(.15*k+.057*u+.085*cos(v*11.))
    if style==2 and i in [16,18]:tint=CREAM
    g.vertex(Vector3(x,y,z),tint,0.,0.)
   if i:g.join(7,false)
 pennants[style]=g.bake()
 return pennants[style]

func sleeve_point(s:float,y:float)->Vector3:
 var x:=lerpf(.152,.116,(y-.485)/.107)
 if y<.485:x=lerpf(.193,.152,(y-.378)/.107)
 return Vector3(x*s,y,maxf(0.,.485-y)*.083)

func arm(s:float,side:String)->void:
 var a:="upper_arm"+side
 var b:="forearm"+side
 var h:="hand"+side
 var upper:=job!=1 or mantle!=0
 var cuff:float=[.414,.562,.524][job]+.013*cut
 if mantle==1:cuff=.435 if job!=2 else .469
 if mantle==2:cuff=.528
 var trim:=binding if job==0 or mantle!=0 else WORK
 var normal:=Vector3(.951,.31*s,0.)
 # Continuous skin under a turned cuff; reinforce the cuff with two rolled edges.
 pattern=PLAIN
 for j in 9:
  var y:float=[.358,.372,.393,.417,.443,.469,.49,.534,.60][j]
  y=minf(y,cuff+.021)
  var w:float=[.014,.02,.024,.027,.03,.029,.025,.029,.032][j]
  bind(b,a,smoothstep(.452,.523,y))
  if j<2:bind(h,b,.44+.36*j)
  ring(sleeve_point(s,y),normal*w,Z*w,flesh,14)
  if j:join(14)
  if y>=cuff+.021:break
 if upper:
  pattern=TWILL
  var bottom:=cuff+.003
  for j in 15:
   var y:=lerpf(bottom,.632,j/14.)
   var w:=.0395+.003*sin((y-.46)*38.)+.0027*sin((y-.464)*88.)
   if j>=11:w=[.044,.041,.033,.019][j-11]
   bind(b,a,smoothstep(.459,.513,y))
   if y>.584:bind(a,"chest",.76*smoothstep(.584,.63,y))
   var mid:=sleeve_point(s,minf(y,.597))-X*s*.024*smoothstep(.582,.632,y)
   mid.y=y
   for i in 16:
    var angle:=TAU*i/16.
    var d:=w+.00182*sin(6.*angle+y*84.)
    var p:=mid+(normal*sin(angle)+Z*cos(angle))*d
    vertex(p,fabric.darkened(.09*cos(angle*4.+y*147.)),0.,0.)
   if j:join(16)
  bind(b,a,smoothstep(.462,.519,cuff))
  var w:=.043 if job==0 else .044
  for j in 7:
   var dy:float=[-.027,-.029,-.024,-.003,.009,.013,.014][j]
   var r:float=w+[-.026,.001,.002,.0,-.002,-.004,-.013][j]
   var col:=trim.darkened(.72 if j==0 else .21 if j==6 else 0.)
   ring(sleeve_point(s,cuff+dy),normal*r,Z*r,col,16)
   if j:join(16)
  var p:=sleeve_point(s,cuff-.006)+normal*s*w
  oval(p,Vector3(.004,.006,.006),hardware,0.,.72,Basis.IDENTITY,8)
  if mantle==1:
   for i in 2:
    hoop(sleeve_point(s,cuff-.017+i*.014),normal*(w+.002),Z*(w+.002),.0018,hardware,.0,.46,17)
  if mantle==2:
   bind(a,"chest",.19)
   pattern=BROCADE
   for j in 8:
    var y:=.544+j*.012
    var r:float=[.065,.068,.062,.06,.054,.042,.029,.005][j]
    var col:=binding if j<2 else fabric.darkened(.27)
    ring(sleeve_point(s,y),normal*r,Z*(r+.004),col,17)
    if j:join(17)
 else:
  bind(a,"chest",.22)
  pattern=BROCADE
  for j in 8:
   var y:=.554+.01*j
   var d:float=[.036,.042,.043,.042,.041,.038,.028,.004][j]
   ring(sleeve_point(s,y),normal*d,Z*(d+.006),SEAM if j<2 else fabric,16)
   if j:join(16)
 hand(s,h)

static func palm_basis(forward:Vector3,inward:Vector3)->Basis:
 var contact:=inward.slide(forward).normalized()
 if contact.is_zero_approx():contact=forward.cross(X if absf(forward.x)<.91 else Y).normalized()
 var lateral:=forward.cross(contact).normalized()
 return Basis(lateral,forward,lateral.cross(forward))

func hand(s:float,h:String)->void:
 bind(h)
 pattern=PLAIN
 var rest:=rig.get_bone_global_rest(joint)
 var b:=palm_basis(rest.basis.y.normalized(),X*-s)
 var p:=rest.origin
 var tint:=flesh
 oval(p+b.y*.023,Vector3(.027,.034,.018),tint,0.,0.,b,14)
 for i in 3:
  var u:=float(i-1)
  var base:=p+b.y*.037+b.x*(u*.016)
  var tip:=p+b.y*(.093-.009*u*u)+b.x*(u*.025)+b.z*.015
  curve(base,base+b.y*.021-b.z*.01,tip-b.y*.014-b.z*.013,tip,
   Vector4(.0107,.0118,.012,.003),b.x,1.066,tint,tint.lightened(.072),0.,0.,7,8)
 var thumb:=p+b.y*.017-b.x*.016
 curve(thumb,thumb-b.x*.017+b.z*.005,thumb-b.x*.023+b.z*.024+b.y*.026,
  thumb-b.x*.018+b.z*.033+b.y*.029,Vector4(.012,.016,.012,.0006),
  b.x,1.,tint,tint.lightened(.08),0.,0.,7,8)

func leg(s:float,side:String)->void:
 var thigh:="thigh"+side
 var shin:="shin"+side
 var foot:="foot"+side
 var x:=.079*s
 var hem:=WORK if job==2 else pants.darkened(.18)
 bind(shin)
 pattern=PLAIN
 for i in 6:
  var y:=.024+.032*i
  var d:float=[.024,.028,.029,.031,.034,.04][i]
  if shoe==1 or i>=2:ring(Vector3(x,y,-.003),X*d,Z*d,flesh,16)
  elif i<2:continue
  if i>2 or (shoe==1 and i):join(16)
 pattern=TWILL
 const SECTIONS:=[
  [.165,.027],[.158,.041],[.158,.049],[.16,.052],[.166,.052],[.176,.053],
  [.179,.052],[.18,.048],[.184,.053],[.191,.058],[.206,.064],[.232,.067],
  [.255,.066],[.287,.065],[.318,.064],[.354,.061],[.378,.061],
  [.398,.057],[.409,.045],[.431,.018],[.441,.003]]
 for j in SECTIONS.size():
  var r:Array=SECTIONS[j]
  var y:float=r[0]
  if wide:y-=.022*(1.-smoothstep(.179,.256,y))
  bind(shin,thigh,smoothstep(.199,.253,y))
  if y>.346:bind(thigh,"pelvis",smoothstep(.346,.404,y))
  var center:=Vector3(s*lerpf(.077,.052,smoothstep(.158,.405,y)),y,.01-.015*smoothstep(.232,.373,y))
  var w:float=r[1]+(.007 if wide and j in [9,10,11,12,13] else .0)
  for i in 19:
   var a:=TAU*i/19.
   var pleat:=cos(8.*a+y*21.)*smoothstep(.08,.193,.359-y)
   var d:=w+.0028*pleat
   var color:=pants.darkened(.109*pleat+.23*pow(maxf(.0,-s*sin(a)),2.))
   if j<8:color=hem.darkened(.19 if j<2 or j==7 else .049*pleat)
   vertex(center+Vector3(d*sin(a),.0019*sin(4.*a),d*1.14*cos(a)),color,0.,0.)
  if j:join(19)
 if job==2:knee(s,shin,thigh)
 if shoe==1:web(x,foot)
 else:boot(x,shin,foot)

func knee(s:float,shin:String,thigh:String)->void:
 pattern=PATCH
 for j in 9:
  var t:=j/8.
  var half:=.603+.098*sin(PI*t)-.145*(int(j==0)+int(j==8))
  for i in 10:
   var u:=(i/9.-.5)*2.
   var a:=s*(.21+half*u)
   var y:=.197+t*.084+.007*u*t-.003*u
   bind(shin,thigh,smoothstep(.199,.253,y))
   var w:=.071+.008*int(wide)-.006*pow((t-.5)*2.,2.)
   var color:=Color("b1724e")
   vertex(Vector3(s*.071+w*sin(a),y,.01+w*1.14*cos(a)),color,0.,0.)
   weave[-1]=Vector2(i/9.,t)
  if j:join(10,false,s<0.)

func web(x:float,foot:String)->void:
 bind(foot)
 pattern=PLAIN
 # A broad heel joins three splayed, gently curved webbed toes.
 for j in 10:
  var t:=j/9.
  var y:float=[.001,.002,.004,.012,.022,.032,.048,.057,.067,.078][j]
  var w:float=[.023,.042,.048,.049,.048,.047,.044,.038,.032,.027][j]
  var p:=Vector3(x,y,lerpf(.018,-.005,smoothstep(.37,.94,t)))
  ring(p,X*w,Z*(w*1.26),flesh.darkened(.17*(1.-smoothstep(.0,.26,t))),16,0.,0.,.79)
  if j:join(16)
 for i in 3:
  var dir:=float(i-1)
  var side:=Basis(Y,dir*.127)
  for j in 10:
   var t:=j/9.
   var d:float=[.032,.026,.022,.021,.0205,.0202,.019,.016,.012,.001][j]
   var z:=.034+(.077-.008*absf(dir))*t
   var p:=Vector3(x+dir*(.026+.01*t),.021-.002*t+.017*(1.-t)*(1.-t),z)
   ring(p,side.x*d,-Y*d,flesh.lightened(.064*t),13)
   if j:join(13)

func boot(x:float,shin:String,foot:String)->void:
 bind(foot)
 pattern=LEATHER
 var leather:=HIDE if shoe==0 else Color("583235")
 var toe:=Color("cc7531")
 for j in 12:
  var y:float=[.002,.005,.014,.017,.019,.023,.029,.044,.052,.062,.07,.081][j]
  var d:float=[.976,1.,1.,1.,.986,.952,.951,.916,.852,.751,.603,.151][j]
  for i in 20:
   var a:=TAU*i/20.
   var front:=cos(a)
   var half:=.052+.006*front
   var color:=INK if j<3 else SEAM if j==3 else leather
   var metal:=0.
   if shoe==2 and front>.536 and j>=4:
    color=toe if j>5 else GOLD
    metal=.81
   var p:=Vector3(x+half*d*sin(a),y,.028+.087*d*front)
   vertex(p,color,0.,metal)
  if j:join(20)
 oval(Vector3(x,.069,-.007),Vector3(.045,.053,.051),leather,0.,0.,Basis.IDENTITY,16)
 bind(shin)
 for j in 7:
  var w:float=[.039,.045,.045,.046,.051,.052,.044][j]
  var tint:=leather if j<4 else CREAM.darkened(.14) if shoe==0 else INK
  ring(Vector3(x,.061+.011*j,-.003),X*w,Z*(w+.004),tint,16)
  if j:join(16)
 if shoe==0:
  oval(Vector3(x,.09,.046),Vector3(.015,.016,.006),GOLD,0.,.76)
  oval(Vector3(x,.091,.05),Vector3(.006,.006,.003),SEAM,0.,.83)
 else:
  for i in 3:
   var p:=Vector3(x,.066+i*.012,.047)
   pipe([p-X*.023-Z*.004,p,p+X*.023-Z*.004],.0024,SEAM,0.,0.,5)
   for s in [-1.,1.]:
    oval(p+X*.023*s-Z*.004,Vector3.ONE*.0043,GOLD,.0,.56,Basis.IDENTITY,8)
 bind(foot)
 var rim:=PackedVector3Array()
 for i in 25:
  var a:=i*TAU/25.
  rim.append(Vector3(x+(.052+.006*cos(a))*sin(a),.016,.028+.087*cos(a)))
 pipe(rim,.0015,SEAM,0.,.21,4,true)


func suit(skeleton:Skeleton3D,branch:int,work:int,parts:Dictionary)->ArrayMesh:
 rig=skeleton;job=work;cut=parts.cut
 mantle=parts.mantle;fitting=parts.fitting
 wide=parts.trousers==1
 shoe=(job+parts.footwear)%3
 fabric=CLOTH[job];pants=LEGS[job];flesh=SKIN[branch]
 strap=HIDE if job==0 else Color("d4a166")
 hardware=GOLD if job!=1 else Color("e5c3a4")
 binding=CREAM
 match parts.palette:
  1:
   fabric=Color("296f6b");pants=Color("243c4a")
   binding=Color("ffc456");strap=Color("80412d")
  2:
   fabric=Color("754470");pants=Color("46344e")
   binding=Color("ffcdaf");strap=Color("426475")
  3:
   fabric=Color("bc6d22");pants=Color("643d36")
   binding=Color("b9f5d9");strap=Color("404353")
 if fitting==1:hardware=Color("9ed8e6")
 if fitting==2:hardware=Color("f5a537")
 if parts.pigment==1:flesh*=Color(.91,1.04,1.07)
 if parts.pigment==2:flesh*=Color(1.11,.964,.93)
 coat()
 preload("kit.gd").new().attach(self,job,parts.gear)
 for s in [-1.,1.]:
  var side:=".L" if s>0. else ".R"
  leg(s,side);arm(s,side)
 return bake()
