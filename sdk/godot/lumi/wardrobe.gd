# SPDX-License-Identifier: GPL-3.0-or-later
extends "form.gd"
## One skinned mesh per look. Skin, neck and hands follow the wearer.
## Jackets, pockets, boots and tools follow the job, independently of origin.
const SKIN=[Color("58306b"),Color("67b59a"),Color("763148")]
const CLOTH=[Color("12516a"),Color("bd4e29"),Color("335373")]
const LEGS=[Color("23435a"),Color("154155"),Color("294361")]
const GOLD=Color("f2ac4a")
const HIDE=Color("783921")
const SEAM=Color("c47738")
const INK=Color("372332")
const CREAM=Color("ffe4ad")
const SCARF=Color("ffab18")
const WORK=Color("70929e")
const MINT=Color("8bfded")
var fabric:Color
var pants:Color
var flesh:Color
var job:int

func trunk(y:float)->void:
 if y>.495:bind("spine","chest",smoothstep(.495,.564,y))
 else:bind("pelvis","spine",smoothstep(.4,.49,y))

func coat()->void:
 var layers:=[[.362,.137,.098],[.37,.139,.099],[.392,.134,.096],[.421,.122,.086],
  [.448,.108,.082],[.472,.106,.081],[.501,.112,.087],[.539,.122,.091],[.57,.13,.089],
  [.592,.128,.083],[.609,.11,.077],[.621,.078,.057],[.626,.034,.034]]
 for j in layers.size():
  var row:Array=layers[j]
  var y:float=row[0]
  trunk(y)
  var c:=fabric if j>1 else [GOLD,CREAM,pants][job] as Color
  for i in 32:
   var a:=i*TAU/32.
   var h:=y
   if job!=2:h+=.028*maxf(0.,1.-absf(sin(a))*2.8)*maxf(cos(a),0.)*(1.-smoothstep(.36,.445,y))
   vertex(Vector3(row[1]*sin(a),h,row[2]*cos(a)),c,0.,0.)
  if j:join(32)
 # Tailored front placket and overlapping lapels.
 for j in 8:
  var row:Array=layers[j+3]
  trunk(row[0])
  var dx:=.008 if job==0 else lerpf(-.077,.065,j/7.) if job==1 else .0
  var z:float=row[2]*sqrt(1.-pow(dx/row[1],2.))+.002
  for x in [-.006,.006]:
   vertex(Vector3(dx+x,row[0],z-x*dx*6.),[GOLD,CREAM,INK][job],0.,.08)
  if j:join(2,false)
 bind("chest")
 if job!=2:
  for s in [-1.,1.]:
   var points:=[Vector3(.041*s,.634,.058),Vector3(.111*s,.604,.048),Vector3(.074*s,.573,.079),Vector3(.006*s,.53,.098)]
   var colour:=CREAM if job==0 else Color("e87a39")
   for p in points:vertex(p,colour,0.,0.)
   var i:=pos.size()-4
   tri(i,i+1,i+2);tri(i,i+2,i+3)
   pipe(PackedVector3Array(points),.003,GOLD if job==0 else CREAM)
 if job==0:
  for k in 3:
   var y:=.471+.034*k
   trunk(y)
   for s in [-1.,1.]:
    oval(Vector3(.028*s,y,.085+.003*k),Vector3(.009,.009,.007),GOLD,0.,.65)
   box(Vector3(0,y,.086+.004*k),Vector3(.032,.0045,.006),SEAM)
 if job==2:
  box(Vector3(-.062,.555,.076),Vector3(.036,.033,.01),pants,.0,Basis(Vector3.UP,-.38))
  box(Vector3(-.062,.58,.081),Vector3(.038,.011,.012),WORK,.0,Basis(Vector3.UP,-.38))
  for i in 3:oval(Vector3(.043+.011*i,.552,.091-.004*i),Vector3(.004,.008,.004),MINT,.78)
 # Neck closes the collar even on a head turn.
 for j in 4:
  var y:=.598+.034*j
  bind("chest","neck",smoothstep(.607,.671,y))
  ring(Vector3.UP*y,Vector3.RIGHT*(.038-.002*j),Vector3.BACK*.039,flesh,18)
  if j:join(18)
 bind("chest")
 var scarf:=SCARF if job==0 else HIDE if job==1 else GOLD
 for i in 3:
  var tilt:=Basis(Vector3.BACK,(-.13+.12*i) if job==0 else .0)
  var w:float=[.086,.063,.067][job]
  oval(Vector3(0,.619+i*.01,0),Vector3(w+.008-.005*i,.023,w-.003*i),scarf.darkened(.15 if i==0 else .0),0.,.65 if job==2 else .0,tilt,24)
 if job==0:
  oval(Vector3(-.068,.627,.003),Vector3(.037,.027,.037),SCARF)
 if job==2:
  for s in [-1.,1.]:
   for k in 2:
    oval(Vector3(s*(.028+.02*k),.631,.063-.009*k),Vector3.ONE*.006,INK)
 belt()

