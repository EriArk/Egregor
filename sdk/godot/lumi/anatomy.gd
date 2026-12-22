# SPDX-License-Identifier: GPL-3.0-or-later
extends "loom.gd"
## Living ornament shapes in skull-local metres. Luminous edges carry the
## same pulse as the face. Ranges keep a raised veil clear of the eyes.
const SHELL=Color("ffdaa4")
const AMBER=Color("ff9c2e")
const PEARL=Color("ffefc6")
const MINT=Color("76f5eb")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK

func orbit()->void:
 hoop(Vector3.ZERO,X*.253,Z*.215,.00134,MINT,2.33,0.,80)

func pearl()->void:
 oval(Vector3.ZERO,Vector3.ONE*.0127,PEARL,2.35,.18,Basis.IDENTITY,16)
 hoop(Vector3.ZERO,X*.011,Z*.011,.0023,AMBER,.69,.41,16)

func astra(style:int)->void:
 pattern=CREST
 # A shorter secondary lobe sits behind the main crest.
 var x:float=[.059,.046,.079][style]
 curve(Vector3(.033,.02,-.068),Vector3(x,.11,-.115),
  Vector3(x*.91,.144,-.15),Vector3(x*.67,.103,-.2),
  Vector4(.04,.049,.032,.0006),X,1.12,Color("493773"),Color("967ace"),0.,0.,15,18)

func ears(style:int)->void:
 pattern=CREST
 for s in [-1.,1.]:
  var blade:float=[.212,.183,.203][style]
  var tip_y:float=[.012,.069,-.01][style]
  curve(Vector3(s*.057,-.013,-.041),Vector3(s*.124,-.017,-.035),
   Vector3(s*.178,-.056,-.069),Vector3(s*blade,tip_y,-.088),
   Vector4(.059,.077,.033,.0004),Y,1.28,Color("382451"),Color("9f93ef"),0.,0.,13,14)
  var count:int=2 if style==2 else 1
  for k in count:
   var edge:=Vector3(s*(.2+.016*k),-.061-.045*k,-.157)
   if style==1:edge+=Vector3(-.049*s,-.065,-.047)
   curve(Vector3(s*.053,-.031,-.064),Vector3(s*.108,-.089,-.086),
    Vector3(s*.14,-.111-.031*k,-.123),edge,Vector4(.042,.044,.021,.0006),
    Y,1.64,Color("372151"),Color("806ccd"),0.,0.,11,12)

static func rib(s:float,t:float,k:float,lobes:int)->Vector3:
 var a:=lerpf(-1.091,.938,k)
 var web:=pow(absf(sin(k*PI*lobes)),.57)
 var r:=(.153+.029*a*a-.019*web)*t
 var sweep:=.017*t
 return Vector3(s*(cos(a)*r+sweep),sin(a)*r*.84-.019*t+.039*t*t,
  -.041*t+.013*web*t*t+.021*sin(t*PI)+.024*k*t)

func fan(style:int,s:float)->void:
 pattern=MEMBRANE
 var lobes:int=[6,5,8][style]
 var steps:=lobes*9
 var sea:=Color("247d83")
 var edge:=Color("ffa779")
 var mid:=Color("8bc5b0")
 var base:=Color("206069")
 for row in 11:
  var t:=maxf(.002,row/10.)
  for i in steps+1:
   var k:=float(i)/steps
   var hue:=base.lerp(sea,smoothstep(.02,.43,t)).lerp(mid,smoothstep(.24,.73,t))
   hue=hue.lerp(edge,smoothstep(.63,1.03,t+absf(k-.5)*.165))
   hue=hue.lightened(.116*pow(absf(cos(k*lobes*PI)),6.))
   vertex(rib(s,t,k,lobes),hue,.026+.10*t*t,.04)
  if row:join(steps+1,false,s>0.)
 for j in lobes+1:
  var path:=PackedVector3Array()
  for i in 11:path.append(rib(s,float(i)/10.,float(j)/lobes,lobes)+Z*.0006)
  pipe(path,.00165 if j==0 or j==lobes else .00107,SHELL,.38,0.,5)
 var hem:=PackedVector3Array()
 for i in steps+1:hem.append(rib(s,1.,float(i)/steps,lobes))
 pipe(hem,.00143,Color("ffb17f"),.53,0.,5)
 oval(Vector3(s*.005,0,.006),Vector3(.012,.031,.011),Color("66b8ab"),.027)

