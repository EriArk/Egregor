# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## Glass Atoll / the old canal. All static decoration is instanced per surface.
const Plan=preload("res://scripts/atoll_plan.gd")
const Neighbour=preload("res://scripts/atoll_resident.gd")
const Worker=preload("res://scripts/shift_worker.gd")
const Scan=preload("res://scripts/scan_target.gd")
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const JADE:="25605c"
const MINT:="61ad99"
const LIGHT:="ffda94"
const TILE:="ac4938"
const ROSE:="e46b62"
const HONEY:="edaf58"
const MARBLE:="f6ddad"
const PAVING:="d4b58e"
const GLASS:="45768a"
const ROOFS:=[JADE,TILE,"494969","306c79","9b4740"]
const STUCCO:=["eca75c","e79177","ffd691","84bfaf","f3c69d"]
var bounds:Array[AABB]=[]
var crew:Array=[]
var neighbours:Array[Neighbour]=[]
var seats:Array[Node3D]=[]
var lanterns:=Node3D.new()
var lights:=Settlement.new()
var hands:Array[Node3D]=[]
var launches:Array[Node3D]=[]
var dispatch:Label3D
var illustrator:ShipInterior
var active:=false
var supplied:=true
var update_at:=-1

func oval(p:Vector3,r:Vector3,tint:String) -> void:
 kit.round_part(Transform3D(Basis.IDENTITY.scaled_local(r),p),tint,true)

func floor_slab(x:float,z:float,w:float,d:float) -> void:
 var base:=Vector3(x,-1.31,z)
 var extent:=Vector3(w,2.62,d)
 box(base,extent,"9a7461");solid(base,extent)
 box(base+U*1.22,Vector3(w+.036,.19,d+.038),PAVING)

func lamp(p:Vector3) -> void:
 pipe(p,p+U*2.47,.056,JADE)
 pipe(p,p+U*.39,.118,INK)
 for y in [2.26,2.68]:box(p+U*y,Vector3(.376,.079,.376),BRASS)
 box(p+U*2.47,Vector3(.28,.4,.28),LIGHT)
 oval(p+U*2.77,Vector3(.214,.131,.214),JADE)

func rail(a:Vector3,b:Vector3) -> void:
 var count:=ceili(a.distance_to(b)/1.53)
 for i in count+1:
  var p:=a.lerp(b,float(i)/count)
  pipe(p,p+U*.862,.056,JADE)
  oval(p+U*.88,Vector3.ONE*.076,BRASS)
 for y in [.27,.81]:pipe(a+U*y,b+U*y,.042,TEAK if y>.6 else JADE)

func bridge(z:float) -> void:
 var a:=Plan.foot(Plan.MID-Plan.RUN,z)
 for i in Plan.SEGMENTS:
  var b:=Plan.foot(a.x+Plan.RUN*2./Plan.SEGMENTS,z)
  var diff:=b-a
  var frame:=Transform3D(Basis(Z,atan2(diff.y,diff.x)),(a+b)*.5)
  var extent:=Vector3(diff.length()+.014,.32,3.44)
  kit.part(frame,-U*.16,extent,TEAK)
  kit.collision(frame.translated_local(-U*.16),extent)
  for step in 3:kit.part(frame,X*diff.length()*(step-1)/3.,Vector3(diff.length()*.31,.019,3.44),PAVING if step==0 else "c69262")
  for sign_z:int in [-1,1]:
   var side:=Z*sign_z*1.724
   kit.part(frame,side-U*.19,Vector3(diff.length()+.04,.49,.14),JADE)
   kit.part(frame,side-U*.27,Vector3(diff.length()+.04,.068,.16),BRASS)
   for y in [.31,.84]:pipe(a+side+U*y,b+side+U*y,.048,CREAM if y<.6 else JADE)
   pipe(a+side,a+side+U*.92,.062,MINT)
   if i%2==0:oval(a+side+U*.936,Vector3.ONE*.093,LIGHT)
  a=b
 for x in [Plan.MID-Plan.RUN,Plan.MID+Plan.RUN]:
  for offset in [-1.74,1.74]:lamp(Vector3(x,0,z+offset))

