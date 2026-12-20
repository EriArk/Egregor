# SPDX-License-Identifier: GPL-3.0-or-later
# Fitted saloon of Reed 03. Exterior and passengers see the same geometry.
extends RefCounted
const Workshop:=preload("atelier.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const I:=Basis.IDENTITY
const HALF:=PI*.5
var m:Workshop

func build(atelier:Workshop,parent:Node3D)->void:
 m=atelier
 deck()
 trim()
 drapes()
 lighting(parent)
 # Two observation pairs forward. A smaller pair sits facing back to the
 # open landing. The rear lounge wraps around an unobstructed central aisle.
 for k in [-1.,1.]:
  pair(Vector3(k*1.36,0.,-3.672),-k*.133,1.926)
  pair(Vector3(k*1.404,0.,-7.328),PI+k*.047,1.848)
 # Two retractable seats on the closed side bay.
 pair(Vector3(2.123,-.035,-5.651),-HALF,1.751)
 bench()
 welcome_tray()
 m.finish(parent,"Saloon")

func deck()->void:
 # Tapering planks are trimmed to the returning wall of the stern.
 var pitch:=.287
 for i in 17:
  var x:float=(i-8)*pitch
  var end:=9.844+1.94*sqrt(1.-pow((absf(x)+.143)/2.54,2.))
  var len_w:=end-2.385
  var shade:=.81+.057*(5*i%6)
  m.box(Vector3(x,.289,-2.385-len_w*.5),Vector3(pitch-.004,.025,len_w),"wood",.008,.005,I,2,shade)
  m.box(Vector3(x-.092,.303,-2.388-len_w*.5),Vector3(.003,.002,len_w-.04),"chestnut")
  for start in [4.844,8.512]:
   m.box(Vector3(x,.303,-start+(i%3-1)*.647),Vector3(pitch-.01,.004,.005),"cocoa")
 for k in [-1.,1.]:
  m.box(Vector3(k*2.494,.289,-6.22),Vector3(.126,.024,7.661),"elder",.011,.006)
  m.box(Vector3(k*2.425,.306,-6.219),Vector3(.014,.008,7.667),"brass")
  m.box(Vector3(k*.357,.305,-6.575),Vector3(.021,.007,7.25),"brass")
 # A recessed woven entrance mat with brass shoe strips.
 m.local(Vector3(-1.764,.31,-5.65),Basis(X,-HALF))
 m.box(Vector3.ZERO,Vector3(1.707,2.115,.016),"umber",.081,.007)
 m.box(Vector3(0.,0.,.01),Vector3(1.621,2.041,.016),"border",.068,.006)
 m.rim(Vector3(0.,0.,.016),Vector2(1.646,2.066),.072,.012,"brass")
 for i in 13:
  m.box(Vector3(.121*(i-6),.0,.021),Vector3(.028,1.973,.008),"bronzite")
 m.pop()
 # Curved cockpit counter meeting the inner side of the impact shell.
 m.box(Vector3(0.,.849,-2.551),Vector3(5.101,1.091,.351),"chestnut",.144,.072)
 m.box(Vector3(0.,1.357,-2.621),Vector3(5.057,.159,.364),"elder",.074,.043)
 m.box(Vector3(0.,1.396,-2.807),Vector3(4.96,.027,.022),"lightgold",.011,.007)
 var top:=PackedVector3Array()
 for i in 49:
  var a:=PI*(float(i)/48.-.5)
  top.append(Vector3(2.52*sin(a),1.419,-2.443+1.94*cos(a)))
 m.disk(top,"wood",Y)
 m.tube(top,.018,"brass")
 for k in [-1.,1.]:
  var x:float=k*1.278
  m.rim(Vector3(x,.871,-2.733),Vector2(2.105,.728),.114,.019,"elder")
  m.box(Vector3(x,.871,-2.739),Vector3(2.021,.637,.018),"wood",.078,.007)
  for j in [-1.,1.]:
   m.rivet(Vector3(x+.847*j,.899,-2.752),-Z,"brass",.017)
 wayfinder()

func trim()->void:
 # Curved interior roof ribs, brass rails and four resin strap handles.
 m.box(Vector3(0.,2.968,-6.207),Vector3(4.99,.065,7.518),"age",.024,.018)
 m.box(Vector3(.0,2.904,-6.19),Vector3(2.059,.109,7.561),"butter",.051,.036)
 m.box(Vector3(.0,2.889,-6.19),Vector3(1.924,.088,7.568),"pearl",.039,.024)
 for d in [2.474,4.382,6.809,9.91]:
  var points:=PackedVector3Array()
  for i in 21:
   var a:=PI*i/20.
   points.append(Vector3(2.511*cos(a),2.479+sin(a)*.399,-d))
  m.tube(points,.073,"elder",false,9)
  for k in [-1.,1.]:
   var x:float=k*.856
   m.rod(Vector3(x,2.564,-d),Vector3(x,2.935,-d),.025,"brass")
   m.rod(Vector3(x,2.586,-d-.075),Vector3(x,2.586,-d+.075),.041,"rim")
 for k in [-1.,1.]:
  m.rod(Vector3(k*.856,2.586,-2.22),Vector3(k*.856,2.586,-10.133),.023,"brass")
  for d in [3.036,3.775,5.192,6.043,7.66,8.84]:
   m.local(Vector3(k*.856,2.584,-d),Basis(Y,HALF))
   m.rod(Vector3(-.045,.0,.0),Vector3(.045,.0,.0),.031,"bronzite")
   m.box(Vector3(.0,-.115,.0),Vector3(.052,.221,.016),"leather",.015,.005)
   m.rivet(Vector3(.0,-.164,.009),Z,"brass",.009)
   m.rim(Vector3(.0,-.269,.0),Vector2(.174,.128),.056,.013,"age",I,3,6)
   m.pop()
  # A high parcel shelf with a walnut lip, supported by curved knees.
  m.box(Vector3(k*2.248,2.268,-8.42),Vector3(.52,.063,2.915),"elder",.029,.014)
  m.box(Vector3(k*1.996,2.307,-8.43),Vector3(.053,.112,2.922),"chestnut",.026,.019)
  m.rod(Vector3(k*1.984,2.403,-6.979),Vector3(k*1.984,2.403,-9.899),.017,"brass")
  for d in [7.029,8.427,9.772]:
   m.rod(Vector3(k*1.984,2.25,-d),Vector3(k*1.984,2.883,-d),.018,"brass")
   m.rod(Vector3(k*2.414,2.235,-d),Vector3(k*2.414,2.88,-d),.028,"rim")
   m.rod(Vector3(k*2.426,2.179,-d),Vector3(k*2.126,2.25,-d),.021,"brass")
 luggage(Vector3(2.279,2.299,-8.536),HALF,"cocoa")
 luggage(Vector3(-2.223,2.299,-7.699),-HALF,"sea")

func luggage(pos:Vector3,angle:float,tone:String)->void:
 m.local(pos,Basis(Y,angle))
 m.box(Vector3(0,.159,.0),Vector3(.843,.31,.377),tone,.071,.044)
 m.box(Vector3(0,.239,.0),Vector3(.854,.028,.388),"rim",.013,.008)
 for s in [-1.,1.]:
  m.box(Vector3(s*.237,.16,.0),Vector3(.062,.319,.393),"leather",.023,.014)
  m.box(Vector3(s*.237,.214,.0),Vector3(.079,.081,.405),"brass",.014,.009)
 m.pop()

func lighting(parent:Node3D)->void:
 for d in [2.865,5.657,8.728]:
  m.local(Vector3(.0,2.802,-d),Basis(X,HALF))
  m.box(Vector3(.0,.0,.0),Vector3(1.563,.412,.105),"rim",.202,.046,I,6)
  m.box(Vector3(.0,.0,.06),Vector3(1.447,.326,.082),"brass",.159,.034,I,6)
  m.box(Vector3(.0,.0,.108),Vector3(1.253,.246,.102),"lit",.121,.049,I,6)
  for s in [-1.,1.]:
   m.box(Vector3(s*.453,.0,.132),Vector3(.016,.261,.096),"brass",.008,.005)
  m.pop()
  # A warm practical in each bay, kept inside the enclosure.
  var light:=OmniLight3D.new()
  light.position=Vector3(.0,2.49,-d)
  light.omni_range=3.212
  light.light_energy=1.255
  light.omni_attenuation=1.07
  light.light_color=Color("ffb75a")
  light.light_specular=.21
  parent.add_child(light)
 # Twin smaller lamps above the front corners visible through the canopy.
 for k in [-1.,1.]:
  # Two brass ceiling standoffs for each light, hidden by the brow.
  for n in [-1.,1.]:
   var x:float=k*1.017+n*.216
   m.rod(Vector3(x,2.552,-2.751),Vector3(x,2.924,-2.751),.026,"rim",8)
   m.rod(Vector3(x,2.894,-2.751),Vector3(x,2.951,-2.751),.063,"brass",9)
  m.local(Vector3(k*1.017,2.525,-2.751),Basis(X,HALF))
  m.box(Vector3(.0,.0,.0),Vector3(.721,.232,.094),"rim",.095,.034)
  m.box(Vector3(.0,.0,.054),Vector3(.571,.153,.084),"lit",.067,.038)
  m.box(Vector3(.0,.0,.077),Vector3(.476,.087,.069),"number",.044,.032)
  m.pop()

func pair(p:Vector3,angle:float,width:float)->void:
 m.local(p,Basis(Y,angle))
 m.box(Vector3(.0,.704,.318),Vector3(width,.179,.846),"chestnut",.073,.039)
 m.box(Vector3(.0,.743,.329),Vector3(width+.018,.071,.831),"rim",.031,.021)
 for k in [-1.,1.]:
  var x:float=k*(width*.5-.215)
  m.box(Vector3(x,.49,.28),Vector3(.142,.375,.357),"border",.068,.029)
  m.box(Vector3(x,.321,.28),Vector3(.201,.048,.42),"bronzite",.021,.011)
  m.box(Vector3(x,.424,.29),Vector3(.151,.039,.384),"brass",.019,.013)
  m.box(Vector3(k*(width*.5-.028),.898,.277),Vector3(.073,.332,.402),"bronzite",.032,.017)
  m.box(Vector3(k*(width*.5-.028),1.051,.291),Vector3(.098,.085,.567),"elder",.039,.034)
  chair(k*width*.235,width*.453,p.z> -8. and absf(p.x)<2.)
 m.pop()

func chair(x:float,w:float,aisle:bool)->void:
 m.local(Vector3(x,.886,.0))
 # Rounded seat and individually curved seat back, piped and tufted.
 m.box(Vector3(0.,-.039,.34),Vector3(w,.19,.771),"leather",.091,.071)
 m.box(Vector3(0.,.012,.34),Vector3(w-.031,.148,.716),"butter",.069,.057)
 m.box(Vector3(.0,-.029,.729),Vector3(w-.121,.015,.012),"tan",.007)
 m.local(Vector3(.0,.038,.079),Basis(X,-.132))
 m.box(Vector3(0.,.379,-.023),Vector3(w,.979,.19),"cocoa",.154,.078,I,4)
 m.box(Vector3(0.,.404,.046),Vector3(w-.014,.966,.203),"leather",.154,.094,I,4)
 m.rim(Vector3(.0,.401,.076),Vector2(w-.036,.926),.143,.012,"tan",I,4,6)
 m.box(Vector3(.0,.49,.114),Vector3(w-.118,.679,.143),"butter",.103,.066,I,4)
 for k in [-1.,1.]:
  m.rod(Vector3(k*w*.152,.202,.185),Vector3(k*w*.152,.769,.185),.0059,"leather",6)
  m.rivet(Vector3(k*w*.15,.477,.187),Z,"leather",.014)
 if aisle:
  seatback(w,x<.0)
 else:
  m.box(Vector3(0.,.622,-.116),Vector3(w-.187,.053,.048),"rim",.024,.018)
 m.pop()
 m.pop()

func bench()->void:
 # Sofa at the stern faces the entry. The low reading table preserves the
 # sightline through the saloon on a moving shot from the quay.
 for k in [-1.,1.]:
  pair(Vector3(k*1.124,.0,-10.735),k*.389,1.914)
 m.box(Vector3(.0,.704,-9.685),Vector3(.183,.829,.257),"border",.074,.043)
 m.box(Vector3(.0,.336,-9.685),Vector3(.523,.065,.422),"rim",.032,.023)
 m.local(Vector3(.0,1.103,-9.685),Basis(X,-HALF))
 m.box(Vector3(.0,.0,.0),Vector3(1.842,.68,.082),"wood",.239,.038,I,6)
 m.rim(Vector3(.0,.0,.031),Vector2(1.78,.604),.225,.012,"brass")
 m.box(Vector3(0.,.0,.039),Vector3(1.692,.536,.024),"elder",.19,.011,I,5)
 m.pop()


# Pleated sunshades on the far windows have stitched bands and a warm
# linen valance. The wave runs through the geometry even at grazing angles.
func drapes()->void:
 m.local(Vector3(2.407,.0,-5.65),Basis(Y,-HALF))
 blind(-3.294,1.924,1.729,"twill")
 blind(-1.731,1.136,1.261,"awning")
 blind(1.717,1.123,1.253,"twill")
 blind(2.698,.687,1.322,"awning")
 for j in [-1.,1.]:
  # Small pull blinds in the opposite door are left partly open.
  blind(j*.553,.922,1.981,"twill")
 m.pop()
 # Capped side pillars behind the shelf and tieback cords in the lounge.
 for k in [-1.,1.]:
  for d in [3.28,7.93,9.792]:
   m.box(Vector3(k*2.421,1.846,-d),Vector3(.125,1.885,.139),"wood",.045,.023)
   m.box(Vector3(k*2.368,1.881,-d),Vector3(.046,1.804,.046),"brass",.018,.009)

func blind(x:float,w:float,y0:float,tone:String)->void:
 var fabric:=[]
 var ties:=[]
 var n:=ceili(w*5.)
 var count:=n*8
 for j in 9:
  var t:=float(j)/8.
  var row:=PackedVector3Array()
  for i in count+1:
   var u:=float(i)/count
   var wave:=TAU*(i*.125+.041*t+u*.113)
   var x1:=x+(u-.5)*w
   var y:=lerpf(y0,2.633,t)+.013*sin(wave)*(1.-t)
   var z:float=.029*sin(wave)-.028+t*.018
   row.append(Vector3(x1,y,z))
  fabric.append(row)
  if j<2:ties.append(row)
 m.grid(fabric,tone)
 m.grid(fabric,tone,-1.)
 m.tube(ties[0],.012,"butter")
 m.tube(ties[1],.006,"tan")
 m.rod(Vector3(x-w*.51,2.641,-.015),Vector3(x+w*.51,2.641,-.015),.022,"rim")


# The rear face has a separate grab rail, a hide pocket with a piped edge
# and two riveted mounting tabs. Only aisle seats receive printed cards.
func seatback(w:float,has_card:bool)->void:
 m.local(Vector3.ZERO,Basis(Y,PI))
 var handgrip:=PackedVector3Array()
 for k in [1.,-1.]:
  var x:float=w*.317*k
  var start:=Vector3(x,.669,.148)
  m.box(start,Vector3(.074,.119,.077),"bronzite",.034,.017,I,2)
  for j in [-1.,1.]:
   m.rivet(Vector3(x,.669+.039*j,.188),Z,"brass",.009)
  for i in 5:
   var t:float=float(i if k>0. else 4-i)/4.*HALF
   handgrip.append(Vector3(x-.075*k*(1.-cos(t)),.669,.166+.081*sin(t)))
 m.tube(handgrip,.021,"brass",false,8)
 m.rod(Vector3(-w*.231,.669,.247),Vector3(w*.231,.669,.247),.024,"rim",9)
 m.rod(Vector3(-w*.196,.669,.247),Vector3(w*.196,.669,.247),.026,"elder",9)
 for k in [-1.,1.]:
  m.rod(Vector3(k*w*.211,.669,.247),Vector3(k*w*.198,.669,.247),.027,"lightgold",8)
 # Pocket ballooned outward toward the centre. The card's lower third
 # disappears into the opening, leaving a visible fold and transit crest.
 var rows:=[]
 var seams:=PackedVector3Array()
 for j in 7:
  var v:=j/6.
  var row:=PackedVector3Array()
  for i in 11:
   var t:float=(i-5.)/5.
   var x:=w*.386*t
   var y:=.061+.366*v-.018*(1.-t*t)*v
   var z:=.12+(.014+.074*v)*pow(1.-t*t,.75)+.006*sin(v*PI)
   row.append(Vector3(x,y,z))
  rows.append(row)
  if j==6:seams=row
 m.grid(rows,"chestnut")
 var fold:PackedVector3Array=rows[0].duplicate()
 for i in fold.size():fold[i].z=.116
 m.grid([fold,rows[0]],"leather")
 m.tube(rows[6],.013,"leather",false,7)
 m.tube(rows[0],.009,"butter",false,6)
 var stitch:=PackedVector3Array()
 for p in seams:stitch.append(p+Vector3(0.,-.026,.003))
 m.tube(stitch,.003,"tan",false,5)
 for k in [-1.,1.]:
  m.rivet(Vector3(k*w*.366,.423,.141),Z,"brass",.016)
  m.rod(Vector3(k*w*.385,.063,.121),Vector3(k*w*.385,.424,.121),.007,"butter",6)
 if has_card:
  m.local(Vector3(-.028,.417,.149),Basis(Z,.096)*Basis(X,.257))
  itinerary_card()
  m.pop()
 m.pop()

func itinerary_card()->void:
 m.box(Vector3.ZERO,Vector3(.348,.243,.011),"pearl",.012,.004,I,2)
 m.box(Vector3(0.,.067,.007),Vector3(.312,.072,.003),"depth",.009)
 for k in 5:
  m.rod(Vector3(.058*(k-2),.068,.009),Vector3(.058*(k-2),.068,.014),.010,"tan" if k==2 else "pearl",9)
 m.box(Vector3(.0,.069,.01),Vector3(.223,.005,.004),"age")
 for k in 4:
  m.box(Vector3(.0,.004-.018*k,.008),Vector3(.278-.017*(k%2),.006,.003),"toffee")

# Signature oat dial. A few raised brass hands over an enamel clock face
# are readable through glass without a font or a custom texture.
func dial(r:float)->void:
 for item in [[.0,.029,r,"rim"],[.027,.051,.945*r,"brass"],[.049,.059,.878*r,"pearl"]]:
  m.rod(Z*item[0],Z*item[1],item[2],item[3],32)
 for i in 12:
  var a:float=i*TAU/12.
  var pointer:=Vector3(sin(a),cos(a),.0)
  m.rod(pointer*r*(.575 if i%3==0 else .652)+Z*.062,pointer*r*.743+Z*.062,r*.026,"smoke",6)
 for hand in [[.986,.481],[-1.274,.653]]:
  var ray:Vector3=Vector3(sin(hand[0]),cos(hand[0]),.0)*r*hand[1]
  m.rod(Z*.067-ray*.184,Z*.067+ray,r*.049,"bronzite",6,.024*r)
 m.rod(Z*.067,Z*.078,.091*r,"brass",10)

func wayfinder()->void:
 # A curved route set into dark matte glass, with the ferry symbol already
 # resting at the third station. Bronze keys flank the plate.
 m.local(Vector3(.0,1.432,-2.535),Basis(X,-1.966)*Basis(Z,PI))
 m.box(Vector3(.0,.0,-.066),Vector3(1.467,.571,.212),"elder",.126,.058,I,6)
 m.box(Vector3(.0,.0,.021),Vector3(1.391,.557,.069),"bronzite",.122,.028,I,6)
 m.box(Vector3(.0,.0,.061),Vector3(1.286,.486,.056),"rim",.113,.025,I,6)
 m.box(Vector3(.0,.0,.091),Vector3(1.245,.436,.041),"keel",.107,.02,I,6)
 m.box(Vector3(-.127,.0,.11),Vector3(.926,.349,.021),"depth",.086,.009,I,5)
 m.rim(Vector3(-.127,.0,.122),Vector2(.922,.348),.082,.006,"brass")
 var route:=PackedVector3Array()
 for i in 33:
  var t:=float(i)/32.
  route.append(Vector3(-.532+.821*t,.036*sin(9.425*t)+.073*(t-.44),.131))
 m.tube(route,.0056,"age",false,7)
 for k in 5:
  var at:=route[8*k]
  var current:=k==2
  m.rod(at-Z*.005,at+Z*.008,.033 if current else .025,"brass",16)
  m.rod(at+Z*.007,at+Z*.013,.024 if current else .016,"cool" if current else "pearl",16)
  if current:
   var crest:=PackedVector3Array([at+Vector3(-.024,.071,.002),at+Vector3(.0,.044,.002),at+Vector3(.024,.071,.002)])
   m.tube(crest,.006,"warm",false,6)
   m.rod(at+Vector3(0.,.062,.001),at+Vector3(0.,.091,.001),.006,"brass",6)
 m.local(Vector3(.469,.0,.113))
 dial(.113)
 m.pop()
 for k in [-1.,1.]:
  for side in [-1.,1.]:
   m.rivet(Vector3(side*.631,k*.19,.087),Z,"brass",.009)
 m.pop()


# Local orchard fruit in the observation nook. The rolled lip and narrow
# foot keep the tray seated in the recessed patch of the table.
func welcome_tray()->void:
 m.local(Vector3(-.176,1.154,-9.685),Basis(Y,-.083))
 var bowl:=[]
 for ring in [[.149,.089,.001],[.161,.096,.008],[.168,.101,.018],[.238,.153,.027],[.291,.187,.059],[.294,.188,.073],[.286,.182,.078],[.273,.167,.066],[.228,.143,.039],[.161,.096,.028]]:
  var path:=PackedVector3Array()
  for i in 32:
   var a:=i*TAU/32.
   path.append(Vector3(ring[0]*sin(a),ring[2],ring[1]*cos(a)))
  bowl.append(path)
 m.grid(bowl,"pool",1.,true)
 m.disk(bowl[0],"depth",-Y)
 m.disk(bowl[-1],"sea",Y)
 m.tube(bowl[6],.0048,"brass",true,6)
 m.tube(bowl[4],.0039,"age",true,6)
 fruit(Vector3(-.152,.102,.027),.076,"apple",.30)
 fruit(Vector3(-.018,.101,.079),.068,"honey",-.42)
 fruit(Vector3(.145,.107,.029),.081,"apple",.83)
 fruit(Vector3(.017,.114,-.063),.082,"apple",-.38)
 m.pop()

func fruit(pos:Vector3,r:float,paint:String,angle:float)->void:
 m.local(pos,Basis(Y,angle*4.)*Basis(Z,angle*.498))
 var rings:=[]
 for j in 12:
  var v:=lerpf(-1.56,1.56,float(j)/11.)
  var row:=PackedVector3Array()
  for i in 20:
   var a:=TAU*i/20.
   var fold:=cos(a*5.)
   var h:=sin(v)
   var d:=r*cos(v)*(.945+.093*h+.019*fold)
   var y:=r*(.948*h-.325*pow(maxf(h,0),12.)+.133*pow(maxf(-h,0),9.)+.013*fold)
   row.append(Vector3(sin(a)*d,y,cos(a)*d))
  rings.append(row)
 m.grid(rings,paint,1.,true)
 m.disk(rings.back(),paint,Y)
 m.disk(rings.front(),paint,-Y)
 var start:=Y*r*.575
 var end:=Vector3(.151,1.22,.024)*r
 m.rod(start,end,r*.056,"wood",7,r*.039)
 var frond:=[]
 for i in 7:
  var t:=i/6.
  var p:=start.lerp(end,.76)+r*Vector3(-t*.94,.146*sin(PI*t)+.127*t,-.291*t)
  var w:=sin(PI*t)*r*.279
  frond.append(PackedVector3Array([p+w*Vector3(0.,.509,.87),p+Y*w*.42,p-w*Vector3(0.,.509,.87)]))
 m.grid(frond,"leaf")
 m.grid(frond,"leaf",-1.)
 m.pop()
