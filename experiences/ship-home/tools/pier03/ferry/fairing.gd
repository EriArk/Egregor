# SPDX-License-Identifier: GPL-3.0-or-later
# Continuous hull, canopy and domed roof of the Reed-class water tram.
extends RefCounted
const Workshop:=preload("atelier.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const I:=Basis.IDENTITY
const STEM:=2.45
const AFT:=9.87
const WIDTH:=2.65
const HALF:=PI*.5
const GLASS_START:=1.373

var m:Workshop

func build(atelier:Workshop,parent:Node3D)->void:
 m=atelier
 keel()
 bumper()
 panoramic()
 cap()
 mast()
 m.finish(parent,"Hull")

# Each ring has a semi-elliptical bow and stern joined by two straight runs.
func ring(y:float,rx:float,rz:float,rz_aft:float,steps:=48)->PackedVector3Array:
 var out:=PackedVector3Array()
 for k in 2:
  for i in steps+1:
   var a:=PI*(float(i)/steps-.5+k)
   var d:=STEM if k==0 else AFT
   var depth:=rz if k==0 else rz_aft
   if k==0 and y<.32:depth*=.56
   var w:=rx
   if k==0 and y>2.90:
    depth*=.84
    w=maxf(.0,w-.226*cos(a)*smoothstep(.32,2.49,rx))
   out.append(Vector3(w*sin(a),y,depth*cos(a)-d))
 return out

func sweep(sections:Array,key:String,bottom:=false,top:=false,steps:=48)->void:
 var curves:=[]
 for s in sections:curves.append(ring(s[0],s[1],s[2],s[3],steps))
 m.grid(curves,key,1.,true)
 if bottom:m.disk(curves.front(),key,-Y,.61)
 if top:m.disk(curves.back(),key,Y)

func keel()->void:
 sweep([
  [-.91,1.93,1.63,1.50],
  [-.87,2.18,1.82,1.61],
  [-.69,2.37,1.96,1.76],
  [-.39,2.53,2.15,1.91],
  [-.29,2.56,2.10,1.93],
  [-.24,2.57,2.09,1.98],
  [-.18,2.57,2.05,1.99],
  [.18,2.62,1.85,2.03],
  [.256,2.60,1.82,2.04],
 ],"keel",true,true)
 sweep([
  [-.275,2.55,2.,1.89],
  [-.249,2.625,2.,2.],
  [-.218,2.64,2.,2.02],
  [-.13,2.64,2.,2.02],
  [-.085,2.59,2.,2.00],
 ],"depth")
 m.tube(ring(-.114,2.628,1.97,2.01),.015,"rim",true)
 m.tube(ring(.152,2.626,1.70,1.98),.079,"bronzite",true,9)
 m.tube(ring(.158,2.703,1.70,2.063),.009,"brass",true)
 sweep([
  [.138,2.625,1.85,2.007],
  [.166,2.68,1.85,2.059],
  [.230,2.685,1.85,2.063],
  [.264,2.64,1.894,2.04],
  [.288,2.58,1.876,2.03],
 ],"border",false,true)

# Bulbous ivory impact shell. Parameter 0 follows the impact belt. Tangent
# meridians keep the service hatches flush even where the shell turns under.
func pearl(a:float,v:float,offset:=.0)->Vector3:
 var delta:=1.-cos(v)
 var top:=v>0
 var rx:=3.09-delta*(.516 if top else 1.04)
 var rz:=2.53-delta*(.56 if top else 1.242)
 var y:=.563+sin(v)*(.79 if top else .886)
 var p:=Vector3(rx*sin(a)+.085*sin(v+HALF),y,rz*cos(a)-STEM)
 if offset!=0.:p+=normal_at(a,v)*offset
 return p

func normal_at(a:float,v:float)->Vector3:
 var right:=pearl(a+.001,v)-pearl(a-.001,v)
 var up:=pearl(a,v+.001)-pearl(a,v-.001)
 return right.cross(up).normalized()

func pearl_path(a:float,v:float,sweep_a:float,sweep_v:float,lift:float,steps:int)->PackedVector3Array:
 var p:=PackedVector3Array()
 for i in steps+1:p.append(pearl(a+sweep_a*i/steps,v+sweep_v*i/steps,lift))
 return p

func bumper()->void:
 var full:=[]
 for j in 33:
  var v:=lerpf(-1.531,HALF,j/32.)
  var path:=pearl_path(-HALF,v,PI,0.,0.,84)
  var side:=path[-1]
  var shift:=.085*sin(v+HALF)
  # Tight return into the flat gunwales at the aft edge of the nacelle.
  for k in 2:
   var n:=1. if k==0 else -1.
   for i in 7:
    var turn:float=(float(i)/6.+k)*HALF
    if (k==0 and i==0) or (k==1 and i==6):continue
    var r:=.26
    path.append(Vector3(n*(side.x-shift-r)+cos(turn)*r+shift,side.y,-STEM-r*sin(turn)))
  full.append(path)
 m.grid(full,"pearl",1.,true)
 m.disk(full[0],"keel",-Y)
 m.disk(full[-1],"pearl",Y)
 # The outer shell unbolts along the waterline and two meridian seams.
 m.tube(pearl_path(-HALF,.0,PI,0.,.0019,128),.006,"toffee")
 m.tube(pearl_path(-HALF,.012,PI,0.,.0021,128),.0032,"age")
 for k in [-1.,1.]:
  for meridian in [.36,1.101]:
   var phase:float=meridian*k
   m.tube(pearl_path(phase,-1.31,.0,2.83,.0013,56),.0058,"toffee")
   m.tube(pearl_path(phase-.004,-1.31,.0,2.83,.0008,46),.004,"age")
   for v in [-.95,-.63,-.34,.05,.37,.72,1.10]:
    m.rivet(pearl(phase+.014,v,.001),normal_at(phase+.014,v),"rim",.0135)
  for i in 14:
   var a:float=k*(.045+i*.108)
   m.rivet(pearl(a,-.029,.002),normal_at(a,-.029),"toffee",.013)
  cheek(k)
 # Ebony rubbing seal and a continuous lacquered cowl beneath the glass.
 var edge:=[]
 for item in [[1.357,2.61,1.98],[1.387,2.663,2.038],[1.411,2.673,2.058],[1.455,2.651,2.052],[1.472,2.609,2.031]]:
  var row:=PackedVector3Array()
  for i in 73:
   var a:float=i*PI/72.-HALF
   row.append(Vector3(item[1]*sin(a),item[0]-.056,item[2]*cos(a)-STEM))
  edge.append(row)
 m.grid(edge,"depth")
 m.disk(edge[0],"keel",-Y)
 m.disk(edge[-1],"border",Y)
 m.tube(edge[1],.009,"brass")
 m.tube(edge[4],.018,"dark")
 for i in 25:
  var a:=i*PI/26.-HALF+.061
  var n:=Vector3(sin(a),0.,cos(a))
  m.rivet(Vector3(sin(a)*2.668,1.373,cos(a)*2.056-STEM),n,"brass",.0126)

func cheek(sign_f:float)->void:
 var a:=sign_f*.669
 # The join around each hatch follows the curvature of the porcelain skin.
 var loop:=m.loop(Vector2(1.40,.97),.404,7)
 var seam:=PackedVector3Array()
 for i in loop.size():
  var start:=loop[i]
  var end:=loop[(i+1)%loop.size()]
  var steps:=ceili(start.distance_to(end)/.042)
  for j in steps:
   var p:=start.lerp(end,float(j)/steps)
   var s:=a+p.x/2.91
   var v:=p.y*(1.31 if p.y>0 else 1.115)
   seam.append(pearl(s,v,.0009))
 m.tube(seam,.0058,"toffee",true)
 for i in range(0,loop.size(),4):
  var p:=loop[i]
  var s:=a+p.x/2.91*.954
  var v:=p.y*(1.31 if p.y>0 else 1.115)*.925
  m.rivet(pearl(s,v,.001),normal_at(s,v),"rim",.014)
 # A recessed toe lift below a thin, slightly hooded amber running lamp.
 for v in [.614,-.296]:
  var upper:bool=v>0.
  var h:=.118 if upper else .188
  var w:=.639 if upper else .68
  var n:=normal_at(a,v)
  var right:=Vector3(n.z,0,-n.x).normalized()
  var up:=n.cross(right)
  m.local(pearl(a,v,.001),Basis(right,up,n))
  m.box(Vector3(.0,.0,-.025),Vector3(w+.061,h+.052,.094),"age",h*.63,.015,I,5)
  m.rim(Vector3(.0,.0,.023),Vector2(w+.031,h+.018),h*.51,.012,"rim")
  m.box(Vector3(.0,.0,.026),Vector3(w,h,.019),"smoke" if upper else "toffee",.058,.008,I,6)
  m.box(Vector3(0,.0,.036),Vector3(w-.042,h-.037,.014),"dark" if upper else "bronzite",.056,.006)
  if upper:
   m.box(Vector3(0.,-.012,.049),Vector3(w-.145,.042,.033),"diffuser",.021,.011)
   m.box(Vector3(0.,h*.32,.051),Vector3(w-.121,.027,.038),"brass",.011,.009)
  else:
   m.box(Vector3(.0,-.03,.047),Vector3(w-.129,.073,.023),"smoke",.031,.010)
   m.rod(Vector3(-w*.34,.027,.061),Vector3(w*.34,.027,.061),.024,"steel",9)
  m.pop()


# Optical windshield, gaskets and visor are made from the same fitted surface.
# The curved cut-out is reflected on both sides of the enamel shell.
func brow(a:float)->float:
 return GLASS_START+1.379*sqrt(maxf(.0,1.-pow(absf(a)/1.468,2.33)))

func nose(a:float,y:float,offset:=.0)->Vector3:
 var t:=clampf((y-GLASS_START)/1.39,.0,1.)
 var visor:=smoothstep(2.57,3.39,y)
 var rx:=2.602-.394*t*t+.248*visor+.069*pow(absf(sin(a)),12.)*sin(t*PI)
 var rz:=2.016-.493*t*t+.223*visor
 # The last 8 degrees flatten into the two pillars.
 rx=lerpf(rx,WIDTH,smoothstep(1.34,HALF,absf(a)))
 return Vector3((rx+offset)*sin(a),y,(rz+offset)*cos(a)-STEM)

func arch_path(a:float,b:float,t:float,y:float,offset:float,count:=64)->PackedVector3Array:
 var path:=PackedVector3Array()
 for i in count+1:
  var az:=lerpf(a,b,float(i)/count)
  path.append(nose(az,y+(brow(az)-GLASS_START)*t,offset))
 return path

func panoramic()->void:
 var panes:=[]
 for j in 12:panes.append(arch_path(-1.47,1.47,j/11.,GLASS_START,-.016,100))
 m.grid(panes,"glass")
 # Inset lowers, brass divider mullions and the shadow gap inside the glass.
 var seam:PackedVector3Array=panes.back()
 m.tube(seam,.054,"bronzite",false,10)
 m.tube(arch_path(-1.471,1.471,1.,GLASS_START,.015,100),.037,"rim",false,10)
 m.tube(arch_path(-1.464,1.464,1.,GLASS_START+.017,.049,100),.009,"lightgold")
 m.tube(arch_path(-1.47,1.47,1.,GLASS_START,-.125,100),.041,"elder",false,9)
 for a in [-.98,.954]:
  var path:=PackedVector3Array()
  for i in 18:
   path.append(nose(a,lerpf(GLASS_START,brow(a),float(i)/17.),-.033))
  m.tube(path,.018,"border")
  m.tube(translate(path,Vector3(.0,.0,.025)),.007,"rim")
 for offset in [.0,-.146]:
  var visor:=[]
  for j in 13:
   var t:=j/12.
   var row:=arch_path(-HALF,HALF,1.-t,lerpf(GLASS_START,3.23,t),offset,100)
   visor.append(row)
  if offset==.0:m.grid(visor,"sea")
  else:m.grid(visor,"age",-1.)
 m.grid([arch_path(-HALF,HALF,1.,GLASS_START,-.146,100),arch_path(-HALF,HALF,1.,GLASS_START,.0,100)],"rim")
 # Upper gasket, golden lintel, small flush screws.
 var ribbon:=[]
 for line in [[2.918,.016],[2.93,.033],[2.976,.034],[2.99,.0]]:
  ribbon.append(arch_path(-HALF,HALF,.0,line[0],line[1],88))
 m.grid(ribbon,"depth")
 m.tube(ribbon[2],.0075,"brass")
 for i in 26:
  var a:float=(i-12.5)*PI/26.
  if absf(a)<.169:continue
  var n:=Vector3(sin(a),.0,cos(a))
  m.rivet(nose(a,3.087,.004),n,"brass",.021)
  if i%4==0:
   m.tube(PackedVector3Array([nose(a-.021,2.989,.003),nose(a-.021,3.097,.003),nose(a-.021,3.201,.003)]),.005,"border")
 for sign_f in [-1.,1.]:
  # Bronze support seam down to the gunwale.
  var a:float=HALF*sign_f
  m.tube(PackedVector3Array([nose(a,1.334,.033),nose(a,3.175,.033)]),.039,"bronzite",false,9)
  m.tube(PackedVector3Array([nose(a,1.334,.069),nose(a,3.175,.069)]),.011,"brass")
  for i in 5:
   var az:float=sign_f*(1.51-.377*i/4.)
   var y:=lerpf(brow(az),2.883,.27)
   var n:=Vector3(sin(az),0.,cos(az))
   m.rivet(nose(az,y,.002),n,"rim",.018)
 # Bronzed central hood with the rear of the housing embedded in the visor.
 m.local(nose(.0,3.081,.031),Basis(X,.18))
 m.box(Vector3(0,0,-.008),Vector3(.821,.221,.151),"depth",.108,.045,I,6)
 m.box(Vector3(0,0,.063),Vector3(.706,.169,.081),"bronzite",.082,.032,I,6)
 m.rim(Vector3(0,0,.106),Vector2(.625,.124),.061,.012,"brass")
 m.box(Vector3(0,0,.11),Vector3(.599,.112,.028),"umber",.056,.012)
 m.box(Vector3(0,-.002,.122),Vector3(.482,.043,.034),"lit",.020,.013)
 m.box(Vector3(0,-.003,.14),Vector3(.421,.018,.006),"number",.009,.002)
 m.pop()

func translate(path:PackedVector3Array,offset:Vector3)->PackedVector3Array:
 var copy:=path.duplicate()
 for j in path.size():copy[j]+=offset
 return copy

# Rounded crown rises only at the centre, with a thin band of copper at the
# belt line. No faceted primitive joins are visible from the pier.
func cap()->void:
 sweep([
  [2.952,2.419,1.42,1.94],
  [2.982,2.443,1.475,2.01],
  [3.104,2.446,1.49,2.04],
  [3.211,2.466,1.57,2.06],
 ],"age",true)
 sweep([
  [3.143,2.609,1.915,2.035],
  [3.17,2.678,2.057,2.135],
  [3.206,2.721,2.092,2.179],
  [3.267,2.755,2.125,2.199],
  [3.306,2.75,2.119,2.197],
  [3.353,2.713,2.094,2.173],
  [3.38,2.656,2.066,2.127],
 ],"dark")
 m.disk(ring(3.173,2.684,2.063,2.138),"bronzite",-Y)
 m.tube(ring(3.205,2.727,2.102,2.18),.013,"rim",true)
 m.tube(ring(3.335,2.733,2.115,2.198),.032,"brass",true,9)
 m.tube(ring(3.364,2.714,2.103,2.177),.018,"lightgold",true)
 var profile:=[
  [3.326,2.674,2.043,2.112],
  [3.384,2.666,2.075,2.108],
  [3.431,2.647,2.052,2.085],
  [3.508,2.569,1.984,2.019],
  [3.582,2.435,1.875,1.883],
  [3.657,2.229,1.712,1.719],
  [3.715,1.981,1.519,1.529],
  [3.761,1.671,1.280,1.292],
  [3.805,1.249,.954,.97],
  [3.849,.78,.595,.61],
  [3.871,.32,.237,.254],
  [3.874,.015,.011,.013]
 ]
 sweep(profile,"pool",false,true)
 # Fore-and-aft seams and wing ribs are fitted to the curved roof.
 for j in [-1.,1.]:
  for a in [.480,1.036,1.521]:
   var front:=PackedVector3Array()
   var aft:=PackedVector3Array()
   for s in profile:
    if s[1]<.65:break
    var w:float=s[1]+.003-.226*cos(a)*smoothstep(.32,2.49,s[1])
    front.append(Vector3(j*w*sin(a),s[0]+.003,(s[2]*.84+.003)*cos(a)-STEM))
    aft.append(Vector3(j*(s[1]+.003)*sin(a),s[0]+.003,-(s[3]+.003)*cos(a)-AFT))
   m.tube(front,.010,"rim")
   m.tube(aft,.010,"rim")
  for d in [3.936,6.951,8.672]:
   var path:=PackedVector3Array()
   for s in profile:path.append(Vector3(j*(s[1]+.003),s[0]+.003,-d))
   m.tube(path,.012,"depth")
   if d<8.:
    m.tube(translate(path,Z*.019),.012,"brass")
  var rail:=PackedVector3Array([Vector3(j*.724,3.853,-2.445),Vector3(j*.724,3.853,-9.88)])
  m.tube(rail,.015,"depth")
 for i in 2:
  var j:=1 if i else -1
  for d in [4.96,8.06]:
   m.local(Vector3(j*1.354,3.799,-d),Basis(Z,-j*.106)*Basis(X,-HALF))
   m.box(Vector3.ZERO,Vector3(.86,1.669,.069),"depth",.211,.029,I,5)
   m.box(Z*.029,Vector3(.795,1.574,.059),"brass",.194,.021,I,5)
   m.box(Z*.061,Vector3(.727,1.51,.050),"sea",.176,.021,I,5)
   for k in 8:
    m.box(Vector3(0.,-.518+.148*k,.088),Vector3(.491,.080,.029),"depth",.041,.011)
    m.box(Vector3(0.,-.495+.148*k,.101),Vector3(.49,.074,.036),"pool",.035,.015,Basis(X,-.24))
   m.pop()

func mast()->void:
 var origin:=Vector3(-.217,4.189,-5.87)
 for s in [[-.373,-.209,.227,.209,"depth"],[-.209,-.174,.187,.17,"rim"],[-.174,-.029,.164,.137,"sea"],[-.033,.039,.143,.264,"depth"]]:
  m.rod(origin+Y*s[0],origin+Y*s[1],s[2],s[4],24,s[3])
 m.rod(origin-Y*.271,origin-Y*.244,.221,"brass",20)
 for s in [[.0,.082,.274,.246,"depth"],[.082,.10,.247,.241,"brass"],[.10,.157,.234,.198,"sea"],[.157,.19,.188,.161,"bronzite"],[.19,.237,.142,.107,"brass"],[.237,.321,.094,.071,"bronzite"],[.321,.435,.068,.046,"brass"],[.435,.482,.046,.018,"lightgold"]]:
  m.rod(origin+Y*s[0],origin+Y*s[1],s[2],s[4],24,s[3])
 var ring_path:=PackedVector3Array()
 for i in 32:
  var a:=TAU*i/32.
  ring_path.append(origin+Vector3(.145*cos(a),.317,.145*sin(a)))
 m.tube(ring_path,.012,"rim",true)
