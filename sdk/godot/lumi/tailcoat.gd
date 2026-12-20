# SPDX-License-Identifier: GPL-3.0-or-later
extends "loom.gd"
## Shared chest, collar and shoulder anchors for the three Lumi trades.
## Front ribbons take their curve and skin weights from the same fitting as
## the tunic; pinning their tips to the pelvis would expose gaps on a turn.
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const SKIN=[Color("562f69"),Color("82aa8f"),Color("7e3749")]
const CLOTH=[Color("215159"),Color("8e402b"),Color("36465b")]
const LEGS=[Color("2d4348"),Color("2a393c"),Color("373f4d")]
const GOLD=Color("e39836")
const HIDE=Color("733924")
const SEAM=Color("c58247")
const INK=Color("35222a")
const CREAM=Color("ffdfa2")
const SCARF=Color("ff9909")
const WORK=Color("768894")
const MINT=Color("8bfded")
const FIT:=[
 [.25,.159,.117],[.304,.155,.115],[.335,.151,.11],[.357,.144,.104],
 [.377,.137,.098],[.397,.127,.092],[.418,.115,.088],[.438,.104,.08],
 [.458,.096,.075],[.481,.096,.078],[.512,.101,.082],[.538,.105,.084],
 [.562,.11,.083],[.584,.115,.079],[.601,.116,.072],[.617,.104,.061],
 [.628,.079,.048],[.636,.035,.033]]
var fabric:Color
var pants:Color
var flesh:Color
var job:int
var cut:int
var mantle:int
var fitting:int
var hardware:Color
var binding:Color
var strap:Color

func trunk(y:float,side:=0.)->void:
 if y>.495:bind("spine","chest",smoothstep(.495,.564,y))
 elif y<.39 and side!=0.:
  var w:=smoothstep(.0,.085,.39-y)*smoothstep(.05,.3,absf(side))
  bind("pelvis","thigh.L" if side>0. else "thigh.R",w)
 else:bind("pelvis","spine",smoothstep(.4,.49,y))

func fit(y:float)->Vector2:
 for j in range(1,FIT.size()):
  var row:Array=FIT[j]
  if row[0]<y:continue
  var prev:Array=FIT[j-1]
  var t:=smoothstep(prev[0],row[0],y)
  return Vector2(lerpf(prev[1],row[1],t),lerpf(prev[2],row[2],t))
 return Vector2(.035,.033)

func fit_point(x:float,y:float,pad:=.0,back:=false)->Vector3:
 var dim:=fit(y)
 var d:=sqrt(maxf(.04,1.-pow(x/dim.x,2.)))
 return Vector3(x,y,(dim.y*d+pad)*(-1. if back else 1.))

func coat()->void:
 pattern=BROCADE if job==1 else TWILL
 var start:=3 if job==2 else 6
 const N:=36
 for j in range(start,FIT.size()):
  var r:Array=FIT[j]
  var y:float=r[0]
  trunk(y)
  for i in N:
   var a:=i*TAU/N
   var width:float=r[1]+.002*cos(a*8.+y*42.)
   var pocket:=1.-.157*pow(absf(sin(a)),7.)
   var occlusion:=1.-.17*(1.-smoothstep(.0,.046,absf(.434-y)))
   var dye:=fabric.darkened(1.-pocket*occlusion)
   vertex(Vector3(width*sin(a),y,r[2]*cos(a)),dye,0.,0.)
  if j>start:join(N)
 if job!=2:panels()
 collar()
 if job==0:navigator()
 elif job==1:sleeveless_wrap()
 else:overall()
 if job!=2:sling()
 belt()

func panels()->void:
 # Split tails let each thigh lift its half. A hidden, dark inner return
 # keeps the coat hem dark and substantial when seen from the bridge below.
 var bottom:float=[.285,.319,.269][cut] if job==0 else [.246,.281,.257][cut]
 var total:=64
 for row in 11:
  var t:float=[.0,.007,.024,.039,.058,.072,.093,.117,.149,.171,.197][row]
  for i in total+1:
   var a:=lerpf(.048,TAU-.048,float(i)/total)
   var x:=sin(a)
   var side:float=signf(x)
   var h:=bottom+(.018*x if job==1 else 0.)
   h+=.014*cos(a*2.)+.006*sin(a*6.) if cut==1 else .0
   var z:=cos(a)
   var split:=smoothstep(.74,1.,z)*(.024 if job==0 else .0)
   var back:=smoothstep(.73,1.,-z)*.044
   var wave:=sin(a*13.+.55)*.006 if job==1 and row in [2,3,4,5] else .0
   var y:=lerpf(h+split+back,.419,minf(1.,t/.197))+wave
   var dim:=fit(y)
   var v:=.002-.01*int(row==0)+.003*sin(a*10.+t*7.)
   var width:=dim.x+v
   var opening:float=.018 if job==0 else .005
   var dx:=side*opening*smoothstep(.61,1.,z)*(1.-smoothstep(.36,.421,y))
   var overlap:float=.0 if job==0 else -.052*smoothstep(.65,1.,z)*maxf(.0,side)
   var p:=Vector3(width*sin(a)+dx+overlap,y,(dim.y+v)*z)
   if job==1:
    p.z+=.011*smoothstep(.62,1.,z)*maxf(.0,side)
    p.x-=.023*smoothstep(.63,1.,z)
   var hem:bool=row==1 if job==0 else row in [2,4]
   var line:=i==0 or i==total
   var color:Color=binding if hem or line else fabric if row else INK
   if job==1:color=color.darkened(.17)
   trunk(y,x)
   vertex(p,color,0.,0.)
  if row:join(total+1,false)
 # Narrow folded bias binding on the front edge.
 if job==1:return
 for s in [-1.,1.]:
  for k in 8:
   var y:=lerpf(bottom+.024,.418,k/7.)
   trunk(y,s*.05)
   var x:float=.007+.018*(1.-smoothstep(.36,.421,y))
   var p:=fit_point(x*s,y,.003)
   ring(p,X*.003,Z*.003,binding,6)
   if k:join(6)

