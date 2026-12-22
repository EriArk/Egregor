# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## The movable roof, trunnions and tube share a single azimuth bearing.
const Plan=preload("res://scripts/table_plan.gd")
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const BLUE:="253354"
const IRIS:="555ab4"
const JADE:="127576"
const GOLD:="f3bb5e"
const WHITE:="f3e6d4"
const DUSK:="974d85"
const AZURE:="99e4dc"
const HONEY:="ffda94"
const PAVING:="a08078"
var artist:ShipInterior
var trail:=Plan.new()
var bounds:Array[AABB]=[]
var azimuth:=Node3D.new()
var evening:=Node3D.new()
var rng:=RandomNumberGenerator.new()

func oval(p:Vector3,r:Vector3,color:String,axes:=Basis.IDENTITY) -> void:
 kit.round_part(Transform3D(axes.scaled_local(r),p),color,true)

func hull(p:Vector3,extent:Vector3) -> void:
 bounds.append(AABB(p-extent*.5,extent))

func block(p:Vector3,extent:Vector3,color:String) -> void:
 box(p,extent,color);solid(p,extent)

func plaque(at:Vector3,yaw:float,width:float,caption:String,size:int,tint:=BLUE) -> Label3D:
 var f:=Transform3D(Basis(U,yaw),at)
 kit.part(f,Vector3.ZERO,Vector3(width,.548,.106),tint)
 for sign_y in [-1.,1.]:kit.part(f,U*.266*sign_y,Vector3(width+.044,.039,.145),GOLD)
 artist.label(parent,caption,f*(Z*.06),yaw,size,Color(CREAM))
 var label:Label3D=parent.get_child(-1)
 label.visibility_range_end=44.
 return label

func halo(p:Vector3,axis:Vector3,r:float,thickness:float,tint:String,n:=28) -> void:
 var ray:=Z if absf(axis.y)>.8 else U
 var a:=p+ray*r
 for i in range(1,n+1):
  var b:=p+ray.rotated(axis,TAU*i/n)*r
  pipe(a,b,thickness,tint);a=b

func light_at(p:Vector3,tint:String,r:float) -> void:
 var bulb:=OmniLight3D.new()
 bulb.position=p;bulb.light_color=Color(tint);bulb.light_energy=1.7
 bulb.omni_range=r;bulb.distance_fade_enabled=true;bulb.distance_fade_begin=32.
 evening.add_child(bulb)

func bearing() -> void:
 var p:=Plan.DOME
 hull(p+U*6.,Vector3(13.7,12.,13.7))
 pipe(p,p+U*3.58,4.58,BLUE)
 for i in 24:
  var f:=Transform3D(Basis(U,TAU*i/24.),p)
  var panel:=f.translated_local(Vector3(0,1.75,4.58))
  kit.part(panel,Vector3.ZERO,Vector3(1.23,3.57,.23),IRIS)
  kit.collision(panel,Vector3(1.25,3.56,.23))
  kit.part(panel,Z*.137,Vector3(.996,1.66,.07),BLUE)
  kit.part(panel,Z*.189,Vector3(.907,1.47,.063),JADE)
  for y in [-.65,.65]:kit.part(panel,Z*.24+U*y,Vector3(.92,.061,.07),AZURE)
  kit.part(panel,Z*.21+X*.551,Vector3(.1,3.13,.145),GOLD)
  for y in [.21,.513,2.96,3.27,3.6]:
   kit.part(f,Vector3(0,y,4.729),Vector3(1.285,.176,.193),WHITE if y==2.96 else GOLD)
 # Split shutter. Circular ribs follow the opening, leaving a continuous
 # slot for the instrument instead of passing a tube through a solid dome.
 azimuth.name="Azimuth";parent.add_child(azimuth)
 azimuth.position=p+U*3.72;azimuth.rotation.y=1.163
 var fixed:=kit
 kit=Settlement.new();kit.body.free()
 for side:float in [-1.,1.]:
  for j in 9:
   var arc:float=.33+(j+.5)*1.24/9.
   var axis:=Basis(Z,-arc*side)
   for i in 22:
    var theta:float=PI*((i+.5)/22.-.5)
    var b:=Basis(X,theta)*axis
    var f:=Transform3D(b,b*U*4.648)
    kit.part(f,Vector3.ZERO,Vector3(.681,.173,.726*cos(arc)+.059),WHITE if j>0 and j!=6 else IRIS)
    if j==0:kit.part(f,U*.122-X*.27*side,Vector3(.137,.156,.743),GOLD)
    if j==6:kit.part(f,U*.09,Vector3(.08,.058,.37),GOLD)
  var support:=X*side*1.174
  pipe(support-U*.222,support+U*1.299,.231,BLUE)
  pipe(support+U*.63-X*.383,support+U*.63+X*.383,.534,GOLD)
 for i in 12:
  var a:=TAU*i/12.
  var truss:=Transform3D(Basis(U,a),Z.rotated(U,a)*4.337)
  kit.part(truss,U*.036,Vector3(2.36,.18,.342),BLUE)
 var optic:=Transform3D(Basis(X,-.518),U*.63)
 for band in [[-2.2,-1.91,.971,GOLD],[-1.92,-.32,.812,IRIS],[-.34,.52,1.055,BLUE],[.5,2.86,.933,WHITE],[2.84,3.19,1.092,GOLD],[3.16,5.55,.87,IRIS],[5.51,6.78,1.123,BLUE],[5.64,5.88,1.168,GOLD],[6.71,6.84,1.182,GOLD],[6.83,6.872,.967,JADE],[6.862,6.889,.779,"49cdc8"],[6.88,6.932,.613,"276aa3"]]:
  kit.tube(optic,Z*band[0],Z*band[1],band[2],band[3])
 for i in 12:
  var f:=optic*Transform3D(Basis(Z,TAU*i/12.),Vector3.ZERO)
  kit.part(f,Vector3(0,.922,4.317),Vector3(.077,.086,2.338),GOLD)
  kit.part(f,Vector3(0,1.115,6.326),Vector3(.144,.043,.616),AZURE)
  kit.part(f,Vector3(0,.803,6.89),Vector3(.42,.041,.049),AZURE)
 kit.tube(optic,U*1.174+Z*1.137,U*1.174+Z*4.604,.155,BLUE)
 kit.tube(optic,U*1.174+Z*4.542,U*1.174+Z*4.764,.202,GOLD)
 kit.flush(azimuth,artist,242.);kit=fixed
 var desk:=Plan.SCOPE-X*1.19
 block(desk+U*.42,Vector3(.805,.85,3.847),BLUE)
 for y in [.135,.826]:box(desk+U*y,Vector3(.884,.088,3.926),GOLD)
 for i in 3:
  var console:=desk+U*.93+Z*(i-1)*1.2
  box(console,Vector3(.828,.103,1.115),BLUE,-.26)
  for j in 6:box(console+Vector3(.18-j*.091,.02+j*.024,.25-.083*j),Vector3(.069,.121,.446),AZURE if j%3 else HONEY,-.26)
 plaque(desk-X*.218+U*2.989,PI*.5,5.573,"HORIZON   /   OBSERVATORY",53)
 plaque(desk+X*.461+U*.463,PI*.5,3.256,"PLOT   COURSE",45)
 light_at(desk+U*2.6,"96dfff",5.5)

