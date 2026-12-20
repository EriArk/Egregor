# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## West pastures, Ember Isle. The district clock owns all goods. A feeding
## bell brings a herd to the rail for observation and never issues cargo.
const Plan=preload("res://scripts/ranch_plan.gd")
const Herd=preload("res://scripts/ranch_herd.gd")
const Flora=preload("res://scripts/shore_ecology.gd")
const Worker=preload("res://scripts/shift_worker.gd")
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const RUST:="b04a35"
const APPLE:="dc7652"
const MINT:="44887f"
const JADE:="235858"
const LIME:="99e4dc"
const PINE:="603d37"
const CEDAR:="ac643f"
const OAT:="e7b567"
const FLAX:="f4d595"
const IRIS:="88618a"
const TIN:="91b7bd"
const LIGHT:="ffda94"
const HALL:=Vector3(-55,Plan.TOP,22)
const ACTIONS:=["call_dairy","call_fleece","dairy_exchange"]
var bounds:Array[AABB]=[]
var crew:Array=[]
var flocks:Array[Herd]=[]
var bells:Array[Node3D]=[]
var bales:Array[Node3D]=[]
var feed:Array[Node3D]=[]
var blades:Node3D
var spindle:Node3D
var dispatch:Label3D
var shift:Label3D
var active:=false
var update_at:=-1
var supplied:=true
var clock:=0.
var foliage:=Flora.new()
var rng:=RandomNumberGenerator.new()

func obstacle(p:Vector3,s:Vector3) -> void:
 bounds.append(AABB(p-s*.5,s))

func oval(p:Vector3,r:Vector3,tint:String,roll:=0.) -> void:
 kit.round_part(Transform3D(Basis(Z,roll).scaled_local(r),p),tint,true)

func bar(a:Vector3,b:Vector3,w:float,d:float,tint:String) -> void:
 var dir:=b-a
 var frame:=Transform3D(Basis(Quaternion(U,dir.normalized())),(a+b)*.5)
 kit.part(frame,Vector3.ZERO,Vector3(w,dir.length(),d),tint)

func placard(art:ShipInterior,p:Vector3,w:float,caption:String,size:=40) -> Label3D:
 box(p,Vector3(w,.475,.099),JADE)
 for y in [-.237,.237]:box(p+U*y,Vector3(w+.062,.043,.114),OAT)
 art.label(parent,caption,p+U*.008+Z*.055,0.,size,Color(CREAM))
 var title:Label3D=parent.get_child(-1);title.visibility_range_end=50.
 return title

func worker(post:String,at:Vector3,distance:float,outfit:String,tint:String,yaw:=0.) -> void:
 var actor:=Worker.new()
 actor.place(parent,at,distance,outfit,Color(tint),crew.size()*5.15,"ranch/stand/"+post)
 actor.rotation.y=yaw;crew.append(actor)