func waterfront() -> void:
 floor_slab(-75.75,36.5,16.5,37)
 floor_slab(-48.75,36.5,19.5,37)
 floor_slab(Plan.MID,49.5,9,11)
 for side:int in [-1,1]:
  var edge:=Plan.MID+side*Plan.HALF
  box(Vector3(edge,-.39,31),Vector3(.245,.22,26),MARBLE)
  for i in 26:
   var p:=Vector3(edge,.012,18.5+i)
   box(p,Vector3(.42,.048,.963),CREAM)
   box(p+X*side*4.19,Vector3(.21,.028,.961),MARBLE)
   if i%2==0:box(p+Vector3(side*2.1,.009,.44),Vector3(3.89,.02,.058),MARBLE)
   if i%3==0:box(p-U*1.07,Vector3(.3,1.99,.53),TEAK)
  for span in [Vector2(18.,21.72),Vector2(25.28,39.72),Vector2(43.28,44.)]:
   rail(Vector3(edge,0,span.x),Vector3(edge,0,span.y))
  for end in [27.,35.8]:
   for k in 3:
    var center:=Vector3(edge+side*.48,.127,end+k*.772)
    box(center,Vector3(.477,.254,.733),JADE)
    for j in 4:
     var plant:=center+Vector3(.121*(j%2),.224+(j%2)*.061,.17*j-.268)
     oval(plant,Vector3(.217,.165,.195),MINT if j%2 else "518646")
     oval(plant+U*.124,Vector3.ONE*.099,ROSE if k%2 else LIGHT)
  rail(Vector3(edge,0,18),Vector3(edge+side*5.97,0,18))
  for z in [18.,29.,36.,44.]:
   lamp(Vector3(edge,0,z))
   if z!=36.:Settlement.porch(parent,Vector3(edge+side*.45,2.16,z),6.5)
 rail(Vector3(-67.5,0,44),Vector3(-58.5,0,44))
 for z in Plan.BRIDGES:bridge(z)
 for z in [27.,37.6]:
  var last:=Vector3(-73.4,6.34,z)
  for i in range(1,23):
   var p:=Vector3(Plan.MID+10.4*(i/11.-1.),4.59+1.75*pow(i/11.-1.,2),z)
   pipe(last,p,.016,INK)
   pipe(p-U*.03,p-U*.125,.036,BRASS)
   kit.part(Transform3D(Basis(U,.69),p),-U*.214,Vector3(.121,.179,.121),LIGHT if i%4 else "99e4dc")
   last=p
 # Two narrow electric launches. Clearance is measured under the crown of each arch.
 for side:int in [-1,1]:
  var boat:=Node3D.new();parent.add_child(boat);launches.append(boat)
  var masonry:=kit;kit=Settlement.new();kit.body.free()
  oval(Vector3.ZERO,Vector3(.638,.34,2.29),JADE if side<0 else TILE)
  oval(U*.177,Vector3(.618,.21,2.21),CREAM)
  oval(U*.231,Vector3(.541,.189,2.09),TEAK)
  box(U*.55,Vector3(.879,.585,1.51),GLASS)
  for end in [-1,1]:
   box(Z*end*.74+U*.56,Vector3(.895,.524,.066),MARBLE)
   oval(Z*end*1.59+U*.39,Vector3(.123,.11,.119),LIGHT)
  box(U*.869,Vector3(1.087,.116,1.873),HONEY)
  kit.flush(boat,illustrator,95.);kit=masonry

func flowers(frame:Transform3D,p:Vector3,w:float) -> void:
 kit.part(frame,p,Vector3(w,.19,.26),TILE)
 for i in 6:
  var a:=p+Vector3(w*(i*.16-.4),.13+.056*(i%2),.072)
  kit.round_part(Transform3D(frame.basis.scaled_local(Vector3(.171,.156,.13)),frame*a),JADE,true)
  kit.round_part(Transform3D(frame.basis.scaled_local(Vector3.ONE*.092),frame*(a+U*.095+Z*.076)),ROSE if i%3 else CREAM,true)