func collar()->void:
 pattern=PLAIN
 for j in 11:
  var y:=.603+.013*j
  var d:float=[.053,.047,.044,.042,.04,.039,.041,.045,.049,.053,.056][j]
  var shade:=flesh.darkened(.143+.281*smoothstep(.673,.709,y))
  bind("chest","neck",smoothstep(.607,.684,y))
  ring(Y*y,X*d,Z*(d+.005),shade,20)
  if j:join(20)
 bind("chest")
 var dye:=SCARF if job==0 else fabric.darkened(.224) if job==1 else binding.darkened(.16)
 var layers:=3 if job==0 else 1
 pattern=TWILL if job!=2 else PLAIN
 for layer in layers:
  var width:float=[.079,.064,.064][job]-.003*layer
  var base:=.618+layer*.014
  for j in 6:
   var y:float=base+[.0,.003,.015,.026,.034,.03][j]
   var radius:float=width+[-.011,.001,.004,.003,.0,-.011][j]
   if job!=0:y=base+(y-base)*1.54
   var tilt:float=[-.193+.128*layer,-.109,.116][job]
   var b:=Basis(Z,tilt)
   var tone:=dye.darkened(.27 if j==0 or j==5 else .0).lightened(.18 if j==4 else 0.)
   ring(Y*y,b.x*radius,Z*(radius-.004)+Y*.003,tone,26,0.,.08 if job==2 else .0)
   if j:join(26)
 if job==2:
  for s in [-1.,1.]:
   oval(Vector3(s*.034,.639,.049),Vector3(.007,.008,.005),SEAM,0.,.57)
   oval(Vector3(s*.034,.639,.054),Vector3.ONE*.0046,CREAM,0.,.68)
 if job==0:oval(Vector3(-.066,.637,-.012),Vector3(.031,.025,.03),SCARF)

func navigator()->void:
 pattern=TWILL
 # The point of the lapel wraps onto the slope of the sleeve.
 for side in [-1.,1.]:
  bind("chest")
  var edge:=PackedVector3Array()
  for j in 9:
   var u:=j/8.
   var outer:=Vector3(.033,.536,.084).bezier_interpolate(
    Vector3(.043,.614,.052),Vector3(.101,.588,.048),Vector3(.115,.597,.05),u)
   var inner:=Vector3(.012,.539,.093).lerp(Vector3(.061,.645,.041),u)
   for i in 7:
    var v:=i/6.
    var p:=inner.lerp(outer,v)
    p.x*=side
    p.z+=.011*sin(v*PI)+.01*sin(u*PI)
    var color:=binding.darkened(.09) if i==6 or j==8 else binding
    vertex(p,color,0.,.0)
   if j:join(7,false,side<0.)
   edge.append(pos[-1])
  pipe(edge,.0023,SEAM,.0,.07,5)
 for k in 3:
  var y:=.465+.035*k
  trunk(y)
  var w:=.038-.002*k
  for side in [-1.,1.]:
   var p:=fit_point(w*side,y,.005)
   oval(p,Vector3(.009,.009,.0054),hardware,0.,.69)
   oval(p+Z*.005,Vector3(.004,.004,.002),INK,0.,.31)
  for sign_y in [-1.,1.]:
   var line:=PackedVector3Array()
   for j in 8:
    var x:=lerpf(-w,w,j/7.)
    line.append(fit_point(x,y+.0021*sign_y,.008))
   pipe(line,.0022,GOLD.lightened(.174) if sign_y>0 else SEAM,.0,.39,6)