func ground(layer:int) -> void:
 var pen:=SurfaceTool.new();pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 var faces:=PackedVector3Array()
 # Surface laid on the shoulder of the west spur. Taper out to the port apron.
 var start:=Plan.AREA.position
 # Adjacent triangles sample the same grade up to six times per corner.
 var cells:=Vector2i(40,33)
 var stride:=cells.y+1
 var points:=PackedVector3Array()
 var normals:=PackedVector3Array()
 for i in cells.x+1:
  for j in stride:
   var point:=Plan.foot(start.x+i,start.y+j)
   points.append(point)
   normals.append(Vector3(Plan.grade(point.x-.5,point.z)-Plan.grade(point.x+.5,point.z),1.,
    Plan.grade(point.x,point.z-.5)-Plan.grade(point.x,point.z+.5)).normalized())
 for i in cells.x:
  for j in cells.y:
   var x:=start.x+i;var z:=start.y+j
   if x>=-38. and (z<44. or z>48.):continue
   var lane:=absf(x+.5-Plan.LANE)
   var turf:=Color("8b994d").lerp(Color("adb752"),.5+.24*sin(x+z*.74)+.21*cos(x*.65-z))
   if z<27.:turf=Color("ad7653").lerp(turf,.2)
   if (lane<2. and z>=25.) or (x>=Plan.LANE-2. and z>=44. and z<48.):
    turf=Color("cd9a67").lightened(.04*sin(x*z))
   elif lane<3. or (z>=43. and x>Plan.LANE-3.):turf=turf.lerp(Color("d7ac69"),.57)
   var k:=i*stride+j
   for index:int in [k,k+stride,k+stride+1,k,k+stride+1,k+1]:
    pen.set_color(turf);pen.set_normal(normals[index])
    pen.add_vertex(points[index]);faces.append(points[index])
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true;mat.roughness=1.
 pen.set_material(mat);pen.index()
 var lawn:=MeshInstance3D.new();lawn.mesh=pen.commit();parent.add_child(lawn)
 var earth:=StaticBody3D.new();earth.collision_layer=layer;earth.collision_mask=0
 var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(faces)
 var collision:=CollisionShape3D.new();collision.shape=shape;earth.add_child(collision)
 lawn.add_child(earth)
 for i in 2:
  var side:float=1.-2.*i
  for j in 34:
   var at:=Plan.foot(Plan.LANE+side*2.04,27.5+j*.48)
   box(at+U*.035,Vector3(.193,.117,.408),["bd7046","d98a50","e3975b"][j%3],0.,.158)
  for j in 17:
   var p:=Plan.foot(Plan.LANE+side*1.21,27.5+j)
   box(p+U*.014,Vector3(.132,.04,.914),OAT,0.,.157)
 for i in 24:
  var at:=Plan.foot(-53.6+i*.8,47.88)
  box(at+U*.027,Vector3(.728,.097,.18),CEDAR)
 for i in 45:
  var at:=Plan.foot(rng.randf_range(-56.,-54.),rng.randf_range(28.,44.))
  oval(at,Vector3(rng.randf_range(.119,.35),.036,.136),"dca770")

func fence(a:Vector3,b:Vector3,count:int,feeding:=false) -> void:
 var previous:=a
 for j in count+1:
  var f:=a.lerp(b,j/float(count))
  var p:=Plan.foot(f.x,f.z)
  var height:=.51 if feeding else .939
  box(p+U*(height*.5),Vector3(.133,height+.05,.132),PINE)
  box(p+U*height,Vector3(.164,.103,.167),FLAX)
  if j>0:
   for y:float in ([.175,.342] if feeding else [.278,.721]):
    bar(previous+U*y,p+U*y,.08,.074,CEDAR if y<.3 else FLAX)
  previous=p
 # Low rails are transparent to the scanner ray above the bottom plank.
 var middle:=(a+b)*.5
 var high:=.35 if feeding else .77
 var along:=b-a
 if absf(along.z)<.1:
  solid(middle+U*.32,Vector3(absf(along.x),.77,.116))
 else:
  var frame:=Transform3D(Basis(X,atan2(-along.y,along.z)),middle+U*(high*.46))
  kit.collision(frame,Vector3(.135,high,along.length()))