func window(frame:Transform3D,at:Vector3,shade:String,balcony:bool,open:bool) -> void:
 kit.part(frame,at,Vector3(1.26,1.7,.148),MARBLE)
 kit.part(frame,at+Z*.086,Vector3(1.075,1.51,.044),GLASS)
 if open:lights.part(frame,at+Z*.112,Vector3(1.06,1.49,.013),LIGHT)
 for i in [-1,1]:
  kit.part(frame,at+X*.793*i,Vector3(.314,1.528,.175),shade)
  for j in [-1,0,1]:kit.part(frame,at+Vector3(.793*i,j*.44,.102),Vector3(.262,.067,.052),INK)
 kit.part(frame,at+Z*.13,Vector3(.061,1.513,.049),CREAM)
 kit.part(frame,at+Z*.132+U*.25,Vector3(1.104,.06,.05),CREAM)
 var ledge:=at-U*.818
 kit.part(frame,ledge+Z*.171,Vector3(1.548,.151,.48),CREAM)
 if balcony:
  kit.part(frame,ledge+Z*.47,Vector3(2.05,.168,.921),MARBLE)
  kit.part(frame,ledge+Vector3(0,.72,.88),Vector3(2.,.074,.085),INK)
  for i in range(-4,5):kit.part(frame,ledge+Vector3(i*.24,.357,.88),Vector3(.039,.684,.046),JADE)
  flowers(frame,ledge+Vector3(-.194,.63,.986),1.18)
 elif open:flowers(frame,ledge+Vector3(.06,.132,.33),1.209)

func house(at:Vector3,yaw:float,w:float,id:int,shop:="",depth:=4.85) -> void:
 var f:=Transform3D(Basis(U,yaw),at)
 var levels:int=[3,2,3,3,2,3,2][id%7]
 var high:=levels*2.69+.25
 var shade:String=ROOFS[id%5]
 var tint:String=STUCCO[(id*3+2)%5]
 var body:=Vector3(w,high,depth)
 var mid:=Vector3(0,high*.5,-depth*.5)
 kit.part(f,mid,body,tint);kit.collision(f.translated_local(mid),body)
 var hull:=(f.basis*body).abs()
 bounds.append(AABB(f*mid-hull*.5,hull))
 for i in levels+1:
  kit.part(f,Vector3(0,.143+2.69*i,-depth*.5),Vector3(w+.057,.24 if not i else .115,depth+.208),MARBLE)
 for side:int in [-1,1]:
  kit.part(f,Vector3(side*(w*.5-.146),high*.5,.039),Vector3(.211,high,.122),CREAM)
  var angle:=side*.452
  var roof:=f*Transform3D(Basis(X,angle),Vector3(0,high+.498,-depth*.5+side*depth*.25))
  kit.part(roof,Vector3.ZERO,Vector3(w+.357,.236,depth*.556+.529),shade)
  for i in 6:kit.part(roof,Vector3(0,.121,side*(i-2.3)*depth*.098),Vector3(w+.36,.077,.091),INK)
 kit.part(f*Transform3D(Basis(U,PI*.5),Vector3(0,high+.51,-depth*.5)),Vector3.ZERO,Vector3(depth,1.208,w),shade,true)
 kit.part(f,Vector3(0,high+1.122,-depth*.5),Vector3(w+.47,.223,.32),MARBLE)
 kit.part(f,Vector3(w*.22,high+.973,-depth*.579),Vector3(.619,1.529,.549),tint)
 kit.part(f,Vector3(w*.22,high+1.721,-depth*.579),Vector3(.787,.173,.707),shade)
 for floor_id in range(1,levels):
  for side:int in [-1,1]:
   window(f,Vector3(side*w*.231,floor_id*2.69+1.37,0),shade,(id+side+floor_id)%3==0,(id+side+floor_id)%4!=1)
 if not shop.is_empty():
  storefront(f,yaw,shop,w)
  return
 var door:=X*w*.221
 kit.part(f,door+U*1.103,Vector3(1.51,2.28,.11),MARBLE)
 kit.part(f,door+U*1.04+Z*.067,Vector3(1.202,2.12,.12),shade)
 kit.part(f,door+U*1.633+Z*.137,Vector3(.928,.713,.061),GLASS)
 kit.part(f,door+Vector3(.412,.814,.166),Vector3(.086,.287,.111),BRASS)
 kit.part(f,door+U*2.251+Z*.308,Vector3(1.688,.108,.846),shade)
 window(f,Vector3(-w*.211,1.29,0),shade,false,true)