func belt()->void:
 # Diagonal strap follows the torso blend instead of cutting across it.
 if job!=2:
  for side in [-1.,1.]:
   for j in 11:
    var t:=j/10.
    var x:=lerpf(-.116,.085,t)
    var y:=lerpf(.399,.611,t)
    trunk(y)
    var z:=.038+.059*sin(t*2.81)
    for m in [-1.,1.]:
     vertex(Vector3(x+.011*m,y-.011*m,side*(z-.012*m*(t-.41))),HIDE if job==0 else Color("dba669"),0.,.07)
    if j:join(2,false)
  bind("chest")
  box(Vector3(.032,.553,.096),Vector3(.023,.014,.009),GOLD,.7,Basis(Vector3.BACK,-.77))
  box(Vector3(.032,.553,.103),Vector3(.015,.009,.004),HIDE,.1,Basis(Vector3.BACK,-.77))
 bind("pelvis","spine",.15)
 var width:=.125
 for i in 4:
  var d:=.005 if i in [1,2] else .0
  ring(Vector3(0,.402+.014*i,0),Vector3.RIGHT*(width+d-i*.003),Vector3.BACK*(.094+d-i*.002),HIDE if job!=1 else pants,24)
  if i:join(24)
 box(Vector3(0,.424,.098),Vector3(.03,.021,.008),GOLD,.72)
 box(Vector3(0,.424,.106),Vector3(.02,.012,.004),INK)
 if job==0:oval(Vector3(0,.424,.11),Vector3(.014,.005,.006),MINT,.6)
 else:box(Vector3(.008,.424,.113),Vector3(.016,.003,.003),GOLD,.62)
 for s in [-1.,1.]:
  var angle:float=s*.92
  var rotate:=Basis(Vector3.UP,angle)
  var p:=rotate.z*.121+Vector3.UP*.405
  if s<0. and job==1:
   for i in 2:
    var q:=p+rotate.x*(i-.5)*.051
    oval(q-Vector3.UP*.032,Vector3(.024,.037,.024),MINT if i==0 else SCARF,.13,.25)
    oval(q,Vector3(.015,.023,.015),GOLD,.0,.71)
    oval(q+Vector3.UP*.01,Vector3(.018,.009,.018),HIDE)
   continue
  if s>0. and job==0:continue
  var w:=.054 if job==0 else .041
  box(p,Vector3(w,.046,.018),HIDE if job!=1 else Color("cb8b52"),.0,rotate)
  box(p+rotate.z*.015+Vector3.UP*.018,Vector3(w+.002,.024,.009),SEAM if job!=1 else CREAM,.0,rotate)
  oval(p+rotate.z*.024,Vector3.ONE*.009,GOLD,.15,.62)
  if job==0:
   for j in 2:
    var top:=p+Vector3.UP*(.077+.019*j)+rotate.x*(j-.5)*.042
    pipe([top-Vector3.UP*.052,top],.016,CREAM,0.,0.,10)
    hoop(top,Vector3.RIGHT*.014,Vector3.BACK*.014,.002,SEAM,0.,0.,12)
  if job==2 and s>0.:
   for j in 3:hoop(p+rotate.z*(.018+j*.006),rotate.x*.033,Vector3.UP*.047,.004,Color("db9150"),0.,0.,20)

static var pennant:ArrayMesh

static func scarf_tails()->ArrayMesh:
 if pennant:return pennant
 var g:=preload("form.gd").new()
 for k in 2:
  for i in 19:
   var t:=i/18.
   var stripe:=i in [14,16]
   for j in 5:
    var u:=(j-2)*.5
    var v:=t-.072*(1.-absf(u))*t*t*t
    var x:=-v*(.23-k*.09)+.023*sin(TAU*v)
    var y:=-v*(.114+k*.084)+.028*sin(v*5.)+.03*u
    var z:=-v*.236-.018*u+.008*cos(PI*u)
    g.vertex(Vector3(x,y,z),CREAM if stripe else SCARF.darkened(.15*k+.06*u),0.,0.)
   if i:g.join(5,false)
 pennant=g.bake()
 return pennant

# Duplicate the seam with identical weights. Prevent interpolation from
# colouring bare forearms and ankles with the dye of the next sleeve.
func seam(at:Vector3,w:float,ratio:float,col:Color,previous:Color,n:int,first:bool)->void:
 var x:=Vector3.RIGHT*w
 var z:=Vector3.BACK*w*ratio
 if not first and col!=previous:
  ring(at,x,z,previous,n)
  join(n)
  ring(at,x,z,col,n)
 else:
  ring(at,x,z,col,n)
  if not first:join(n)