func pasture(art:ShipInterior,index:int) -> void:
 var side:=1. if index==0 else -1.
 var rail:=Plan.LANE+side*Plan.FENCE
 var far:=Plan.LANE+side*15.22
 for x in [rail,far]:
  fence(Plan.foot(x,Plan.PEN_TOP),Plan.foot(x,Plan.PEN_END),8,x==rail)
 for z in [Plan.PEN_TOP,Plan.PEN_END]:
  fence(Plan.foot(rail,z),Plan.foot(far,z),7)
 for i in 735:
  var x:=rail+side*rng.randf_range(.19,12.92)
  var z:=rng.randf_range(27.9,43.48)
  var size:=rng.randf_range(.55,1.27)
  var kind:="grass"
  if i%7==0:kind="spike"
  if i%12==0:kind="flower"
  var tint:=Color("9db958").lerp(Color("edd06a"),rng.randf())
  if kind=="flower":tint=Color("fff1bb") if index else Color("ff9750")
  if kind=="spike":tint=Color("f5c359")
  if absf(x-far)<1.2 or z>42.4 or z<29.:size*=1.57
  if absf(x-rail)<1.6:size*=.42
  foliage.add(kind,Plan.foot(x,z),Vector3(.67,.49,.66)*size,tint,rng.randf()*TAU)
 for i in 16:
  var p:=Plan.foot(rail-side*.41,28.5+i*.892)
  if absf(p.z-Plan.BELL_Z)<1.32:continue
  foliage.add("shrub",p,Vector3(.58,.34,.82),Color("759649"),i*.6)
  foliage.add("flower",p+X*.12,Vector3(.56,.34,.51),Color("ffcf69"),i*.7)
 # Four legs, slatted hay rack and a brass bell under a striped canopy.
 var post:=Plan.bell(index)-U*1.11
 for j in [-1.,1.]:
  var p:=Plan.foot(rail,post.z+j*.69)
  box(p+U*.922,Vector3(.131,1.986,.141),PINE)
  box(p+U*1.65,Vector3(.171,.093,.191),OAT)
 box(post+U*1.768,Vector3(.45,.158,1.71),CEDAR)
 for j in 7:
  box(post+Vector3(0,1.921,(j-3)*.257),Vector3(1.,.137,.25),CREAM if j%2 else (MINT if not index else RUST),side*.24)
 var bell:=Node3D.new();parent.add_child(bell);bells.append(bell);bell.position=post+U*1.69-X*side*.23
 var saved:=kit;kit=Settlement.new();kit.body.free()
 pipe(Vector3.ZERO,-U*.36,.023,PINE)
 for j in 6:
  pipe(-U*(.31+.047*j),-U*(.36+.047*j),.104+.0039*j*j,BRASS)
 oval(-U*.62,Vector3(.062,.085,.062),PINE)
 kit.flush(bell,art,57.)
 var rack:=Plan.foot(rail+side*.314,35.5)
 kit=Settlement.new();kit.body.free()
 var meal:=Node3D.new();parent.add_child(meal);feed.append(meal);meal.position=rack
 for j in 24:
  box(Vector3(0,.284-(j-11.5)*.52*.16,(j-11.5)*.52),Vector3(.343,.138,.51),OAT if j%2 else "e4bb62",0.,.16)
 kit.flush(meal,art,68.);kit=saved
 for s:float in [-1.,1.]:
  box(rack+X*s*.215+U*.194,Vector3(.069,.226,12.54),TEAK,0.,.159)
 for j in 12:
  box(rack+Vector3(0,.171-.172*j+11.*.086,j*1.075-5.91),Vector3(.578,.324,.113),PINE,0.,.159)
 var herd:=Herd.new();parent.add_child(herd);herd.build(index);flocks.append(herd)

func shelter(art:ShipInterior,index:int) -> void:
 var side:=1. if not index else -1.
 var base:=HALL+X*side*9.81+Z*.85
 var paint:=MINT if not index else RUST
 var beam_color:=FLAX if not index else OAT
 for end:float in [-1.,1.]:
  var edge:=base+X*end*3.61
  for z:float in [-2.72,2.72]:
   var at:=edge+Z*z
   box(at+U*1.39,Vector3(.203,2.83,.19),PINE)
   bar(at+U*1.93,at-X*end*.77+U*2.7,.133,.142,beam_color)
   box(at+U*.426,Vector3(.286,.81,.287),paint)
   lantern(at+U*1.63+Z*.181)
  var tangent:=Vector3(1.96,-.614*end,0.)
  var center:=base+U*3.322+X*end*1.93
  box(center,Vector3(4.18,.166,6.73),paint,-end*.304)
  for j in 10:
   box(center+U*.114+Z*(j-4.5)*.701,Vector3(4.14,.059,.074),beam_color,-end*.304)
  for z in [-3.35,3.35]:
   bar(center+Z*z-tangent,center+Z*z+tangent,.163,.157,CREAM)
 box(base+U*2.67+Z*2.722,Vector3(7.34,.245,.17),PINE)
 box(base+U*1.22-Z*2.722,Vector3(7.35,2.44,.19),CEDAR)
 box(base+U*.139,Vector3(7.34,.269,5.6),INK)
 solid(base+U*1.46,Vector3(7.39,2.94,5.63))
 obstacle(base+U*1.96,Vector3(7.94,3.94,6.68))
 placard(art,base+Vector3(0,2.529,2.97),3.89,"01   /   DAIRY" if not index else "02   /   WOOL")
 for i in 7:
  box(base+Vector3(i-3.,1.49,-2.526),Vector3(.962,1.24,.067),JADE)
  for j in range(1,4):box(base+Vector3(i-3.,.89+.302*j,-2.45),Vector3(.92,.059,.072),MINT)
 if not index:
  for i in 3:
   var p:=base+Vector3(-1.93+1.93*i,.27,-.54)
   drum(p,.799,1.54,TIN)
   oval(p+U*1.54,Vector3(.813,.448,.81),"bad2ce")
   pipe(p+U*1.81,p+U*2.19,.105,BRASS)
   box(p+U*.77+Z*.816,Vector3(.207,1.19,.123),JADE)
   for j in 5:box(p+Vector3(0,.359+j*.203,.891),Vector3(.146,.112,.039),LIME if j<4 else CREAM)
  pipe(base+Vector3(-2.3,2.468,-.54),base+Vector3(2.3,2.468,-.54),.087,BRASS)
  for j in 9:can(base+Vector3(-2.61+j*.648,.27,1.63))
 else:
  for i in 3:
   for j in 3-i:
    bale(base+Vector3(-2.93+j*1.04+i*.52,.27+i*.769,1.42))
  var axle:=base+Vector3(1.91,1.36,1.15)
  box(axle-U,Vector3(2.19,.29,1.49),PINE)
  for s:float in [-1.,1.]:
   bar(axle-U*.94+Z*s*.48,axle+Z*s*.48,.164,.188,CEDAR)
  pipe(axle-Z*.59,axle+Z*1.035,.121,BRASS)
  var saved:=kit;kit=Settlement.new();kit.body.free()
  spindle=Node3D.new();parent.add_child(spindle);spindle.position=axle+Z*.785
  for j in 14:
   var v:=X.rotated(Z,j*TAU/14.)
   pipe(v*.81,v.rotated(Z,TAU/14.)*.81,.067,TEAK)
   if j%2==0:pipe(Vector3.ZERO,v*.816,.047,OAT)
  pipe(Z*.162,Z*.264,.187,CREAM)
  pipe(X*.527,X*.527+Z*.151,.061,MINT)
  kit.flush(spindle,art,91.);kit=saved