func board(p:Vector3,yaw:float,w:float,message:String,size:int) -> Label3D:
 var f:=Transform3D(Basis(U,yaw),p)
 kit.part(f,Vector3.ZERO,Vector3(w,.485,.096),JADE)
 for y in [-.238,.238]:kit.part(f,U*y,Vector3(w+.032,.042,.126),BRASS)
 illustrator.label(parent,message,f*(Z*.052),yaw,size,Color(CREAM))
 var t:Label3D=parent.get_child(-1);t.visibility_range_end=45.
 return t

# Protruding two-sided signs can be read along the quay before turning in.
func trade_sign(f:Transform3D,bake:bool) -> void:
 var arm:=Vector3(-2.43,2.866,0)
 kit.tube(f,arm,arm+Z*2.43,.048,BRASS)
 kit.tube(f,arm+U*.533,arm+Z*1.111,.051,JADE)
 for d in [1.74,2.23]:
  kit.tube(f,arm+Z*d,arm+Z*d-U*.414,.027,BRASS)
 var c:=arm+Vector3(0,-.816,1.989)
 kit.tube(f,c-X*.074,c+X*.074,.553,BRASS)
 kit.tube(f,c-X*.082,c+X*.082,.504,TILE if bake else JADE)
 for sign_x:int in [-1,1]:
  var mark:=c+X*sign_x*.093
  if bake:
   var shape:=f.basis*Basis(X,.37).scaled_local(Vector3(.044,.163,.39))
   kit.round_part(Transform3D(shape,f*mark),MARBLE,true)
   for i in [-1,0,1]:
    kit.part(f*Transform3D(Basis(X,-.35),mark),Vector3(sign_x*.046,.079,.155*i),Vector3(.025,.142,.05),TEAK)
  else:
   kit.part(f,mark-U*.057,Vector3(.048,.237,.407),CREAM)
   kit.part(f,mark-U*.236,Vector3(.05,.046,.611),CREAM)
   kit.tube(f,mark+Z*.225-U*.042,mark+Z*.316-U*.042,.059,CREAM)
   for i in [-1,0,1]:kit.part(f,mark+Z*.119*i+U*.19,Vector3(.047,.143,.036),LIGHT)

