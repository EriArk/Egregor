# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Hip tools sit on two common belt mounts. The tool in a Lumi's hands
## always follows their current job, independently of their travel kit.
const Loom=preload("loom.gd")
const GOLD=Color("df923d")
const LEATHER=Color("6b3422")
const LINEN=Color("ffdeaa")
const SEAM=Color("ce8a52")
const DARK=Color("482526")
const UP=Vector3.UP
var g:Loom

func attach(garment:Loom,work:int,kit:int)->void:
 g=garment
 g.bind("pelvis","spine",.1)
 var left:float=-1.066
 var right:float=1.04
 if kit==1:
  pouch(left,work==1,false)
  pouch(right,false,false)
 elif kit==2:
  flasks(-.582)
  rope(right)
 elif work==0:
  pouch(-1.159,false,true)
 elif work==1:
  flasks(-.582)
  pouch(right,true,false)
 else:
  pouch(left,false,false)
  spanner()
  rope(right)

func pouch(angle:float,ivory:bool,charts:bool)->void:
 var b:=Basis(UP,angle)
 var wide:=.057 if charts else .041
 var high:=.061 if charts else .043
 var reach:=.16 if charts else .14
 var p:=b.z*reach+UP*(.353 if charts else .383)
 var flap:=Color("f4c68a") if ivory else LEATHER
 var side:=Color("af6532") if ivory else DARK
 g.pattern=Loom.LEATHER
 g.box(p,Vector3(wide,high,.026),side,.0,b)
 g.box(p+b.z*.014,Vector3(wide*.976,high*.949,.02),flap.darkened(.12),.0,b)
 var seam:=PackedVector3Array()
 for j in 8:
  var t:=j/7.
  var dy:=lerpf(-.008,high+.008,t)
  var z:=.041-.051*smoothstep(.65,1.,t)
  for i in 12:
   var u:=(i/11.)*2.-1.
   var q:=p+b.x*wide*u+UP*(dy+.019*u*u*(1.-t))+b.z*(z-.007*u*u)
   g.vertex(q,flap,0.,0.)
   if j==0:seam.append(q)
  if j:g.join(12,false)
 g.pipe(seam,.0015,SEAM,0.,0.,5)
 var lock:=p+b.z*.042+UP*.009
 g.oval(lock,Vector3(.011,.011,.005),GOLD,.037,.67,b)
 g.oval(lock+b.z*.005,Vector3(.007,.007,.003),LINEN if charts else DARK,.043,.29,b,8)
 if ivory:
  var crest:=PackedVector3Array()
  for i in 17:
   var t:=i/16.
   crest.append(p+b.x*.067*(t-.5)+b.z*.035+UP*(-.024+.005*sin(9.*t)))
  g.pipe(crest,.003,Color("2f817d"),0.,0.,5)
 if charts:
  g.pattern=Loom.PLAIN
  for i in 2:
   var end:=p+b.x*(i-.5)*.059+UP*(.106+.018*i)
   g.pipe([end-UP*.073-b.x*.011,end],.017,LINEN,0.,0.,12)
   g.oval(end,Vector3(.016,.002,.016),DARK,0.,0.,b,10)
   g.hoop(end,b.x*.016,b.z*.016,.0019,SEAM,0.,0.,12)
  var p1:=p+UP*.077-b.x*.041
  g.hoop(p1,b.x*.019,UP*.019,.0035,GOLD,.0,.71,15)
  g.pipe([p1-UP*.022,p1+UP*.039],.008,LEATHER,0.,0.,6)

func flasks(angle:float)->void:
 var b:=Basis(UP,angle)
 var mount:=b.z*.14+UP*.421
 for i in 2:
  var neck:=mount+b.x*(i-.5)*.058+Vector3(0.,-.044-.018*i,.018)
  var p:=neck-UP*.038
  var liquid:=Color("4eb8aa") if i else Color("f78c2e")
  var d:=.023+.004*i
  g.pattern=Loom.GLASS
  for j in 13:
   var y:float=[-1.17,-1.14,-1.09,-.984,-.82,-.54,-.39,-.358,-.29,.06,.58,.86,1.11][j]
   var width:=d*sqrt(1.-pow(y/1.171,2.))
   var tone:=liquid.darkened(.43) if j>7 else liquid.lightened(.48 if j==7 else .045)
   g.ring(p+UP*d*y,b.x*width,b.z*width,tone,14,.082 if j>7 else .186,.26)
   if j:g.join(14)
  g.pattern=Loom.PLAIN
  g.oval(p+UP*.005-b.x*.007+b.z*d*.935,Vector3(.003,.005,.002),LINEN,.51,.12,b,8)
  g.oval(neck,Vector3(.012,.024,.012),DARK,.0,.36,b,10)
  g.oval(neck,Vector3(.016,.009,.016),GOLD,.0,.69,b,10)
  g.hoop(neck+UP*.024,b.x*.012,UP*.012,.0027,GOLD,.0,.69,12)
  g.box(neck+UP*.045,Vector3(.008,.019,.006),LEATHER,.0,b)

func rope(angle:float)->void:
 var b:=Basis(UP,angle)
 var p:=b.z*.158+UP*.368
 g.pattern=Loom.ROPE
 for i in 3:
  var offset:=b.z*.004*i
  var w:=.029+.005*i
  g.hoop(p+offset,b.x*w+UP*.004,UP*(w+.017)-b.x*.011,.0047,Color("df8f44").darkened(i*.035),0.,0.,19)
 g.box(p+UP*.055,Vector3(.012,.024,.019),LEATHER,0.,b)
 g.oval(p+UP*.061+b.z*.018,Vector3.ONE*.005,GOLD,.0,.64,b,8)

func spanner()->void:
 var b:=Basis(UP,-.503)
 var end:=b.z*.129+UP*.348
 g.pattern=Loom.PLAIN
 g.box(end+UP*.035,Vector3(.007,.028,.004),GOLD,.71,b)
 var line:=PackedVector3Array()
 for i in 11:
  var a:=lerpf(-2.27,2.27,i/10.)
  line.append(end+b.x*.015*sin(a)+UP*.015*cos(a))
 g.pipe(line,.005,GOLD,.0,.71,7)
 g.hoop(end+UP*.068,b.x*.011,UP*.011,.0038,GOLD,.0,.64,11)
