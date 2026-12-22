# SPDX-License-Identifier: GPL-3.0-or-later
# Door, steps, station sign, skirt, boarding plate and stern of the tram.
extends RefCounted
const Workshop:=preload("atelier.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const I:=Basis.IDENTITY
const BAY:=5.65
const SIDE:=2.65
const HALF:=PI*.5
const AFT:=9.87
var m:Workshop

func build(atelier:Workshop,parent:Node3D,bridge:Node3D)->void:
 m=atelier
 for j in [-1.,1.]:
  m.local(Vector3(j*SIDE,0.,-BAY),Basis(Y,j*HALF))
  wall(j)
  m.pop()
  placard(j)
 stern()
 m.finish(parent,"Coach")
 # The original quay shot had both leaves in their pockets. Keep their
 # coordinate frame, glazing and hardware together for the sliding action.
 for s:float in [-1.,1.]:
  var panel:=Node3D.new()
  panel.name="Aft" if s<0. else "Fore"
  parent.add_child(panel)
  m.local(Vector3(-SIDE,0.,-BAY),Basis(Y,-HALF))
  leaf(s,true)
  m.pop()
  m.finish(panel,"Door")
 gangway()
 m.finish(bridge,"Gangway")

# A local XY frame, seen from the pier. The side walls are built as real
# open window frames, so the saloon and the opposite bank can be seen.
func wall(outward:float)->void:
 var side:=-outward
 var port:=outward<0.
 m.local(Vector3(-.51*side,0.,0.))
 # Lintel, roof seal and copper trim.
 m.box(Vector3(0.,2.927,-.089),Vector3(7.462,.536,.205),"sea",.063,.028)
 m.box(Vector3(0.,2.964,-.168),Vector3(7.401,.44,.142),"age",.061,.032)
 m.box(Vector3(0.,2.786,.011),Vector3(7.427,.251,.075),"age",.033,.018)
 m.box(Vector3(0.,2.804,.041),Vector3(7.431,.207,.042),"pearl",.032,.012)
 m.box(Vector3(0.,2.684,.065),Vector3(7.469,.049,.054),"brass",.021,.017)
 m.box(Vector3(0.,2.924,.043),Vector3(7.432,.037,.034),"rim",.016,.013)
 for i in 22:
  var u:float=-3.578+.341*i
  m.rivet(Vector3(u,3.059,.014),Z,"rim",.015)
  if i%3==1:
   m.rivet(Vector3(u,2.731,.064),Z,"rim",.015)
   m.rivet(Vector3(u,2.868,.064),Z,"rim",.015)
   m.box(Vector3(u+.030,2.803,.063),Vector3(.01,.195,.008),"rim")
 # A dark rail at the edge of the timber plinth.
 m.box(Vector3(.0,.198,-.094),Vector3(7.414,.161,.313),"border",.035,.024)
 m.box(Vector3(.0,.265,.036),Vector3(7.447,.067,.083),"brass",.032,.019)
 m.box(Vector3(.0,-.038,-.021),Vector3(7.413,.24,.107),"depth",.029,.021)
 m.box(Vector3(.0,.09,.011),Vector3(7.421,.043,.097),"smoke",.015,.011)
 for i in 14:m.rivet(Vector3(-3.45+i*.53,-.011,.032),Z,"rim",.024)
 m.pop()
 # The middle bay is occupied by a pair of sliding leaf doors. The shore
 # pair is fully in its pockets. Starboard remains closed.
 for j in [-1.,1.]:
  var s:float=side*j
  var span:float=3.22 if j>0. else 4.216
  var len_w:=span-1.26 if port else span-1.13
  var c:float=s*(span-len_w*.5)
  m.box(Vector3(c,.782,-.076),Vector3(len_w,.984,.157),"depth",.071,.021)
  m.box(Vector3(c,.851,-.125),Vector3(len_w,.929,.148),"elder",.073,.037)
  m.box(Vector3(c,.802,.017),Vector3(len_w,.935,.057),"sea",.061,.022)
  m.box(Vector3(c,.394,.049),Vector3(len_w,.109,.052),"rim",.026,.017)
  m.box(Vector3(c,.427,.067),Vector3(len_w,.031,.037),"lightgold",.014,.012)
  m.box(Vector3(c,1.213,.041),Vector3(len_w,.104,.076),"bronzite",.033,.022)
  m.box(Vector3(c,1.242,.064),Vector3(len_w,.027,.048),"brass",.012,.009)
  var frame_span:float=span-2.369
  var mid:float=(2.343+span)*.5*s
  m.box(Vector3(mid,1.935,-.046),Vector3(frame_span+.052,1.498,.011),"glass",.172)
  for u in [2.32,span-.066]:
   m.box(Vector3(u*s,1.95,-.082),Vector3(.152,1.535,.195),"border",.039,.022)
   m.box(Vector3(u*s,1.946,.007),Vector3(.081,1.52,.051),"rim",.024,.018)
   m.box(Vector3((u-.016)*s,1.944,.032),Vector3(.023,1.487,.017),"brass",.011,.007)
   m.box(Vector3(u*s,1.943,-.177),Vector3(.142,1.518,.054),"elder",.043,.022)
  m.rim(Vector3(mid,1.952,-.026),Vector2(frame_span-.062,1.404),.133,.043,"umber")
  m.rim(Vector3(mid,1.951,-.004),Vector2(frame_span-.034,1.429),.136,.023,"brass")
  m.rim(Vector3(mid,1.944,-.102),Vector2(frame_span-.062,1.417),.136,.041,"wood")
  m.rod(Vector3(mid-frame_span*.5,1.523,-.123),Vector3(mid+frame_span*.5,1.523,-.123),.021,"brass")
  m.box(Vector3(s*span-s*.091,1.50,.011),Vector3(.149,2.68,.132),"depth",.062,.042)
  m.box(Vector3(s*span-s*.149,1.57,.067),Vector3(.026,2.266,.051),"rim",.012,.009)
  for i in 6:
   m.rivet(Vector3(s*(span-.083),.43+i*.419,.079),Z,"brass",.019)
  var panel_w:float=frame_span-.239
  m.rim(Vector3(mid,.817,.043),Vector2(panel_w,.567),.067,.011,"depth")
  for i in 3:
   m.rivet(Vector3(mid+panel_w*(i-1)*.465,.561,.047),Z,"rim",.017)
  m.box(Vector3(mid,.75,-.202),Vector3(frame_span-.129,.774,.057),"chestnut",.064,.017)
  m.rim(Vector3(mid,.75,-.231),Vector2(frame_span-.208,.657),.062,.013,"elder")
  if j>0.:
   # A narrow bronze grille and small service bolts on the rounded cheek.
   m.box(Vector3(2.963*s,1.602,.052),Vector3(.478,2.235,.193),"depth",.116,.044)
   m.box(Vector3(2.995*s,1.67,.132),Vector3(.414,2.042,.079),"sea",.107,.032)
   m.rim(Vector3(2.99*s,2.319,.172),Vector2(.321,.551),.043,.012,"bronzite")
   for i in 6:
    m.box(Vector3(2.986*s,2.179+.056*i,.174),Vector3(.224,.031,.023),"border",.014,.009)
    m.box(Vector3(2.986*s,2.189+.056*i,.185),Vector3(.224,.016,.018),"rim",.007,.005)
   for i in 3:m.rivet(Vector3(2.99*s,1.838+i*.061,.175),Z,"brass",.017)
  m.local(Vector3(s*.131 if port else 0.,0.,0.))
  # Opening jamb and a return inside the saloon.
  m.box(Vector3(s*1.179,1.526,-.069),Vector3(.144,2.43,.277),"bronzite",.053,.033)
  m.box(Vector3(s*1.174,1.528,-.181),Vector3(.168,2.415,.131),"wood",.074,.036)
  m.box(Vector3(s*1.131,1.527,-.234),Vector3(.055,2.40,.079),"brass",.025,.018)
  m.box(Vector3(s*1.159,1.52,-.004),Vector3(.068,2.362,.234),"rim",.033,.023)
  m.pop()
  # Glazed cream leaf.
  if not port:
   leaf(s,false)
   m.box(Vector3(s*1.743,1.946,-.043),Vector3(1.206,1.549,.012),"glass",.111)
   m.rim(Vector3(s*1.733,1.948,-.015),Vector2(1.161,1.448),.133,.041,"umber")
   m.rim(Vector3(s*1.733,1.948,.003),Vector2(1.179,1.461),.134,.021,"brass")
   m.rim(Vector3(s*1.733,1.945,-.124),Vector2(1.141,1.409),.125,.039,"elder")
   m.rod(Vector3(s*1.186,1.539,-.129),Vector3(s*2.254,1.539,-.129),.029,"brass")
   m.rim(Vector3(s*1.733,.815,.051),Vector2(.967,.534),.067,.013,"rim")
   m.rim(Vector3(s*1.733,.791,-.204),Vector2(.976,.653),.079,.016,"elder")
 m.box(Vector3(0.,2.612,-.071),Vector3(2.648,.151,.26),"bronzite",.084,.053)
 m.box(Vector3(0.,2.648,.015),Vector3(2.615,.107,.135),"pearl",.047,.035)
 m.rim(Vector3(.0,1.45,-.105),Vector2(2.512 if port else 2.258,2.275),.155,.037,"elder")
 m.box(Vector3(0.,2.817,.083),Vector3(.528,.16,.044),"rim",.066,.022)
 m.box(Vector3(0.,2.812,.106),Vector3(.452,.123,.032),"depth",.052,.013)
 crest(Vector3(0.,2.804,.126),.056)
 m.rivet(Vector3(-.185,2.814,.125),Z,"brass",.011)
 m.rivet(Vector3(.185,2.814,.125),Z,"brass",.011)
 if port:
  m.box(Vector3(0.,.276,-.112),Vector3(2.272,.054,.548),"elder",.023,.012)
  for i in 3:m.box(Vector3(0.,.301,-.249+.103*i),Vector3(2.217,.009,.013),"rim")
  m.box(Vector3(0.,.283,.078),Vector3(2.249,.057,.073),"brass",.024,.016)
  m.box(Vector3(0.,2.532,-.11),Vector3(1.153,.043,.099),"rim",.019,.013)
  m.box(Vector3(0.,2.52,-.11),Vector3(.972,.029,.069),"warm",.013,.011)

func crest(p:Vector3,size:float)->void:
 for s in [-1.,1.]:
  var line:=PackedVector3Array()
  for i in 10:
   var a:float=(i/9.)*PI
   line.append(p+Vector3(s*size*(.09+.811*sin(a*.5)),size*(-.838+1.471*sin(a*.5)+.365*sin(a)),0.))
  m.tube(line,size*.129,"brass")
 m.rod(p+Y*.001,p+Y*size*.975,size*.145,"lightgold")

func leaf(s:float,open:bool)->void:
 var u:=s*(1.824 if open else .565)
 m.local(Vector3(u,0.,.098 if open else .052))
 m.box(Vector3(.0,.734,.006),Vector3(1.111,.842,.098),"pearl",.067,.029)
 m.box(Vector3(.0,2.562,.002),Vector3(1.117,.229,.105),"pearl",.075,.021)
 for k in [-1.,1.]:
  m.box(Vector3(.488*k,1.942,.006),Vector3(.154,1.70,.105),"pearl",.059,.028)
  m.box(Vector3(.549*k,1.50,.009),Vector3(.036,2.407,.122),"rim",.016,.013)
  m.box(Vector3(.55*k,1.50,.069),Vector3(.013,2.397,.022),"brass",.006,.005)
  for i in 4:m.rivet(Vector3(.499*k,1.096+i*.477,.061),Z,"rim",.013)
 m.box(Vector3(.0,1.813,-.013),Vector3(.902,1.444,.016),"glass",.169)
 m.rim(Vector3(.0,1.803,.009),Vector2(.872,1.394),.163,.043,"dark")
 m.rim(Vector3(.0,1.803,.043),Vector2(.906,1.426),.171,.026,"age")
 m.rim(Vector3(.0,1.803,.057),Vector2(.925,1.452),.174,.014,"brass")
 m.box(Vector3(.0,.769,.061),Vector3(.869,.489,.042),"age",.136,.018)
 m.rim(Vector3(.0,.771,.081),Vector2(.821,.452),.113,.014,"rim")
 m.box(Vector3(.0,.770,.077),Vector3(.787,.416,.025),"toffee",.109,.012)
 m.box(Vector3(.0,.772,.084),Vector3(.736,.361,.027),"age",.109,.012)
 m.box(Vector3(.0,.403,.039),Vector3(1.137,.191,.092),"depth",.034,.023)
 m.box(Vector3(.0,.498,.069),Vector3(1.139,.044,.056),"brass",.018,.013)
 m.box(Vector3(.0,.314,.067),Vector3(1.137,.029,.059),"rim",.014,.011)
 for k in 5:m.rivet(Vector3(.219*(k-2),.398,.084),Z,"rim",.014)
 # Two real mounting points and a brass pull, resin handgrip and screw heads.
 for y in [1.009,1.596]:
  m.box(Vector3(-.476*s,y,.073),Vector3(.094,.112,.047),"smoke",.039,.015)
  m.rod(Vector3(-.476*s,y,.071),Vector3(-.472*s,y,.186),.025,"brass")
  m.rivet(Vector3(-.476*s,y,.184),Z,"lightgold",.025)
 m.rod(Vector3(-.472*s,1.009,.183),Vector3(-.472*s,1.596,.183),.023,"brass")
 m.rod(Vector3(-.472*s,1.13,.183),Vector3(-.472*s,1.482,.183),.031,"wood")
 for y in [1.134,1.489]:
  m.rod(Vector3(-.472*s,y-.016,.183),Vector3(-.472*s,y+.016,.183),.034,"lightgold")
 m.pop()

# Cast side sign with raised luminous numerals, deliberately geometric. A
# print texture or viewport would blur the small numerals in low shots.
func placard(side:float)->void:
 var at:=Vector3(3.027*side,3.02,-3.195)
 m.local(at,Basis(Y,.982*side))
 m.box(Vector3(0.,0.,-.197),Vector3(.903,.438,.341),"depth",.107,.048,I,6)
 m.box(Vector3(0.,0.,-.119),Vector3(1.071,.557,.244),"sea",.183,.054,I,7)
 m.box(Vector3(0.,0.,-.021),Vector3(.911,.528,.137),"rim",.174,.039,I,8)
 m.box(Vector3(0.,.0,.022),Vector3(.881,.493,.081),"bronzite",.167,.028,I,8)
 m.rim(Vector3(.0,.0,.067),Vector2(.839,.453),.159,.015,"brass",I,7,10)
 m.box(Vector3(0.,0.,.056),Vector3(.831,.442,.029),"umber",.156,.013,I,7)
 for k in [-1.,1.]:
  m.box(Vector3(.472*k,0.,.011),Vector3(.085,.184,.104),"depth",.033,.017)
  m.rivet(Vector3(.474*k,.0,.065),Z,"brass",.029)
 m.rim(Vector3(-.132,0,.085),Vector2(.147,.274),.073,.0147,"number",I,9,8)
 var stroke:=PackedVector3Array()
 for i in 23:
  var a:float=lerpf(PI*.867,-HALF,float(i)/22.)
  stroke.append(Vector3(.112+.077*cos(a),.069+.069*sin(a),.085))
 for i in range(1,23):
  var a:float=lerpf(HALF,-PI*.866,float(i)/22.)
  stroke.append(Vector3(.112+.082*cos(a),-.069+.069*sin(a),.085))
 m.tube(stroke,.0147,"number",false,8)
 m.rod(Vector3(.089,.0,.085),Vector3(.124,.0,.085),.0145,"number")
 m.pop()


func tail(a:float,y:float,outward:=0.)->Vector3:
 return Vector3((SIDE+outward)*sin(a),y,-AFT-(2.035+outward)*cos(a))

func rear_curve(az:float,end:float,y:float,offset:=.0,steps:=48)->PackedVector3Array:
 var path:=PackedVector3Array()
 for i in steps+1:path.append(tail(lerpf(az,end,float(i)/steps),y,offset))
 return path

func rear_band(y1:float,y2:float,key:String,depth:=.0,start:=-HALF,stop:=HALF,steps:=48)->void:
 m.grid([rear_curve(start,stop,y1,depth,steps),rear_curve(start,stop,y2,depth,steps)],key,1. if depth<0 else -1.)

func stern()->void:
 rear_band(.268,1.209,"sea")
 rear_band(.279,1.209,"wood",-.134)
 rear_band(1.147,2.722,"glass",-.045)
 rear_band(2.632,3.204,"sea")
 rear_band(2.632,3.053,"age",-.144)
 rear_band(2.671,2.916,"pearl",.016)
 for y in [.353,1.21,2.666,2.925]:
  m.tube(rear_curve(-HALF,HALF,y),.059,"rim")
  m.tube(rear_curve(-HALF,HALF,y+.019,.053),.013,"lightgold")
 m.tube(rear_curve(-HALF,HALF,.646),.139,"dark",false,10)
 m.tube(rear_curve(-HALF,HALF,.678,.128),.023,"brass")
 for i in 6:
  var a:=i*PI/5.-HALF
  var stop:=minf(HALF,a+.052)
  var start:=maxf(-HALF,a-.052)
  rear_band(1.104,2.670,"depth",.003,start,stop,4)
  rear_band(1.104,2.670,"elder",-.136,start,stop,4)
  m.tube(PackedVector3Array([tail(a,1.233,.019),tail(a,2.67,.019)]),.031,"brass")
  for k in [-1.,1.]:
   var az:float=a+k*.046
   if absf(az)>HALF:continue
   m.grid([PackedVector3Array([tail(az,1.203,.002),tail(az,1.203,-.141)]),PackedVector3Array([tail(az,2.692,.002),tail(az,2.692,-.141)])],"rim",-k)
 for y in [1.203,2.652]:
  m.grid([rear_curve(-HALF,HALF,y),rear_curve(-HALF,HALF,y,-.155)],"elder",-1. if y<2. else 1.)
 for s in [-1.,1.]:
  var a:float=s*.746
  m.local(tail(a,.911,.027),Basis(Y,PI-a*.914))
  m.box(Vector3(0.,0.,-.033),Vector3(.594,.211,.173),"bronzite",.10,.047)
  m.box(Vector3(0.,.0,.052),Vector3(.507,.147,.069),"rim",.072,.033)
  m.box(Vector3(0.,.0,.083),Vector3(.417,.093,.047),"red",.045,.018)
  for i in 3:m.box(Vector3(.075*(i-1),.0,.103),Vector3(.015,.129,.035),"brass",.007)
  m.pop()
 m.local(Vector3(.0,.912,-12.018),Basis(Y,PI))
 m.box(Vector3(.0,.0,.0),Vector3(1.341,.32,.431),"depth",.152,.061)
 m.box(Vector3(.0,.0,.21),Vector3(1.257,.262,.061),"rim",.123,.029)
 m.box(Vector3(.0,.0,.235),Vector3(1.18,.219,.042),"umber",.092,.02)
 crest(Vector3(.0,.0,.269),.089)
 for s in [-1.,1.]:
  for k in 3:m.box(Vector3(.323*s,.047*(k-1),.271),Vector3(.38-absf(k-1)*.11,.024,.023),"brass",.013,.008)
 m.pop()

func gangway()->void:
 # +X is inboard. m.local rotates to a face-up panel for lattice plate work.
 m.box(Vector3(1.009,-.062,.0),Vector3(2.028,.124,2.204),"bronzite",.029,.018)
 for k in [-1.,1.]:
  var z:float=1.059*k
  m.box(Vector3(.989,-.057,z),Vector3(1.997,.157,.085),"rim",.067,.021)
  m.box(Vector3(1.022,-.016,z),Vector3(1.96,.076,.099),"brass",.037,.022)
  m.box(Vector3(1.034,.014,z),Vector3(1.92,.026,.052),"lightgold",.012,.009)
  m.box(Vector3(1.033,-.063,z+.045*k),Vector3(1.716,.071,.033),"umber",.035,.015)
  m.box(Vector3(1.001,-.062,z+.063*k),Vector3(.952,.025,.024),"lit",.012,.006)
  for u in [.131,1.929]:
   m.rod(Vector3(u,-.047,z-.079*k),Vector3(u,-.047,z+.083*k),.073,"brass",12)
   m.rod(Vector3(u,-.047,z+.067*k),Vector3(u,-.047,z+.098*k),.041,"rim",8)
 # Warm metal tread plate with shallow black reveal and brass lacing.
 m.local(Vector3(1.017,.0,.0),Basis(X,-HALF))
 m.box(Vector3(.0,.0,-.005),Vector3(1.982,1.969,.039),"toffee",.068,.017)
 m.box(Vector3(.0,.0,.011),Vector3(1.803,1.836,.019),"bronzite",.043,.008)
 m.rim(Vector3(.0,.0,.021),Vector2(1.829,1.866),.062,.011,"brass")
 for i in 21:
  m.box(Vector3((i-10)*.084,.0,.022),Vector3(.059,1.804,.012),"smoke",.005)
 for j in 27:
  m.box(Vector3(.0,.066*(j-13),.031),Vector3(1.775,.017,.014),"age",.007)
 for k in [-1.,1.]:
  for i in 9:m.rivet(Vector3(.933*k,(i-4)*.217,.015),Z,"rim",.016)
  m.box(Vector3(.866*k,.0,.043),Vector3(.028,1.756,.015),"brass",.009,.005)
  m.box(Vector3(.0,.866*k,.043),Vector3(1.698,.029,.016),"brass",.009,.005)
 m.box(Vector3(-.969,.0,.014),Vector3(.081,2.022,.041),"lightgold",.031,.017)
 for i in 3:
  m.box(Vector3(-.969,.701*(i-1),.037),Vector3(.027,.403,.016),"warm",.013,.007)
 m.pop()