func sleeveless_wrap()->void:
 pattern=BROCADE
 for side in [-1.,1.]:
  var seam:=PackedVector3Array()
  for j in 10:
   var t:=j/9.
   var y:=lerpf(.451 if side>0. else .513,.645,t)
   var x:=lerpf(-.069 if side>0. else .007,.047,t)
   trunk(y)
   for i in 6:
    var u:=i/5.
    var p:=fit_point(side*(x+.031*u),y-.023*u,.008+.008*sin(u*PI))
    vertex(p,fabric.darkened(.094 if i else .42),0.,0.)
   if j:join(6,false,side<0.)
   seam.append(pos[-1])
  pipe(seam,.0015,SEAM)
 bind("spine")
 for j in 7:
  var v:=j/6.
  var w:=.112-.012*v+.008*sin(v*PI)
  ring(Vector3.UP*(.437+.037*v),X*w-Y*.006,Z*(w-.018)+Y*.007,
   fabric.darkened(.175+.166*sin(v*PI*4.)),26)
  if j:join(26)

func overall()->void:
 pattern=TWILL
 for s in [-1.,1.]:
  bind("chest")
  var path:=PackedVector3Array()
  for j in 15:
   var t:=j/14.
   var y:=.55+.074*sin(t*PI)-.098*smoothstep(.59,1.,t)
   var z:=.076*cos(t*PI)-.008*smoothstep(.75,1.,t)
   for i in 5:
    var x:float=s*(.067+.013*sin(t*PI)+.006*(i-2))
    var p:=Vector3(x,y,z)
    vertex(p,HIDE if i in [0,4] else SEAM,0.,0.)
   if j:join(5,false,s<0.)
   path.append(pos[-3])
  oval(path[0],Vector3(.008,.009,.006),GOLD,.0,.73)
  for j in 15:
   var y:=.435+j*.0087
   trunk(y)
   var p:=fit_point(s*.013,y,.002)
   ring(p,X*.0014,Z*.0015,SEAM,5)
   if j:join(5)
 box(Vector3(-.059,.519,.072),Vector3(.032,.027,.011),pants,.0,Basis(Y,-.51))
 box(Vector3(-.06,.541,.075),Vector3(.034,.008,.011),WORK,.0,Basis(Y,-.51))
 oval(Vector3(-.053,.541,.088),Vector3.ONE*.0046,GOLD,0.,.57)

func sling()->void:
 pattern=LEATHER
 var shade:=strap
 var track:=[
  Vector3(-.144,.387,0.),Vector3(-.131,.385,.041),Vector3(-.116,.387,.058),Vector3(-.103,.398,.069),Vector3(-.085,.421,.081),
  Vector3(-.062,.442,.093),Vector3(-.041,.465,.091),Vector3(-.02,.488,.094),
  Vector3(.0,.511,.098),Vector3(.019,.533,.103),Vector3(.039,.556,.101),
  Vector3(.056,.577,.099),Vector3(.07,.596,.093),Vector3(.078,.612,.081),
  Vector3(.088,.617,.055),Vector3(.092,.623,.034),Vector3(.092,.625,.0)]
 for back in [false,true]:
  for j in track.size():
   var center:Vector3=track[j]
   trunk(center.y)
   for i in 7:
    var k:=(i-3)*.004
    var p:=center+Vector3(k,-k*(1.-smoothstep(.591,.635,center.y)),0.)
    p.z-=.82*k*center.x*10.
    if j>=14 or j<=2:p.z=center.z
    if j<5:p=p.lerp(center-Y*k*1.41,1.-smoothstep(1.,4.,j))
    if back:p.z*=-.89
    var tone:=shade.darkened(.39) if i in [0,6] else shade
    vertex(p,tone,0.,.0)
   if j:join(7,false,back)
 bind("chest")
 var b:=Basis(Z,-.69)
 var seat:=Vector3(.039,.556,.105)
 if fitting==1:
  oval(seat,Vector3(.018,.019,.006),hardware,.014,.72)
  oval(seat+Z*.004,Vector3(.012,.013,.005),binding,.061,.29)
  oval(seat+Z*.009,Vector3(.006,.006,.002),hardware,.0,.73)
 else:
  box(seat,Vector3(.02,.012,.004),hardware,.69,b)
  box(seat+Z*.004,Vector3(.014,.008,.0024),shade,.0,b)
  if fitting==2:
   box(seat-b.y*.019,Vector3(.017,.003,.003),hardware,.71,b)
   box(seat+b.y*.019,Vector3(.017,.003,.003),hardware,.71,b)

func belt()->void:
 pattern=LEATHER
 bind("pelvis","spine",.24)
 if job==0:return
 var tint:=pants if job==1 else HIDE
 for j in 6:
  var w:float=[.119,.126,.127,.122,.118,.114][j]
  var y:float=[.402,.404,.407,.432,.436,.439][j]
  ring(Y*y,X*w,Z*(w-.028),SEAM if j==1 or j==4 else tint,32)
  if j:join(32)
 for s in [-1.,1.]:
  var b:=Basis(Y,.56*s)
  box(Vector3(s*.063,.42,.08),Vector3(.008,.022,.007),SEAM,.0,b)
 box(Vector3(0,.42,.102),Vector3(.028,.02,.006),hardware,.76)
 box(Vector3(0,.42,.108),Vector3(.021,.014,.004),INK)
 box(Vector3(.01,.42,.113),Vector3(.014,.002,.002),hardware,.61)