func pavement(a:Vector3,b:Vector3,width:float) -> void:
 var length:=a.distance_to(b)
 var axis:=(b-a).normalized()
 var side:=U.cross(axis).normalized()
 var f:=Transform3D(Basis(side,axis.cross(side),axis),(a+b)*.5)
 var bed:=Vector3(width,.28,length+.027)
 kit.collision(f.translated_local(-U*.14),bed)
 kit.part(f,-U*.14,bed,PAVING)
 var steps:=ceili(length/1.57)
 for j in steps:
  var z:=length*((j+.5)/steps-.5)
  kit.part(f,Z*z-U*.012,Vector3(width-.36,.045,length/steps-.042),"d6b898" if j%2 else "dfc3a6")
 for s:float in [-1.,1.]:
  kit.part(f,X*(width*.5-.168)*s,Vector3(.226,.042,length),BLUE)
  kit.part(f,X*(width*.5-.35)*s+U*.016,Vector3(.074,.022,length),GOLD)
  if a.y!=b.y:
   var edge:=X*(width*.5-.123)*s
   for j in 6:
    var start:=f*(edge+Z*length*(j/5.-.5))
    pipe(start-U*(start.y+.096),start+U*.928,.079,BLUE)
    pipe(start+U*.927,start+U*1.037,.106,HONEY)
   for y in [.529,.922]:kit.tube(f,edge-Z*length*.5+U*y,edge+Z*length*.5+U*y,.047,GOLD)

func paths() -> void:
 pavement(Plan.PAD-X*10.,Plan.TANK-X*1.41,4.)
 pavement(Plan.POOL-Z*2.,Plan.LAB+Z*4.4,4.)
 pavement(Plan.CROSS-X*2.,Plan.LOWER,4.)
 pavement(Plan.LOWER,Plan.UPPER,4.)
 block(Plan.DOME-U*.988,Vector3(16.,2.,14.),BLUE)
 for s:float in [-1.,1.]:
  var wall:=Plan.UPPER+Z*4.5*s
  for y in [-1.68,-.29]:box(wall+U*y,Vector3(.134,.177,4.94),GOLD)
  for i in 6:
   box(wall+Vector3(.008,-.977,(i-2.5)*.811),Vector3(.062,1.054,.649),JADE)
  # Brass rails around the raised observation deck.
  var rail:=Plan.DOME+Z*6.88*s
  for i in 10:
   var foot:=rail+X*(i-4.5)*1.719
   pipe(foot,foot+U*.968,.062,IRIS)
   box(foot+U,.134*Vector3.ONE,AZURE)
  for y in [.488,.924]:pipe(rail-X*7.78+U*y,rail+X*7.78+U*y,.041,GOLD)
  # Fascia follows the approach slope.
  var lip:=Vector3(-56.,1.12,36.+s*1.83)
  box(lip-U*.077,Vector3(8.18,.545,.234),BLUE,-atan(.25))

 for p in [Plan.POOL,Plan.CROSS]:
  for r in [1.18,1.376]:halo(p+U*.032,U,r,.029,GOLD)
  for i in 8:
   var v:=X.rotated(U,TAU*i/8.)
   pipe(p+v*.145+U*.026,p+v*(.958 if i%2==0 else .561)+U*.026,.034,IRIS)