func arm(s:float,side:String)->void:
 var a:="upper_arm"+side
 var b:="forearm"+side
 var h:="hand"+side
 var style:=CREAM if job!=2 else WORK
 var previous:=fabric
 var rows:=[[.367,.197,.026],[.38,.193,.03],[.391,.19,.035],[.41,.18,.041],[.432,.172,.044],
  [.45,.166,.041],[.48,.153,.041],[.49,.151,.046],[.51,.145,.046],[.534,.134,.049],
  [.566,.126,.052],[.59,.116,.052],[.612,.106,.045],[.626,.103,.021],[.628,.10,.002]]
 for j in rows.size():
  var r:Array=rows[j]
  var y:float=r[0]
  bind(b,a,smoothstep(.453,.513,y))
  if y>.592:bind(a,"chest",.62*smoothstep(.592,.633,y))
  var bare:=job==1 and j<9 or job==2 and j<6
  var cuff:=job==0 and j in [1,2,3] or job==2 and j in [6,7,8] or job==1 and j==9
  var col:=flesh if bare else style if cuff else fabric
  var w:float=r[2]*(.82 if bare else 1.)
  if job==0 and j==4:col=GOLD
  seam(Vector3(s*r[1],y,maxf(0.,.48-y)*.082),w,1.08,col,previous,14,j==0)
  previous=col
 bind(h)
 var at:=Vector3(s*.199,.352,.008)
 var glove:=flesh if job!=2 else HIDE
 var turn:=Basis(Vector3.BACK,.25*s)
 oval(at,Vector3(.026,.041,.033),glove,0.,0.,turn)
 for i in 3:
  var p:=at+Vector3(.009*s,-.034,.02*(i-1))
  oval(p,Vector3(.015,.028-.003*abs(i-1),.0125),glove,0.,0.,Basis(Vector3.BACK,s*-.18))
 oval(at+Vector3(-s*.014,-.012,.028),Vector3(.014,.026,.014),glove,0.,0.,Basis(Vector3.RIGHT,.41))
 if job!=0:
  bind(b)
  hoop(Vector3(.187*s,.396,.006),Vector3.RIGHT*.032,Vector3.BACK*.035,.006,GOLD,.0,.54,16)

func leg(s:float,side:String)->void:
 var thigh:="thigh"+side
 var shin:="shin"+side
 var foot:="foot"+side
 var previous:=pants
 var rows:=[[.051,.079,.035],[.074,.078,.036],[.103,.077,.04],[.123,.076,.039],[.143,.075,.046],[.16,.074,.049],
  [.174,.073,.058],[.205,.071,.066],[.224,.068,.065],[.246,.067,.066],[.288,.066,.075],
  [.331,.064,.074],[.364,.061,.067],[.397,.057,.064],[.422,.052,.052],[.427,.05,.008]]
 for i in rows.size():
  var r:Array=rows[i]
  var y:float=r[0]
  bind(shin,thigh,smoothstep(.184,.269,y))
  if y>.35:bind(thigh,"pelvis",smoothstep(.35,.409,y))
  var skin:=job==1 and i<=6
  var col:=flesh if skin else pants
  if job==2 and i in [3,4]:col=WORK
  var depth:float=r[2]*(.84 if skin else 1.)
  seam(Vector3(s*r[1],y,.009-.014*absf(.23-y)*6.),depth,1.13,col,previous,16,i==0)
  previous=col
 if job==2:
  bind(shin,thigh,.52)
  box(Vector3(s*.07,.223,.079),Vector3(.042,.047,.009),Color("b47c48"),.0,Basis(Vector3.BACK,-s*.13))
 bind(foot)
 var x:=.079*s
 if job==1:
  oval(Vector3(x,.045,.021),Vector3(.05,.044,.076),flesh)
  for i in 3:oval(Vector3(x+.028*(i-1),.025,.076),Vector3(.021,.024,.03),flesh)
  return
 var leather:=HIDE if job==0 else INK
 box(Vector3(x,.017,.023),Vector3(.061,.016,.096),INK)
 oval(Vector3(x,.049,.029),Vector3(.059,.046,.089),leather,0.,0.,Basis.IDENTITY,18)
 oval(Vector3(x,.079,-.008),Vector3(.052,.065,.06),leather)
 if job==2:oval(Vector3(x,.044,.081),Vector3(.055,.034,.042),Color("b76a31"),0.,.62)
 bind(shin)
 for j in 5:
  var w:float=[.045,.054,.06,.061,.04][j]
  ring(Vector3(x,.085+.012*j,-.003),Vector3.RIGHT*w,Vector3.BACK*(w+.004),SEAM if j==3 else leather,16)
  if j:join(16)
 box(Vector3(x,.105,.056),Vector3(.018,.014,.009),GOLD,.61)

func suit(skeleton:Skeleton3D,branch:int,work:int)->ArrayMesh:
 rig=skeleton;job=work
 fabric=CLOTH[job];pants=LEGS[job];flesh=SKIN[branch]
 coat()
 for s in [-1.,1.]:
  var side:=".L" if s>0. else ".R"
  leg(s,side);arm(s,side)
 return bake()