func can(p:Vector3) -> void:
 drum(p,.21,.483,TIN);drum(p+U*.481,.143,.142,CREAM)
 for s:float in [-1.,1.]:pipe(p+X*.231*s+U*.326,p+X*.231*s+U*.502,.034,BRASS)

func bale(p:Vector3) -> void:
 box(p+U*.388,Vector3(.951,.724,.878),CREAM)
 for s:float in [-1.,1.]:
  box(p+U*.388+X*s*.236,Vector3(.069,.746,.904),RUST)
 for j in 4:
  for k in 3:oval(p+Vector3((j-1.5)*.21,.185+k*.211,.423),Vector3(.121,.122,.088),"fff0d4")

func hall(art:ShipInterior) -> void:
 var p:=HALL
 solid(p+U*1.42,Vector3(11.98,2.85,7.52))
 obstacle(p+U*3.62,Vector3(12.86,7.29,8.53))
 box(p+U*1.87,Vector3(11.96,3.74,7.46),RUST)
 box(p+U*.405,Vector3(12.17,.798,7.76),JADE)
 for j in 40:
  box(p+Vector3((j-19.5)*.297,2.24,3.77),Vector3(.046,3.06,.098),APPLE)
 for s:float in [-1.,1.]:
  var face:=p+X*s*4.15+Z*3.842
  box(face+U*1.81,Vector3(2.216,3.56,.119),PINE)
  box(face+U*2.429,Vector3(2.042,1.856,.12),JADE)
  for j in 4:
   for k in 3:
    box(face+Vector3((j-1.5)*.466,1.913+.55*k,.091),Vector3(.39,.479,.084),LIGHT if k==0 else OAT)
  for d:float in [-1.,1.]:
   bar(face+Vector3(d*.95,.32,.103),face+Vector3(-d*.95,1.46,.103),.131,.101,FLAX)
   box(face+U*1.87+X*1.106*d+Z*.116,Vector3(.112,3.74,.12),CREAM)
  for j in 4:box(face+U*(.277+j*1.125)+Z*.089,Vector3(2.24,.097,.19),FLAX)
  lantern(face+X*s*1.36+U*2.37)
  Settlement.porch(parent,face+X*s*1.36+U*2.27+Z*.39)
 # Build a curved gambrel roof and a boarded gable from matching sections.
 for i in 19:
  var angle:=i*PI/19.
  var a:=Vector3(6.402*cos(angle),3.49+3.71*sin(angle),0)
  var b:=Vector3(6.402*cos(angle+PI/19.),3.49+3.71*sin(angle+PI/19.),0)
  var center:=(a+b)*.5
  var span:=b-a
  var slope:=atan2(span.y,span.x)
  box(p+center,Vector3(span.length()+.059,.19,8.604),JADE if i%4<2 else "316967",slope)
  for j in 7:
   box(p+center+Z*(j-3)*1.39,Vector3(span.length()+.095,.259,.093),MINT,slope)
  bar(p+a+Z*4.272,p+b+Z*4.272,.216,.205,FLAX)
  var height:=center.y-3.59
  if height>0:box(p+Vector3(center.x,3.59+height*.5,0),Vector3(absf(span.x)+.012,height,7.468),RUST if i%2 else "bc5439")
 var face:=p+Z*3.89
 box(face+U*3.79,Vector3(12.21,.21,.248),CREAM)
 for s:float in [-1.,1.]:
  bar(face+X*s*4.79+U*3.9,face+U*6.941,.15,.138,FLAX)
 pipe(face+U*5.55-Z*.237,face+U*5.55+Z*.112,.969,FLAX)
 pipe(face+U*5.55+Z*.112,face+U*5.55+Z*.203,.835,JADE)
 for j in 9:
  var dir:=U.rotated(Z,j*TAU/9.)
  pipe(face+U*5.55+Z*.223+dir*.399,face+U*5.55+Z*.223+dir*.72,.042,OAT)
 pipe(face+U*5.55+Z*.21,face+U*5.55+Z*.266,.312,LIGHT)
 placard(art,face+U*3.842+Z*.397,5.04,"EMBER HILL   /   RANCH",54)
 # The loading window faces the lane. Both products share the port's hold.
 var counter:=p+Z*4.52
 box(counter+U*1.34-Z*.53,Vector3(5.29,2.68,.26),INK)
 box(counter+U*.108,Vector3(5.34,.22,1.55),PINE)
 box(counter+U*.433+Z*.339,Vector3(5.279,.672,.379),MINT)
 box(counter+U*.765+Z*.339,Vector3(5.48,.099,.42),CREAM)
 solid(counter+U*.409,Vector3(5.34,.818,1.39))
 for s:float in [-1.,1.]:
  box(counter+U*1.357+X*s*2.563,Vector3(.148,2.71,.18),OAT)
  lantern(counter+U*1.258+X*s*2.57+Z*.195)
 for j in 19:
  var tint:=FLAX if j%2 else RUST
  box(counter+U*2.396+X*(j-9)*.308,Vector3(.303,.106,2.18),tint,0.,.234)
  box(counter+U*2.103+X*(j-9)*.308+Z*1.042,Vector3(.303,.242,.123),tint)
 dispatch=placard(art,counter+Vector3(-1.291,2.628,.782),3.37,"MILK & WOOL",39)
 shift=placard(art,counter+Vector3(1.698,2.628,.782),2.394,"DAIRY",37)
 preload("res://scripts/scan_target.gd").attach(parent,"ember-dairy",counter+U*2.63+Z*.87)
 for j in 8:box(counter+Vector3((j-3.5)*.608,.442,.554),Vector3(.073,.602,.057),JADE)
 # A low staff riser keeps the standard resident scale in the service window.
 box(counter+Vector3(0,.32,-.21),Vector3(3.53,.29,.57),CEDAR)
 worker("counter",counter+Vector3(0,.465,-.21),1.01,"Kimono_Female",MINT,PI)
 for side:float in [-1.,1.]:
  var shelf:=counter+Vector3(side*1.853,0,-.116)
  for row in 3:
   var rack:=shelf+U*(.819+row*.393)
   box(rack,Vector3(1.04,.058,.379),TEAK)
   for n in 4:
    var item:=rack+X*(n-1.5)*.234
    if side>0:
     pipe(item+U*.038,item+U*.25,.082,CREAM)
     pipe(item+U*.25,item+U*.31,.053,MINT if n%2 else BRASS)
    else:oval(item+U*.158,Vector3(.113,.127,.121),[OAT,CREAM,MINT,APPLE][(n+row)%4])
  lantern(shelf+U*1.822+Z*.333+X*side*.505)
 box(counter+Vector3(0,2.031,-.15),Vector3(3.45,.064,.379),LIGHT)
 for i in 3:
  var group:=Node3D.new();parent.add_child(group);bales.append(group)
  group.position=HALL+Vector3(0,0,4.485)
  var saved:=kit;kit=Settlement.new();kit.body.free()
  can(Vector3(3.08+i*.632,0,0))
  bale(Vector3(-3.21-i*1.053,0,0))
  kit.flush(group,art,76.);kit=saved