func storefront(f:Transform3D,yaw:float,shop:String,w:float) -> void:
 var bake:=shop=="BAKEHOUSE"
 var stripe:=TILE if bake else JADE
 trade_sign(f,bake)
 var center:=Vector3(0,.329,1.15)
 var counter:=Vector3(4.13,.667,.544)
 kit.part(f,Vector3(0,1.075,.086),Vector3(4.857,2.15,.233),INK)
 for y in [.713,1.219,1.685,2.032]:
  kit.part(f,Vector3(0,y,.195),Vector3(4.76,.078,.218),BRASS)
  for i in 18:
   if i%7==1:continue
   var jar:=Vector3(-2.14+.25*i,y+.048,.237)
   kit.tube(f,jar,jar+U*(.164+.036*(i%4)),.087,[MARBLE,ROSE,MINT,HONEY][i%4])
 kit.part(f,center,counter,TEAK);kit.collision(f.translated_local(center),counter)
 kit.part(f,center+U*.346,Vector3(4.291,.093,.622),MARBLE)
 kit.part(f,center+Z*.274,Vector3(3.98,.587,.065),stripe)
 for i in 13:
  var x:=(i-6)*.421
  var color:=stripe if i%2==0 else CREAM
  kit.part(f*Transform3D(Basis(X,.233),Vector3(x,2.491,.828)),Vector3.ZERO,Vector3(.421,.115,1.763),color)
  kit.part(f,Vector3(x,2.189,1.675),Vector3(.421,.231,.09),color)
  kit.round_part(Transform3D(f.basis.scaled_local(Vector3(.21,.121,.049)),f*Vector3(x,2.09,1.675)),color,true)
 for side:int in [-1,1]:
  var base:=Vector3(side*2.303,0,1.44)
  kit.tube(f,base,base+U*2.347,.061,BRASS)
  flowers(f,Vector3(side*(w*.5-.36),.291,.442),.706)
  kit.part(f,Vector3(side*1.32,.754,1.151),Vector3(1.144,.054,.427),INK)
  for i in 4:
   var spot:=Vector3(side*1.32+(i-1.5)*.263,.783,1.15)
   if bake:
    kit.round_part(Transform3D(f.basis.scaled_local(Vector3(.119,.105,.189)),f*(spot+U*.069)),HONEY,true)
    for cut in [-1,0,1]:kit.part(f,spot+Vector3(0,.172,.074*cut),Vector3(.092,.012,.018),MARBLE)
   else:kit.tube(f,spot,spot+U*.172,.091,CREAM if i%2 else MINT)
 board(f*Vector3(0,2.595,1.726),yaw,3.37,"BAKEHOUSE" if bake else "CANAL  CAFE",68)
 if bake:
  dispatch=board(f*Vector3(0,.354,1.479),yaw,3.375,"BREAD",47)
  Scan.attach(parent,"atoll-oven",f*Vector3(0,1.617,.43))
 var worker:=Worker.new()
 kit.part(f,Vector3(0,.164,.546),Vector3(3.97,.328,.622),TEAK)
 worker.place(parent,f*Vector3(0,.328,.544),.619,"OldClassy_Male" if bake else "Kimono_Female",Color(stripe),crew.size()*7.51,
  "glass/baker" if bake else "glass/cafe","kitchen" if bake else "attendant")
 worker.rotation.y=yaw+PI;crew.append(worker)

func seat(at:Vector3,yaw:float,width:float,approach:Vector3) -> void:
 var f:=Transform3D(Basis(U,yaw),at)
 for side:int in [-1,1]:
  kit.part(f,Vector3(side*width*.403,.187,0),Vector3(.089,.38,.367),JADE)
 for i in 3:
  kit.part(f,Vector3(0,.331,(i-1)*.149),Vector3(width,.069,.134),TEAK)
  kit.part(f,Vector3(0,.486+i*.113,-.219),Vector3(width,.106,.053),TEAK)
 kit.collision(f.translated_local(U*.223),Vector3(width,.446,.456))
 var chair:=Node3D.new();parent.add_child(chair);seats.append(chair)
 chair.transform=f.translated_local(U*.364)
 chair.set_meta("rest","bench");chair.set_meta("seat_edge",.207)
 chair.set_meta("approach",chair.basis.inverse()*(approach-chair.position))

func terrace() -> void:
 seat(Vector3(-71.43,0,32.26),0.,.988,Plan.CAFE)
 seat(Vector3(-65.72,0,46.11),PI,2.044,Vector3(-65.72,0,45.41))
 var center:=Vector3(-71.39,0,33.73)
 pipe(center,center+U*2.26,.044,TEAK)
 pipe(center+U*.538,center+U*.617,.454,CREAM)
 solid(center+U*.301,Vector3(.747,.602,.747))
 pipe(center+U*.617-Z*.227,center+U*.758-Z*.227,.089,MINT)
 oval(center+Vector3(.27,.658,.074),Vector3(.108,.066,.158),HONEY)
 oval(center+U*2.186,Vector3(1.253,.311,1.253),ROSE)
 for i in 12:
  var spoke:=X.rotated(U,i*PI/6.)
  pipe(center+U*2.415,center+U*2.124+spoke*1.214,.029,MARBLE)
  oval(center+U*2.081+spoke*1.178,Vector3(.143,.123,.143),CREAM)
 Scan.attach(parent,"atoll-cafe",Vector3(-73.,1.62,33.))