static func petal(a:float,t:float,lobes:int)->Vector3:
 var ripple:=cos(a*lobes+.17)
 var r:=(.256+.014*ripple*t)*t
 var height:=.164-.169*t*t+.029*ripple*t*t+.101*cos(a)*t
 # High vaulted mantle and a shallow fluted star are different canopies.
 # Keep the central supports clear of both the scalp and the feeler roots.
 if lobes==7:
  r*=.946
  height+=.083*(1.-t*t)-.017*t*t*(1.-cos(a))
 elif lobes==10:
  r+=.031*ripple*t*t*t
  height+=.03*t*t*sin(a*3.)+.039*sin(PI*t)
 return Vector3(r*sin(a),height,r*cos(a)*.902-.024)

func bell(style:int)->void:
 var lobes:int=[8,7,10][style]
 var segments:=lobes*15
 var top:=Color("942234")
 var border:=Color("d44744")
 var vein:=Color("f8864e")
 var shadow:=Color("a43129")
 var gold:=Color("ffb245")
 pattern=CREST
 # A rolled lip joins the red mantle and the warm, slightly recessed gills.
 for row in 20:
  var t:=maxf(.001,row/12.)
  var below:=row>=13
  if below:t=1.-(row-12)*.094
  for j in segments:
   var a:=TAU*j/segments
   var ripple:=cos(a*lobes+.17)
   var p:=petal(a,t,lobes)
   var tone:=top.lerp(border,.18*t+.30*ripple*t+.25*t*t)
   var energy:=t*t*.076
   if below:
    var k:=1.-t
    var gill:=.5+.5*cos(a*lobes*2.-.48)
    p.y-=.002+.064*sqrt(k)+.024*k+gill*k*.039
    tone=shadow.lerp(vein,.61*k+.28*gill)
    energy=.194+.52*k
   vertex(p,tone,energy,.025)
  if row:join(segments,true,true)
 var hem:=PackedVector3Array()
 for i in segments:hem.append(petal(TAU*i/segments,1.,lobes))
 pipe(hem,.0026,Color("f5744c"),.36,0.,6,true)
 for i in lobes:
  var a:=TAU*i/lobes+.24/lobes
  var line:=PackedVector3Array()
  for j in 11:line.append(petal(a,lerpf(.154,.99,j/10.),lobes)+Y*.0007)
  pipe(line,.0013,Color("e45353"),.06,0.,5)
 pattern=PLAIN
 oval(Vector3(0,.05,-.039),Vector3(.129,.044,.111),Color("eb672b"),.42)
 for i in lobes:
  if style==2 and i%2:continue
  var a:=TAU*i/lobes-.17
  var t:=.492+.056*sin(a*2.)
  var foot:=petal(a,t,lobes)
  var outward:=(Vector3(sin(a)*.61,1.,cos(a)*.61-.19)).normalized()
  var b:=Basis(Quaternion(Y,outward))
  var w:=.024+.003*cos(a*3.)
  oval(foot,Vector3(w*1.18,.018,w*1.16),Color("a93625"),.016,.34,b)
  hoop(foot+outward*.01,b.x*w,b.z*w,.0036,Color("df7431"),.17,.44,14)
  oval(foot+outward*.011,Vector3.ONE*w*.91,gold,1.16,.08,b,16)
  oval(foot+outward*w*.94+b.z*w*.52-b.x*.006,Vector3.ONE*.005,PEARL,.94,.0,b,8)

func feeler(style:int,s:float)->void:
 pattern=CREST
 var line:=PackedVector3Array()
 var length:float=[.221,.18,.229][style]
 var curl:float=[3.63,2.76,4.66][style]
 for i in 21:
  var t:=i/20.
  line.append(Vector3(s*(.032*sin(curl*t)-.012*t),-length*t,.028*sin(2.*t)))
 pipe(line,.0036,Color("ff993d"),.6,0.,7)
 var end:=line[-1]
 if style==2:
  oval(line[16],Vector3.ONE*.010,AMBER,1.13)
 oval(end+Y*.013,Vector3(.012,.022,.012),Color("ec822d"),.54)
 oval(end,Vector3.ONE*.022,Color("ffd573"),1.57,.08,Basis.IDENTITY,18)
 oval(end+Vector3(-.008,.01,.014),Vector3.ONE*.006,PEARL,2.17,.22,Basis.IDENTITY,8)