func wind_pump(art:ShipInterior) -> void:
 var foot:=Plan.foot(-42.23,28.09)
 var axle:=foot+Vector3(0,6.52,.78)
 for s:float in [-1.,1.]:
  for d:float in [-1.,1.]:
   var at:=foot+Vector3(s*1.183,0,d*1.097)
   var peak:=foot+Vector3(s*.263,6.54,d*.267)
   bar(at,peak,.167,.17,JADE)
   for i in 3:
    var a:=at.lerp(peak,i*.311)
    var b:=at.lerp(peak,(i+1)*.311)
    b.x=2.*foot.x-b.x
    bar(a,b,.097,.102,OAT)
 for j in 3:box(foot+U*(2.021+j*2.01),Vector3(2.04-j*.52,.099,2.04-j*.52),CEDAR)
 pipe(axle-Z*1.19,axle,.172,INK)
 solid(foot+U*1.367,Vector3(2.06,3.52,2.11))
 obstacle(foot+U*4.66,Vector3(5.76,9.4,2.7))
 var saved:=kit;kit=Settlement.new();kit.body.free()
 blades=Node3D.new();parent.add_child(blades);blades.position=axle
 for j in 12:
  var angle:=TAU*j/12.
  var arm:=X.rotated(Z,angle)
  pipe(arm*.3,arm*2.61,.042,OAT)
  pipe(arm*1.22,arm.rotated(Z,TAU/12.)*1.22,.048,PINE)
  box(arm*1.977+Z*.03,Vector3(1.43,.57,.136),FLAX,angle,-.197)
  box(arm*2.6+Z*.037,Vector3(.264,.576,.142),RUST,angle,-.197)
 pipe(-Z*.159,Z*.139,.478,RUST)
 pipe(Z*.144,Z*.241,.272,LIGHT)
 kit.flush(blades,art,139.);kit=saved
 var tank:=HALL+Vector3(-12.3,0,-3.59)
 drum(tank,1.78,6.35,TIN)
 for j in 16:
  var v:=X.rotated(U,j*TAU/16.)*1.776
  pipe(tank+v,tank+v+U*6.31,.046,IRON)
 oval(tank+U*6.36,Vector3(1.85,.814,1.85),RUST)
 for y in [.31,4.98,6.22]:pipe(tank+U*y,tank+U*(y+.184),1.85,OAT)
 solid(tank+U*3.172,Vector3(3.51,6.36,3.51))
 obstacle(tank+U*3.56,Vector3(3.7,7.12,3.7))