func clock_house() -> void:
 var p:=Vector3(Plan.MID,0,52.44)
 var body:=Vector3(4.73,10.36,4.627)
 box(p+U*5.18,body,"cf785c");solid(p+U*5.18,body)
 bounds.append(AABB(p+U*5.18-body*.5,body))
 for side:int in [-1,1]:box(p+Vector3(side*2.135,5.073,-2.31),Vector3(.29,10.16,.227),MARBLE)
 for y in [.167,3.177,5.904,10.208]:box(p+U*y,Vector3(4.98,.297,4.92),MARBLE)
 box(p+Vector3(0,1.422,-2.38),Vector3(2.187,2.847,.22),JADE)
 for i in range(-3,4):box(p+Vector3(i*.294,1.438,-2.496),Vector3(.021,2.801,.035),BRASS)
 for i in range(-1,2):
  var a:=p+Vector3(i*1.238,4.547,-2.341)
  box(a,Vector3(.968,1.851,.138),INK)
  box(a-Z*.094,Vector3(.792,1.721,.062),LIGHT)
  box(a-Z*.166,Vector3(.064,1.829,.051),TEAK)
 var c:=p+Vector3(0,8.083,-2.276)
 illustrator.beam(parent,c,c-Z*.241,1.858,Color(INK))
 illustrator.beam(parent,c-Z*.235,c-Z*.272,1.705,Color(BRASS))
 illustrator.beam(parent,c-Z*.241,c-Z*.284,1.603,Color(CREAM))
 for i in 12:
  var f:=Transform3D(Basis(Z,TAU*i/12.),c-Z*.316)
  kit.part(f,U*1.382,Vector3(.107,.316,.057),JADE)
 for i in 2:
  var mount:=Node3D.new();parent.add_child(mount);mount.position=c-Z*(.38+i*.067);mount.rotation.y=PI
  var hand:=Node3D.new();mount.add_child(hand);hands.append(hand)
  var length:=.89 if not i else 1.257
  # Plain box meshes would be baked into the tower by ShipInterior.batch_static.
  var pointer:=Settlement.new();pointer.body.free()
  pointer.part(Transform3D.IDENTITY,U*length*.403,Vector3(.157 if i==0 else .083,length,.048),INK if i==0 else TILE)
  pointer.flush(hand,illustrator,155.)
 pipe(c-Z*.338,c-Z*.529,.143,TILE)
 for i in 9:box(p+U*(10.38+i*.228),Vector3(5.49-i*.544,.28,5.49-i*.544),JADE if i%2 else MINT)
 pipe(p+U*12.28,p+U*13.52,.091,BRASS)
 oval(p+U*13.07,Vector3.ONE*.322,LIGHT)
 board(p-Z*2.63+U*2.442,PI,3.56,"GLASS  ATOLL",66)
 Scan.attach(parent,"atoll-clock",p-Z*2.71+U*2.264)

func construct(node:Node3D,art:ShipInterior,layer:int) -> void:
 illustrator=art
 parent.name="GlassAtoll";node.add_child(parent)
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 waterfront()
 for side:int in [-1,1]:
  var z:=18.56
  for i in 5:
   var width:float=[5.29,5.64,7.02,5.12,4.95][i]
   var shop:="" if i!=2 else ("BAKEHOUSE" if side==1 else "CAFE")
   house(Vector3(Plan.MID+side*10.4,0,z+width*.5),-PI*.5*side,width,i if side==1 else i+6,shop)
   z+=width+.009
  for i in 3:
   house(Vector3(Plan.MID+side*(5.21+5.651*i),0,50.47),PI,5.64,8+i+side,"",4.398)
  for j in 3:
   var tree:=Vector3(Plan.MID+side*[8.18,8.14,5.78][j],0,[20.27,38.28,45.57][j])
   pipe(tree,tree+U*2.574,.106,TEAK)
   pipe(tree,tree+U*.363,.421,INK)
   for i in 9:
    var v:=X.rotated(U,TAU*i/9.)*.552
    oval(tree+v+U*(2.326+.382*(i%3)),Vector3(.642,.697,.668),[JADE,MINT,"729e45"][i%3])
    oval(tree+v*1.91+U*(2.214+.382*(i%3)),Vector3.ONE*.143,HONEY)
 terrace();clock_house();populate()
 kit.flush(parent,art,165.,true);kit.batches.clear()
 parent.add_child(lanterns);lights.body.free()
 lights.flush(lanterns,art,126.);lights.batches.clear()

