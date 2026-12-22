# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Portable laboratory. Bake with the same pressed panels, brass, timber
## and glass as Reed, using godot --headless -s res://tools/pier03/camp/bake.gd.
const Workshop:=preload("../ferry/atelier.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const HALF:=PI*.5
const SIDES:=[-1.,1.]
const SAMPLES:=["water","sand","pollen"]
const OUTPUT:="res://assets/pier03/camp/lab.scn"

class Palette extends Workshop:
 const TONES:={"water":"56bbb7","sand":"de9760","pollen":"eed06e","canvas":"f2dfb6","selvedge":"36736b"}
 func use(key:String,shade:=1.) -> void:
  if not TONES.has(key):
   super.use(key,shade)
   return
  var cloth:=key in ["canvas","selvedge"]
  color=Color(TONES[key]).srgb_to_linear()*shade
  color.a=.75 if cloth else .875
  u=Vector2(.85,0) if cloth else Vector2(.35,.12)
  v=Vector2.ZERO if cloth else Vector2(.41,.51)
  b=skin

var m:=Palette.new()

func _initialize() -> void:
 var tent:=Node3D.new()
 tent.name="OrchardLab"
 frame()
 bench()
 antenna()
 m.finish(tent,"Equipment")
 canopy()
 m.finish(tent,"Canvas")
 for i in SAMPLES.size():
  var station:=Node3D.new()
  station.name="Sample%d"%i
  tent.add_child(station)
  sampler(i)
  m.finish(station,"Instrument")
 var triangles:=0
 for node in tent.find_children("*","",true,false):
  node.owner=tent
  if node is MeshInstance3D:triangles+=node.mesh.surface_get_array_index_len(0)/3
 var pack:=PackedScene.new()
 var result:=pack.pack(tent)
 if result==OK:result=ResourceSaver.save(pack,OUTPUT,ResourceSaver.FLAG_COMPRESS)
 if result!=OK:push_error(error_string(result))
 else:print("Echo field lab: ",triangles," near triangles")
 tent.free()
 quit(result)

func arch(u:float,z:float) -> Vector3:
 # The crown is pulled tight over three bows. The broad side bays sag
 # gently between ribs and the wind picks up the stitched lower hem.
 var x:=1.795*u
 var dip:=.051*pow(sin(PI*z/1.42),2.)
 var y:=2.243-.485*pow(absf(u),1.81)-dip*(.62+.38*absf(u))
 return Vector3(x,y,z)

func rib(z:float,from:=-1.,to:=1.) -> PackedVector3Array:
 var line:=PackedVector3Array()
 for i in 25:line.append(arch(lerpf(from,to,i/24.),z))
 return line

func canopy() -> void:
 for side:float in SIDES:
  for band:Array in [[.0,.047,"selvedge"],[.047,.775,"canvas"],[.775,.812,"awning"],[.812,.848,"canvas"],[.848,1.,"selvedge"]]:
   var skin:=[]
   for i in 15:skin.append(rib(lerpf(-1.49,1.49,i/14.),band[0]*side,band[1]*side))
   m.grid(skin,band[2],-side)
  var valance:=[]
  var roll:=PackedVector3Array()
  for k in 4:
   var row:=PackedVector3Array()
   var t:=k/3.
   for i in 49:
    var z:=lerpf(-1.49,1.49,i/48.)
    var curve:=pow(sin(PI*i/8.),2.)
    var at:=arch(side,z)+Vector3(.015*side*t*curve,-t*(.131+.076*curve),0.)
    row.append(at)
   valance.append(row)
  m.grid(valance,"selvedge",side)
  m.tube(valance[-1],.012,"tan")
  for i in 23:roll.append(arch(side,lerpf(-1.49,1.49,i/22.)))
  m.tube(roll,.017,"canvas")
  for end:float in SIDES:
   var seam:=rib(end*1.49,0.,side)
   var lip:=seam.duplicate()
   for i in lip.size():lip[i].y-=.083
   m.grid([seam,lip],"selvedge",-end*side)
   m.tube(lip,.013,"tan")
   m.tube(seam,.014,"canvas")
 for z:float in [-1.42,0.,1.42]:
  m.tube(rib(z),.015,"canvas")
 # Rolled side panels are held up by leather buckles.
 for side:float in SIDES:
  var p:=Vector3(side*1.638,1.63,0)
  m.rod(p-Z*1.31,p+Z*1.31,.085,"canvas",14)
  for d:float in [-1.11,-.04,1.11]:
   m.rod(p+Z*(d-.046),p+Z*(d+.046),.088,"leather",12)
   m.box(p+Vector3(.085*side,-.01,d),Vector3(.074,.102,.02),"brass",.018,.006,Basis(Y,side*HALF))
  for end:float in SIDES:m.rod(p+Z*1.294*end,p+Z*1.322*end,.053,"selvedge",12)

func frame() -> void:
 # A light sectional floor, set just above the grass at both campsites.
 for i in 12:
  var x:=(i-5.5)*.3
  m.box(Vector3(x,-.035,-.05),Vector3(.297,.1,3.12),"wood",.012,.006,Basis.IDENTITY,2,.84+.048*(3*i%7))
  for end:float in SIDES:m.rivet(Vector3(x,.016,-.05+end*1.44),Y,"bronzite",.017)
 for side:float in SIDES:
  m.box(Vector3(side*1.77,.013,-.05),Vector3(.055,.03,3.13),"brass",.012,.007)
  for z:float in [-1.37,1.37]:
   var p:=Vector3(side*1.72,0,z)
   m.rod(p,p+Y*1.762,.033,"brass",12)
   m.rod(p+Y*.066,p+Y*.63,.048,"sea",12)
   for y:float in [.041,.135,.624,1.477,1.716]:
    m.rod(p+Y*(y-.026),p+Y*(y+.026),.056,"rim",10)
   m.rod(p+Y*.016,p+Y*.069,.115,"border",12,.062)
   m.rod(p+Y*1.33,p+Vector3(-.391*side,1.876,0),.024,"brass")
   var hook:=p+Y*1.47+Vector3(-side*.24,0.,0.)
   m.rod(p+Y*1.492,hook,.019,"rim")
   m.rod(hook,hook-Y*.063,.055,"brass")
   m.rod(hook-Y*.067,hook-Y*.204,.045,"lit",12)
   m.rod(hook-Y*.209,hook-Y*.235,.062,"border",12)
  var peg:=Vector3(side*2.10,0,-1.78)
  m.rod(peg-Y*.035,peg+Y*.146,.022,"bronzite")
  m.rod(peg+Y*.108,Vector3(side*1.72,1.716,-1.37),.012,"tan")
 for z:float in [-1.37,0.,1.37]:
  var line:=rib(z)
  for i in line.size():line[i].y-=.047
  m.tube(line,.025,"rim",false,8)
 m.rod(Vector3(0,2.16,-1.402),Vector3(0,2.16,1.402),.037,"elder",10)
 # Rear hanging sign and the practical light that washes the workbench.
 var plaque:=Vector3(0,1.69,-1.36)
 for side:float in SIDES:
  var point:=plaque+X*1.041*side
  m.rod(point+Y*.093,point+Y*.342,.018,"brass")
  m.rod(point+Y*.123,point+Y*.263,.033,"leather")
  m.rivet(point+Z*.057,Z,"lightgold",.027)
 m.box(plaque,Vector3(2.4,.287,.076),"rim",.095,.026)
 m.box(plaque+Z*.027,Vector3(2.357,.245,.051),"depth",.079,.018)
 m.rim(plaque+Z*.056,Vector2(2.312,.19),.061,.007,"brass")
 var pendant:=Vector3(0,2.013,.596)
 for side:float in SIDES:m.rod(pendant+X*.36*side,pendant+Y*.145,.015,"brass")
 m.box(pendant,Vector3(1.073,.092,.192),"sea",.039,.018)
 m.box(pendant-Y*.045,Vector3(.963,.057,.123),"diffuser",.027,.016)

func antenna() -> void:
 var post:=Vector3(1.85,0,-1.08)
 m.rod(post,post+Y*2.34,.027,"brass",10,.016)
 for y:float in [.18,1.57,2.16,2.343]:
  m.rod(post+Y*(y-.028),post+Y*(y+.028),.036,"sea")
 m.rod(post+Y*2.364,post+Y*2.49,.018,"teal")
 for i in 2:
  var y:=2.094+i*.178
  var pitch:=Vector3(.424-i*.114,.064,0)
  m.rod(post+Y*y-pitch,post+Y*y+pitch,.016,"bronzite",8)
  for side:float in SIDES:m.rod(post+Y*y+pitch*.97*side,post+Y*y+pitch*1.05*side,.023,"brass")
 for i in 2:field_case(Vector3(1.39,.017+i*.357,-1.03),false)

func field_case(at:Vector3,on_table:bool) -> void:
 m.local(at)
 m.box(Y*.167,Vector3(.713,.317,.386),"sea",.054,.032)
 m.box(Y*.26,Vector3(.724,.023,.399),"bronzite",.009,.007)
 m.box(Y*.29,Vector3(.72,.075,.395),"pool",.032,.022)
 m.box(Y*.305,Vector3(.60,.048,.296),"sea",.022,.015)
 for y:float in [.049,.254]:
  m.box(Y*y,Vector3(.726,.018,.402),"rim",.009,.004)
 for side:float in SIDES:
  var x:=side*.251
  m.box(Vector3(x,.169,0),Vector3(.055,.331,.408),"leather",.021,.012)
  m.box(Vector3(x,.237,.207),Vector3(.087,.114,.027),"brass",.016,.01)
  m.box(Vector3(x,.217,.224),Vector3(.051,.049,.018),"bronzite",.012,.007)
  m.rivet(Vector3(x,.263,.225),Z,"lightgold",.011)
  for end:float in SIDES:
   m.box(Vector3(.323*side,.048,.173*end),Vector3(.08,.083,.067),"rim",.021,.013)
 var plate:=Vector3(0,.153,.198)
 m.box(plate,Vector3(.369,.117,.029),"brass",.025,.008)
 m.box(plate+Z*.016,Vector3(.345,.092,.017),"depth",.02,.006)
 var grasp:=Vector3(0,.328,0)
 var rise:=Y*.079 if on_table else Z*.093
 for side:float in SIDES:
  var joint:=grasp+X*.115*side
  m.rod(joint,joint+rise,.013,"brass")
 m.rod(grasp-X*.126+rise,grasp+X*.126+rise,.023,"elder")
 m.pop()

func bench() -> void:
 var work:=Vector3(0,.72,.65)
 m.box(work,Vector3(1.921,.085,.684),"elder",.032,.022)
 m.box(work-Y*.043,Vector3(1.914,.039,.662),"rim",.017,.009)
 m.box(work+Y*.039,Vector3(1.87,.016,.648),"chestnut",.008,.004)
 for side:float in SIDES:
  var x:=.787*side
  for end:float in SIDES:
   var ankle:=Vector3(x+.058*side,.035,.65+.253*end)
   m.rod(ankle,Vector3(x,.655,.65-.249*end),.03,"pool")
   m.rod(ankle-Y*.018,ankle+Y*.042,.04,"bronzite")
  m.rod(Vector3(x-.01,.341,.65),Vector3(x+.042,.341,.65),.049,"brass")
  m.box(Vector3(x,.641,.65),Vector3(.098,.065,.599),"border",.021,.013)
 m.rod(Vector3(-.79,.172,.65),Vector3(.79,.172,.65),.023,"brass")
 field_case(work+Vector3(-.42,.05,-.062),true)
 m.local(work+Vector3(.446,.048,-.034))
 reader()
 m.pop()
 var rack:=work+Vector3(-.687,.06,.239)
 m.box(rack,Vector3(.459,.035,.119),"border",.016,.009)
 for i in 3:
  var point:=rack+X*.14*(i-1)
  m.rod(point+Y*.012,point+Y*.032,.056,"brass")
  m.rod(point+Y*.032,point+Y*.152,.043,SAMPLES[i],12)
  m.rod(point+Y*.153,point+Y*.176,.047,"lightgold",12)
  m.rod(point+Y*.046,point+Y*.077,.044,"canvas",12)

func reader() -> void:
 m.box(Y*.064,Vector3(.649,.129,.43),"border",.044,.024)
 m.box(Y*.115,Vector3(.657,.031,.431),"brass",.014,.008)
 m.box(Y*.137,Vector3(.622,.029,.391),"sea",.013,.007)
 m.local(Vector3(-.093,.267,-.126),Basis(X,-.294))
 m.box(Vector3.ZERO,Vector3(.422,.297,.075),"sea",.052,.031)
 m.box(Z*.039,Vector3(.387,.262,.041),"rim",.038,.017)
 m.box(Z*.057,Vector3(.346,.224,.027),"lens",.026,.011)
 for i in 5:
  m.box(Vector3(0,.078-.039*i,.072),Vector3(.305,.002,.002),"pool")
 var graph:=PackedVector3Array()
 for i in 35:
  var x:=i/34.
  var trace:=.052*sin(26.*x)*(.56+.41*sin(12.*x))+.023*cos(x*8.)
  graph.append(Vector3(-.144+x*.285,trace,.075))
 m.tube(graph,.0037,"cool",false,5)
 m.pop()
 # Off-axis optical head and a ring of fasteners around the sample lens.
 var arm:=Vector3(.209,.152,-.111)
 m.rod(arm,arm+Y*.29,.027,"brass")
 m.rod(arm+Y*.241,arm+Y*.259+Z*.158,.036,"elder")
 var aperture:=arm+Y*.258+Z*.158
 m.rod(aperture,aperture-Y*.088,.065,"sea",16,.04)
 m.rod(aperture-Y*.088,aperture-Y*.112,.043,"brass",16)
 m.rod(aperture-Y*.112,aperture-Y*.123,.032,"cool",14)
 var plate:=arm+Z*.158
 m.rod(plate,plate+Y*.018,.091,"rim",16)
 m.rod(plate+Y*.019,plate+Y*.023,.065,"water",16)
 for i in 4:
  var point:=Vector3(-.249+.091*i,.15,.123)
  m.rod(point,point+Y*.025,.027,"steel")
  m.rod(point+Y*.025,point+Y*.034,.021,"teal" if i==1 else "brass")
 for i in 6:
  var x:=.058*(i-2.5)
  m.box(Vector3(x,.066,.219),Vector3(.029,.012,.016),"cool" if i<4 else "rim",.006)

func sampler(kind:int) -> void:
 var paint:String=SAMPLES[kind]
 for i in 3:
  var direction:=Z.rotated(Y,i*TAU/3.)
  var toe:=direction*.214
  m.rod(toe,toe+Y*.042,.05,"bronzite",10)
  m.rod(toe+Y*.034,Y*.32,.023,"brass")
  m.rod(toe+Y*.034,toe*.58+Y*.155,.029,"pool")
 m.rod(Y*.115,Y*.382,.06,"sea")
 m.rod(Y*.16,Y*.19,.073,paint)
 m.box(Y*.391,Vector3(.464,.081,.34),"depth",.034,.018)
 m.box(Y*.423,Vector3(.456,.022,.333),"brass",.01,.006)
 m.rod(Y*.436,Y*.455,.128,"border",16)
 m.rod(Y*.456,Y*.474,.107,"brass",16)
 # The focus centre is still 57 cm above each original tripod foot.
 m.rod(Y*.475,Y*.682,.089,"glass",20)
 m.rod(Y*.684,Y*.712,.105,"rim",16)
 m.rod(Y*.713,Y*.735,.079,"sea",16)
 m.rod(Y*.735,Y*.746,.053,paint,16)
 if kind==0:
  m.rod(Y*.474,Y*.60,.085,paint,20)
  m.rod(Y*.60,Y*.609,.085,"cool",20)
  for i in 3:
   m.rod(Vector3(.039,.596+i*.016,.073),Vector3(.063,.596+i*.016,.072),.003,"canvas",5)
 elif kind==1:
  for i in 5:
   m.rod(Y*(.474+.028*i),Y*(.502+.028*i),.082,"sand" if i%2==0 else "tan",16)
  m.rod(Y*.605,Y*.662,.082,"sand",16,.011)
 else:
  m.rod(Y*.478,Y*.574,.01,"leaf")
  for i in 7:
   var out:=Z.rotated(Y,i*TAU/7.)
   m.rod(Y*.582+out*.009,Y*.61+out*.066,.022,"pollen",8,.012)
  m.rod(Y*.589,Y*.627,.035,"honey",12)
 for side:float in SIDES:
  m.rod(Vector3(side*.178,.41,-.092),Vector3(side*.178,.86,-.092),.013,"rim")
  m.rivet(Vector3(.176*side,.392,.172),Z,paint,.018)
 var plaque:=Vector3(0,.89,-.065)
 m.box(plaque,Vector3(.755,.143,.067),"rim",.052,.026)
 for side:float in SIDES:
  m.box(plaque+Z*.032*side,Vector3(.72,.117,.036),"depth",.041,.014)
  m.rivet(plaque+Vector3(.328*side,0,.052),Z,paint,.018)