func grove(p:Vector3,s:float) -> void:
 var fork:=p+U*1.98*s
 pipe(p-U*.25,fork,.212*s,PINE)
 for i in 6:
  var angle:=i*2.38
  var crown:=fork+Vector3(cos(angle),.42+i*.217,sin(angle))*s
  pipe(fork-U*.64*s,crown,.112*s,CEDAR)
  var tint:=Color(["b24228","de6427","cb5722","ee903c","f3aa3d","ffc454"][i])
  foliage.add("crown",crown,Vector3(1.34,1.18,1.34)*s,tint,angle)
  foliage.add("crown",crown+U*.59*s,Vector3(.97,.73,.97)*s,tint.lerp(Color(OAT),.32),angle+.71)
 solid(p+U*s,Vector3(.38,2.12*s,.38))
 obstacle(p+U*s*2.37,Vector3(4.*s,4.86*s,4.1*s))

func assembly(node:Node3D,art:ShipInterior,layer:int) -> Array[Callable]:
 parent.name="EmberHill";node.add_child(parent)
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 rng.seed=292914
 return [ground.bind(layer),hall.bind(art),wind_pump.bind(art),
  build_pasture.bind(art,0),build_pasture.bind(art,1),finish_hill.bind(art)]

func build_pasture(art:ShipInterior,index:int) -> void:
 pasture(art,index);shelter(art,index)