func stop(x:float,z:float,wait:=0.,yaw:=0.,what:="Walking") -> Array:
 return [Vector2(x,z),wait,yaw,what]

func neighbour(nickname:String,color:String,schedule:Vector2,route:Array,delivery:=false) -> void:
 var person:=Neighbour.new()
 person.setup(parent,neighbours.size(),nickname,color,schedule,route,delivery)
 neighbours.append(person)

func populate() -> void:
 var bakery:=stop(-54.68,33.,6.,PI*.5,"At the bakery")
 var cafe:=stop(-71.49,34.85,7.,-PI*.5,"Meeting friends")
 var high_e:=stop(-56.18,23.5)
 var high_w:=stop(-69.89,23.5)
 var low_e:=stop(-56.21,41.5)
 var low_w:=stop(-69.94,41.5)
 var view:=stop(-63.,23.5,12.,PI,"Watching boats")
 var plaza:=stop(-63.,47.94,14.,0.,"On the square")
 neighbour("Nila",ROSE,Vector2(4.,20.),[stop(-53.,38.1),bakery,high_e,high_w,cafe,low_w,low_e],true)
 neighbour("Vesi",MINT,Vector2(5.,17.),[stop(-73.,26.),high_w,view,high_w,stop(-69.,29.,11.,PI*.5,"Watching boats")])
 neighbour("Min",TILE,Vector2(9.,22.),[stop(-53.,28.1),bakery,low_e,stop(-56.,47.8),plaza,stop(-56.,47.8),low_e])
 neighbour("Yara",HONEY,Vector2(6.,19.),[stop(-53.,20.7),high_e,high_w,stop(-69.57,34.96),cafe,high_w,high_e])
 neighbour("Timo",JADE,Vector2(8.,23.),[stop(-73.,43.),low_w,stop(-69.45,47.63),plaza,stop(-69.42,47.63)])
 neighbour("Piri","ac7599",Vector2(11.,21.),[stop(-57.,50.),stop(-56.83,45.39),low_e,low_w,stop(-70.35,34.75,21.,-PI*.5,"Meeting friends"),low_w,low_e])
 neighbour("Lumi",GLASS,Vector2(17.,6.),[stop(-53.,44.),low_e,stop(-63.,41.5,14.,PI,"Watching boats"),low_e,bakery])
 neighbour("Io",TILE,Vector2(0.,24.),[stop(-73.,39.),low_w,stop(-69.54,23.53),view,high_w,stop(-69.,37.,7.,PI*.5,"Watching boats")])

var last_garden_stop:=-1000.

func duty(near:bool) -> void:
 if active==near:return
 active=near
 for actor in crew:actor.duty(active)
 for person in neighbours:
  if not active:
   person.visible=false
   if person.animator:person.animator.active=false
   person.paused_at=-1.

func tick(world,site:int,clock:float,climate,near:bool) -> void:
 duty(near)
 var hour:float=climate.hour(clock)
 lanterns.visible=hour>=17.7 or hour<6.36
 hands[0].rotation.z=-TAU*hour/12.
 hands[1].rotation.z=-TAU*fmod(hour,1.)
 for i in 2:
  var boat:=launches[i]
  var angle:=clock*.104+i*PI
  boat.position=Vector3(Plan.MID+(1.048 if i else -1.048),-.929+.041*sin(clock*2.+i),25.4+14.55*sin(angle))
  boat.rotation.z=sin(clock*1.32+i)*.047
 if not near:return
 for actor in crew:actor.step(clock)
 for person in neighbours:person.step(clock,climate,illustrator)
 # Nila passes the two planters on the way to the bakery. Pause on that
 # walk only, without changing the route, the basket or her shift hours.
 var nila=neighbours[0]
 if nila.visible and world.record.memories.has("arrived") and not world.replays.has(world.Ticket.CASE):
  if clock<last_garden_stop:last_garden_stop=-1000.
  if nila.paused_at<0 and clock-last_garden_stop>nila.period*.8 and nila.position.distance_to(Vector3(-53.59,0,36.39))<.51:
   last_garden_stop=clock
   nila.speak(Vector3(-55.41,0,36.37))
 if world.now==update_at:return
 update_at=world.now
 var district:Dictionary=world.districts[site]
 var stock:Array=world.ports[str(site)].stock
 var free:=maxi(0,stock[district.output]-world.reserved_exports(site,district.output))
 supplied=stock[district.need]-world.reserved_exports(site,district.need)>=world.League.shift_cost(district)
 dispatch.text="%d READY   /   %s"%[free,"BAKING" if supplied else "LOW SUPPLIES"]

func rest_place(at:Vector3) -> Node3D:
 for chair in seats:
  if at.distance_to(chair.to_global(chair.get_meta("approach")))<1.26:return chair
 return null

func nearby(at:Vector3) -> String:
 var p:=parent.to_local(at)
 if p.distance_to(Plan.SALE)<1.71:return "bread_exchange"
 var chair:=rest_place(at)
 if chair:return "atoll_seat/"+str(seats.find(chair))
 var best:=1.58
 var result:=""
 for i in neighbours.size():
  var person:=neighbours[i]
  if not person.visible:continue
  var distance:=p.distance_to(person.position)
  if distance<best:
   best=distance;result="neighbour/"+str(i)
 return result

func handles(action:String) -> bool:
 return action=="bread_exchange" or action.begins_with("atoll_seat/") or action.begins_with("neighbour/")

func target(action:String) -> Vector3:
 if action=="bread_exchange":return parent.to_global(Plan.SALE)
 var i:=action.get_slice("/",1).to_int()
 if action.begins_with("atoll_seat/"):return seats[i].global_position
 return neighbours[i].global_position+U*1.23

func caption(action:String) -> String:
 if action=="bread_exchange":return preload("game_language.gd").t("Bakery · Bread and freight","bread")
 if action.begins_with("atoll_seat/"):return "Sit at the cafe" if action.ends_with("/0") else "Rest by the canal"
 var person=neighbours[action.get_slice("/",1).to_int()]
 if person.title=="Nila":return preload("game_language.gd").t("Talk to Nila","orchard")
 return "Talk to "+person.title

func _letter(home,speaker,line:String)->void:
 var words:String=home.orchard.T.t(home,line)
 # Some translations retain the source's name prefix.
 var mark:=words.find("·")
 if mark>=0:words=words.substr(mark+1).strip_edges()
 var page=home.speech.page
 home.speech.begin(speaker.identity,page.t("Nila"),page.sections(words),speaker,{"mood":"pleased"})

func chat(home,action:String) -> void:
 if home.speech.visible:return
 var index:=action.get_slice("/",1).to_int()
 var speaker:=neighbours[index]
 speaker.speak(parent.to_local(home.walker.global_position))
 home.walker.acknowledge(target(action))
 if speaker.title=="Nila" and not home.crew.bridge.guest:
  var m:Dictionary=home.flight.avionics.world.record.memories
  if m.has("arrived"):
   var orchard=home.orchard
   var plants=orchard.objects.get("thanks")
   var garden:bool=is_instance_valid(plants) and plants.is_visible_in_tree() and speaker.global_position.distance_to(plants.global_position)<2.55
   if garden and not m.has("thanks"):
    var answer:String=orchard.Desk.submit(home,"thanks")
    m=home.flight.avionics.world.record.memories
    if not m.has("thanks"):home.notify(answer);return
   var line:="Nila · Mum’s here! And she really did bring two apple trees! We planted them just south of the bakery."
   if garden:line="Nila · Look, that’s Mum’s pick, the one with the red apples. The golden one’s mine. Thanks for getting Mum and me together."
   if m.has("invited"):line="Nila · Here, bite into a red one while it’s still cool. I’ve promised the golden ones to the bakery."
   _letter(home,speaker,line);return
  if m.has("met"):
   _letter(home,speaker,"Nila · Mum lives on Echo Orchard. See that space by the canal? I’m saving it for her saplings.");return
 speaker.chat(home,"neighbour",index,not supplied)