func finish_hill(art:ShipInterior) -> void:
 for x:float in [-71.33,-39.67]:
  for z:float in [21.44,32.,39.,46.7]:grove(Plan.foot(x,z),rng.randf_range(.89,1.26))
 for x:float in [-62.6,-59.72,-48.44,-47.42]:
  grove(Plan.foot(x,48.65),rng.randf_range(.71,1.31))
 for i in 180:
  var x:=rng.randf_range(-72.,-57.55);var z:=rng.randf_range(44.,49.)
  var tint:=Color("6d994a").lerp(Color("d9aa42"),rng.randf())
  foliage.add("spike" if i%3==0 else "grass",Plan.foot(x,z),Vector3(.98,.94,.83),tint,i*.51)
 for side:float in [-1.,1.]:
  var base:=Plan.GATE+X*side*2.85-Z*2.48
  box(base+U*1.68,Vector3(.268,3.36,.286),PINE)
  box(base+U*.59,Vector3(.397,1.19,.388),JADE)
  bar(base+U*2.28,base+U*3.18-X*side*.877,.123,.12,OAT)
  lantern(base+U*2.23+Z*.196)
  Settlement.porch(parent,base+U*2.14+Z*.36)
  solid(base+U*1.68,Vector3(.27,3.36,.28))
  placard(art,base+Vector3(side*1.52,1.51,.024),2.677,"CINDERHORNS" if side>0 else "RILLWOOLS",39)
  box(base+Vector3(side*2.81,.771,0),Vector3(.12,1.55,.12),PINE)
 box(Plan.GATE+Vector3(0,3.236,-2.48),Vector3(6.48,.195,.35),TEAK)
 placard(art,Plan.GATE+Vector3(0,3.041,-2.237),4.39,"EMBER HILL",52)
 obstacle(Plan.GATE+Vector3(0,1.72,-2.48),Vector3(6.5,3.54,.55))
 worker("herder",Plan.foot(-62.69,26.83),1.51,"Casual_Female",IRIS)
 worker("steward",Plan.foot(-46.13,26.66),1.27,"OldClassy_Male",MINT)
 foliage.flush(parent,true);kit.flush(parent,art,165.,true);kit.batches.clear()
 for flock in flocks:flock.visible=false

func duty(near:bool) -> void:
 if active==near:return
 active=near
 for actor in crew:actor.duty(active)
 for flock in flocks:flock.visible=active

func tick(world,site:int,near:bool,delta:float) -> void:
 duty(near)
 if not active:return
 clock=world.now+world.fraction
 blades.rotation.z=-clock*.51
 for actor in crew:actor.step(clock)
 for i in 2:
  var flock:=flocks[i]
  flock.step(clock,delta)
  var elapsed:=clock+Herd.FEED_TIME-flock.call_end
  bells[i].rotation.z=sin(elapsed*16.)*.72*exp(-elapsed*2.8) if elapsed>=0. and elapsed<2. else 0.
  feed[i].position.y=Plan.grade(-55.,35.5)+(.061 if flock.call_end>clock else -.055)
 if supplied:spindle.rotation.z+=delta*2.45
 if world.now==update_at:return
 update_at=world.now
 var district:Dictionary=world.districts[site]
 var stock:Array=world.ports[str(site)].stock
 var free:=maxi(0,stock[district.output]-world.reserved_exports(site,district.output))
 supplied=stock[district.need]-world.reserved_exports(site,district.need)>=world.League.shift_cost(district)
 dispatch.text="MILK & WOOL   /   %d READY"%free
 shift.text="PACKING" if supplied else "LOW SUPPLIES"
 for i in bales.size():bales[i].visible=free>i*world.LOT

func target(action:String) -> Vector3:
 return parent.to_global(Plan.COUNTER if action=="dairy_exchange" else Plan.bell(Plan.CALL.find(action)))

func nearby(at:Vector3) -> String:
 var local:=parent.to_local(at)
 if local.distance_to(Plan.COUNTER)<1.66:return "dairy_exchange"
 for i in 2:
  if local.distance_to(Plan.bell(i))<1.99 and absf(local.x-Plan.LANE)<Plan.FENCE:return Plan.CALL[i]
 return ""

func caption(action:String) -> String:
 if action=="dairy_exchange":return "Milk & wool · Local cargo"
 var i:=Plan.CALL.find(action)
 if flocks[i].call_end>clock:return "Send back to pasture"
 return "Call Rillwools" if i else "Call Cinderhorns"

func ring(home,action:String,confirmed:=false) -> void:
 var i:=Plan.CALL.find(action)
 var shore=home.region_session.shore
 if not confirmed and shore.lead and shore.site==home.flight.ranch_berth:
  shore.bell=[int(shore.bell[0])+1,i]
  return
 if flocks[i].call_end>clock:flocks[i].call_end=-1.
 else:flocks[i].summon(clock)
 home.sound.cue("ping",-5.,1.34 if i else .92)
