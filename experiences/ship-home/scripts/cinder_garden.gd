# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## Cinder Garden. Coordinates run uphill along -Z. The loading path along
## each contour joins the three ramps, so no plot needs a jump or a lift.
const Ecology=preload("res://scripts/shore_ecology.gd")
const Worker=preload("res://scripts/shift_worker.gd")
const U:=Vector3.UP
const OFFSET:=Vector3(-30,0,0)
const PARCEL:=Rect2(-46.7,-1.4,37.,40.7)
const STEP:=1.48
const BED:=Vector3(-.93,STEP+.085,30.48)
const DESK_FRUIT:=Vector3(6.04,STEP*2+.86,18.27)
const COPPER:="c07543"
const PATINA:="297675"
const DARK:="453646"
const TRIM:="edc172"
const TERRA:="b85138"
const STONE:="8d6551"
const SOIL:="633e33"
const POOL:="399eae"
const PATH:="d7aa78"
const RAMP_X:=[-12.75,0.,17.25]
var bounds:Array[AABB]=[]
var crew:Array=[]
var stocks:Array[Node3D]=[]
var display:Label3D
var shift:Label3D
var active:=false
var rotor:Node3D
var mill:Node3D
var plants:=Ecology.new()
var seed_rng:=RandomNumberGenerator.new()
var glazing:Array[Transform3D]=[]
var sheets:Array[Transform3D]=[]
var supplies:=Vector2i(-1,-1)
var sample_time:=-1

func obstacle(at:Vector3,extent:Vector3) -> void:
 bounds.append(AABB(at+OFFSET-extent*.5,extent))

func oval(at:Vector3,r:Vector3,paint:String,roll:=0.) -> void:
 kit.round_part(Transform3D(Basis(Vector3.BACK,roll).scaled_local(r),at),paint,true)

func title(art:ShipInterior,at:Vector3,width:float,text:String,size:=40) -> Label3D:
 box(at,Vector3(width,.44,.1),INK)
 for y in [-.22,.22]:box(at+U*y,Vector3(width+.07,.044,.12),TRIM)
 art.label(parent,text,at+U*.013+Vector3.BACK*.056,0.,size,Color(CREAM))
 return parent.get_child(-1)

func worker(post:String,at:Vector3,span:float,dress:String,tint:String,yaw:=0.) -> void:
 var actor:=Worker.new()
 actor.place(parent,at,span,dress,Color(tint),crew.size()*5.15,"cinder/stand/"+post,"botany")
 actor.rotation.y=yaw;crew.append(actor)

func stonework(x:float,z:float,h:float,w:float) -> void:
 var count:=ceili(w/1.18)
 var block:=w/count
 for row in 4:
  var at:=Vector3(x,row*.341+h-1.28,z)
  for i in count:
   box(at+Vector3((i-.5*(count-1))*block,0,seed_rng.randf_range(-.04,.035)),Vector3(block-.02,.323,.26),[STONE,"a0785b","80584e","916a5a"][seed_rng.randi_range(0,3)])
 box(Vector3(x,h-.12,z),Vector3(w+.07,.18,.33),PATH)
 # Vines only descend from the field side. Avoid the intake slot at x=2.46.
 for j in count:
  var u:=x+block*(j+.5-count*.5)
  if absf(u-2.46)<.77 or (j+count)%3==0:continue
  var sprig:=Vector3(u,h+.042,z+.21)
  var end:=sprig+Vector3(.11,-.47-.22*cos(7.*u),.031)
  pipe(sprig,end,.021,"4c6437")
  for k in 4:
   var q:=sprig.lerp(end,.29*k)
   plants.add("leaves",q,Vector3(.38,.246,.26)*(1.18-.22*k),Color("aec845" if k%2 else "76a149"),j*.43+k*.28)
   if k%3==0:oval(q+Vector3(.111,-.086,.18),Vector3(.059,.071,.067),"ffd776" if x<0. else "f09e99")
 for side:float in [-1.,1.]:
  var p:=Vector3(x+side*(w*.5-.18),h,z)
  pipe(p-U*1.72,p+U*.25,.105,TEAK)
  pipe(p+U*.195,p+U*.266,.124,TRIM)
  lantern(p+U*.42)

func ramp(x:float,z:float,h:float,w:float) -> void:
 # A continuous collision plane under the inset slats and brass edging.
 var length:=sqrt(49.+STEP*STEP)
 var t:=Transform3D(Basis(Vector3.RIGHT,atan2(STEP,7.)),Vector3(x,h-STEP*.5,z-3.5))
 kit.collision(t.translated_local(-U*.092),Vector3(w,.184,length))
 kit.part(t,-U*.135,Vector3(w,.231,length),TEAK)
 for j in 26:
  var p:=Vector3(0,-.044,(j-12.5)*length/26.)
  kit.part(t,p,Vector3(w,.088,length/26.-.01),["aa6a41","b88458","bb8154","b17952"][j%4])
 for sign_x in [-1,1]:
  kit.part(t,Vector3(sign_x*(w*.5-.05),.024,0),Vector3(.094,.091,length),TRIM)
  for k in [0.,.52,1.]:
   var p:=t*Vector3(sign_x*(w*.5-.065),0,(k-.5)*length)
   pipe(p-U*1.6,p+U*.16,.067,INK)
   if k==.52:lantern(p+U*.37)

func foundation(row:int) -> void:
 var front:=38.-11.*row
 var h:=STEP*(row+1)
 for x:float in RAMP_X:ramp(x,front,h,3.48 if x==0. else 2.5)
 # Staggered fieldstone, a soil cap and a continuous hard-packed crosswalk.
 for plot in [Vector2(-11.5,-1.74),Vector2(1.74,16.)]:
  var w:float=plot.y-plot.x
  var x:float=(plot.y+plot.x)*.5
  var c:=Vector3(x,h,front-3.5)
  box(c-U*1.58,Vector3(w,3.11,7.),STONE)
  box(c-U*.077,Vector3(w,.145,7.),"b28861")
  solid(c-U*1.58,Vector3(w,3.16,7.))
  stonework(x,front-.12,h,w)
 var crossway:=Vector3(2.25,h,front-9.)
 solid(crossway-U*.67,Vector3(32.5,1.34,4.))
 box(crossway-U*1.49,Vector3(32.5,2.94,4.),STONE)
 for i in 26:
  for j in 4:
   var p:=crossway+Vector3((i-12.5)*1.25,-.049,j-1.5)
   box(p,Vector3(1.24,.095,.987),[PATH,"c99769","d3a476","dbac7b"][(i+3*j+row)%4])
 for x:float in [-13.94,18.44]:
  for z in [front-7.23,front-10.77]:
   var p:=Vector3(x,h,z)
   pipe(p-U*2.4,p+U*.78,.092,TEAK)
   lantern(p+U*.99)
  for y in [.33,.72]:
   box(Vector3(x,h+y,front-9),Vector3(.11,.089,3.54),TEAK)
 obstacle(Vector3(2.25,h-.93,front-5.5),Vector3(32.5,1.85,11.))

func channel(row:int) -> void:
 var h:=STEP*(row+1)
 var front:=38.-11.*row
 # The feed passes beneath each bridge. Water spills over the lip of the
 # next level into the race, then drives the paddles at the bottom.
 var p:=Vector3(2.46,h,front-3.5)
 box(p+U*.058,Vector3(1.23,.235,7.),INK)
 for side:float in [-1,1]:
  box(p+Vector3(side*.534,.16,0),Vector3(.165,.38,7.),PATINA)
  box(p+Vector3(side*.534,.36,0),Vector3(.172,.055,7.),TRIM)
  for j in 6:
   box(p+Vector3(side*.534,.215,j*1.19-2.94),Vector3(.203,.381,.09),COPPER)
 box(p+U*.229,Vector3(.926,.09,7.25),POOL)

 # Three planked crossings at the top of the ramps.
 for j in 9:
  box(p+Vector3((j-4)*.165,.011,-5.5),Vector3(.157,.038,3.88),TEAK)
 var lip:=Vector3(2.46,h+.27,front+.11)
 sheets.append(Transform3D(Basis.IDENTITY.scaled(Vector3(.86,1.39,.159)),lip-U*.663))
 sheets.append(Transform3D(Basis(Vector3.RIGHT,-PI*.5).scaled_local(Vector3(.91,7.33,.068)),p+U*.264))
 for i in 6:
  oval(lip+Vector3(.15*i-.37,0,.037),Vector3(.108,.052,.151),"86cfc5")
  oval(lip+Vector3(.153*i-.36,-1.26,.18),Vector3(.154,.09,.126),"c6f1de")
 # A branch rill at the head of the crop rows.
 for side:float in [-1.,1.]:
  var x:=9.45 if side>0 else -6.63
  var w:=12.86 if side>0 else 9.67
  var q:=Vector3(x,h+.022,front-6.82)
  box(q,Vector3(w,.065,.29),POOL)
  for z in [-.18,.18]:box(q+Vector3(0,.021,z),Vector3(w,.1,.066),COPPER)

func crop(p:Vector3,w:float,d:float,kind:String,tint:String) -> void:
 var n:=maxi(1,roundi(w/(.6 if kind=="spike" else .85)))
 var count:=maxi(1,roundi(d/.54))
 box(p+U*.02,Vector3(w,.093,d),SOIL)
 for j in n:
  var bed:=p+Vector3((j+.5-n*.5)*w/n,.108,0)
  box(bed,Vector3(w/n*.83,.16,d),"82503a")
  for i in count:
   var at:=bed+Vector3(seed_rng.randf_range(-.09,.09),.046,d*((i+.5)/count-.5))
   var color:=Color(tint).lightened(seed_rng.randf_range(0.,.14))
   if kind=="spike" and i%2==0:
    plants.add("grass",at+Vector3(.13,0,-.15),Vector3(.89,.7,.87),Color("a0b053"),j*.743)
   plants.add(kind,at,Vector3(.93,seed_rng.randf_range(.74,1.19),.93),color,seed_rng.randf()*TAU)
 for z in [-d*.5,d*.5]:
  box(p+Vector3(0,.114,z),Vector3(w,.197,.095),TEAK)
  for side:float in [-1,1]:box(p+Vector3(side*(w*.5-.11),.161,z),Vector3(.095,.33,.137),COPPER)

func orchard_tree(p:Vector3,r:float) -> void:
 pipe(p-U*.24,p+U*(1.42*r),r*.127,TEAK)
 solid(p+U*.634,Vector3(.24,1.26,.24))
 for j in 5:
  var d:=Vector3.RIGHT.rotated(U,j*TAU/5.+p.x)
  var q:=p+(d*.57+U*(1.61+.17*cos(4.*j)))*r
  pipe(p+U*(r*.65),q,.074*r,TEAK)
  var leaf:=Color(["749844","9aa93b","aeba42","6a9541","b3b252"][j])
  oval(q,Vector3(.71,.563,.63)*r,leaf.darkened(.32).to_html(false),.27*cos(j))
  plants.add("leaves",q,Vector3(.799,.668,.718)*r,leaf,j*1.75)
  plants.add("leaves",q+U*.43*r,Vector3(.562,.442,.534)*r,leaf.lightened(.13),j*2.41)
  for k in 3:
   var fruit:=q+(d*.637+d.cross(U)*(.29*(k-1))-U*(.32+.12*cos(5.*k)))*r
   fruit+=d*.067-U*.034
   oval(fruit,Vector3.ONE*.131*r,"f8ad31" if k%2 else "ed6934")
   pipe(fruit,fruit+U*.16,.018,TEAK)
 oval(p+U*.024,Vector3(1.12,.057,.883)*r,"775337")
 for j in 10:
  plants.add("grass",p+Vector3.RIGHT.rotated(U,j*.628)*(.65+.12*cos(j)),Vector3.ONE*.68,Color("9ebc54"),j)
 obstacle(p+U*r*1.32,Vector3(2.41,2.64,2.41)*r)

func glasshouse(art:ShipInterior,x:float,h:float,z:float,half:float,depth:float,caption:String) -> void:
 var center:=Vector3(x,h,z)
 obstacle(center+U*1.88,Vector3(half*2.,3.82,depth))
 # A barrel vault over a walk-through work aisle. The uprights are narrow
 # enough to frame the island through the panes even from inside.
 for side:float in [-1,1]:
  var foot:=center+Vector3(side*half,0,0)
  box(foot+U*.285,Vector3(.163,.57,depth),PATINA)
  solid(foot+U*.91,Vector3(.15,1.82,depth))
  glazing.append(Transform3D(Basis.IDENTITY.scaled(Vector3(.018,1.42,depth)),foot+U*1.22))
  for y in [.14,.51,1.24,1.91]:
   box(foot+U*y,Vector3(.193,.075,depth+.23),TRIM if y!=1.24 else TEAK)
  # Low benches of seedlings, on both sides of the grower's aisle.
  var rack:=center+Vector3(side*(half-.68),.441,0)
  for end in [-1,1]:
   box(rack+Vector3(0,-.22,(depth*.5-.46)*end),Vector3(.64,.44,.127),TEAK)
  box(rack,Vector3(.87,.085,depth-.42),CREAM)
  solid(rack-U*.212,Vector3(.87,.5,depth-.42))
  for i in int(depth/.52)-1:
   var p:=rack+Vector3(0,.046,i*.52-depth*.5+.59)
   pipe(p,p+U*.237,.179,TERRA)
   pipe(p+U*.178,p+U*.242,.198,TRIM)
   plants.add("flower" if i%3 else "rosette",p+U*.204,Vector3(.67,.76,.67),Color("ed99fc" if side<0 else "b8ef75"),i)
 for j in 6:
  var root:=center+Vector3(0,1.91,(float(j)/5.-.5)*depth)
  var tint:=COPPER if j in [0,5] else PATINA
  for side:float in [-1.,1.]:
   var foot:=root+Vector3(half*side,0,0)
   pipe(foot-U*1.94,foot,.066,tint)
  var a:=root+Vector3.RIGHT*half
  for k in range(1,13):
   var b:=root+Vector3(half*cos(k*PI/12.),1.56*sin(k*PI/12.),0)
   pipe(a,b,.085 if j in [0,5] else .045,tint)
   if j==0:
    var mid:=(a+b)*.5+Vector3.BACK*depth*.5
    var angle:=atan2(b.y-a.y,b.x-a.x)
    glazing.append(Transform3D(Basis(Vector3.BACK,angle).scaled_local(Vector3(a.distance_to(b),.016,depth)),mid))
    if k%2==0:pipe(b,b+Vector3.BACK*depth,.038,TRIM)
   a=b
  if j in [1,4]:
   for side in [-1,1]:
    var hook:=root+Vector3(side*(half*.63),1.21,0)
    var pot:=hook-U*1.47
    pipe(hook,pot,.016,DARK)
    pipe(pot,pot+U*.212,.226,COPPER)
    pipe(pot+U*.175,pot+U*.244,.249,TRIM)
    plants.add("leaves",pot+U*.28,Vector3(.37,.251,.36),Color("adc949"),j)
    for k in 4:
     var hang:=pot+Vector3.RIGHT.rotated(U,k*1.57)*.25
     plants.add("leaves",hang-U*.102,Vector3(.138,.247,.133),Color("8eae4d"),k*.43)
  if j in [0,5]:
   box(root,Vector3(half*2+.27,.15,.16),TEAK)
   lantern(root+Vector3(half-.53,-.21,0))
   lantern(root+Vector3(.53-half,-.21,0))
 for side:float in [-1,1]:
  var end:=center+Vector3(side*(half-.44),0,depth*.5+.246)
  pipe(end,end+U*.48,.283,PATINA)
  pipe(end+U*.35,end+U*.534,.304,TRIM)
  plants.add("flower",end+U*.417,Vector3(1.,1.3,1.),Color("f6aab4"),side)
 var sign_pos:=center+Vector3(0,2.36,depth*.5+.091)
 title(art,sign_pos,3.34,caption,43)
 for side in [-1,1]:pipe(sign_pos+Vector3(side*1.19,0,0),sign_pos+Vector3(side*1.19,.98,0),.024,COPPER)

func panes() -> void:
 var m:=MultiMesh.new();m.transform_format=MultiMesh.TRANSFORM_3D
 var pane:=BoxMesh.new();pane.size=Vector3.ONE
 var glass:=StandardMaterial3D.new()
 glass.albedo_color=Color(.31,.88,.93,.205)
 glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 glass.roughness=.29
 pane.material=glass
 m.mesh=pane;m.instance_count=glazing.size()
 for i in glazing.size():m.set_instance_transform(i,glazing[i])
 var group:=MultiMeshInstance3D.new();group.multimesh=m
 group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 group.visibility_range_end=138.
 parent.add_child(group);glazing.clear()

func running_water() -> void:
 var m:=MultiMesh.new();m.transform_format=MultiMesh.TRANSFORM_3D
 var stream:=BoxMesh.new();stream.size=Vector3.ONE
 var surface:=ShaderMaterial.new()
 surface.shader=preload("res://shaders/mill_race.gdshader")
 stream.material=surface
 m.mesh=stream;m.instance_count=sheets.size()
 for i in sheets.size():m.set_instance_transform(i,sheets[i])
 var group:=MultiMeshInstance3D.new();group.multimesh=m
 group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 group.visibility_range_end=115.
 parent.add_child(group);sheets.clear()

func wheels(art:ShipInterior) -> void:
 # Only the two shafts move. Their rims, paddles and canvas stay batched.
 var base_kit:=kit
 var p:=Vector3(2.46,.936,38.24)
 box(Vector3(p.x,.083,38.72),Vector3(1.78,.16,1.51),PATINA)
 box(Vector3(p.x,.168,38.72),Vector3(1.59,.027,1.4),POOL)
 for side in [-1,1]:
  var post:=p+Vector3(.642*side,0,0)
  pipe(post-U*1.54,post+U*.21,.114,TEAK)
  pipe(post+U*.18,post+U*.29,.143,TRIM)
 pipe(p-Vector3.RIGHT*.872,p+Vector3.RIGHT*.872,.12,PATINA)
 solid(p,Vector3(1.63,1.85,1.92))
 rotor=Node3D.new();parent.add_child(rotor);rotor.position=p
 kit=Settlement.new();kit.body.free()
 for i in 14:
  var dir:=U.rotated(Vector3.RIGHT,i*TAU/14.)
  var end:=U.rotated(Vector3.RIGHT,(i+1)*TAU/14.)
  for x:float in [-.52,.52]:
   var axle:=Vector3.RIGHT*x
   pipe(axle+dir*.822,axle+end*.822,.066,COPPER)
   if i%2==0:pipe(axle,axle+dir*.844,.056,PATINA)
  box(dir*.807,Vector3(1.04,.258,.064),TEAK,0.,i*TAU/14.)
 kit.flush(rotor,art,107.)
 kit=base_kit
 var foot:=Vector3(-6.42,STEP*3,4.28)
 pipe(foot-U*3.56,foot-U*.027,2.94,STONE)
 pipe(foot-U*.22,foot,2.86,PATH)
 solid(foot-U*.95,Vector3(4.75,1.9,4.32))
 box(foot+Vector3(0,.774,1.654),Vector3(.963,1.545,.129),DARK)
 for i in 6:
  box(foot+Vector3((i-2.5)*.142,.736,1.739),Vector3(.128,1.397,.039),TEAK)
 for side:float in [-1.,1.]:
  lantern(foot+Vector3(.67*side,1.471,1.594))
 var height:=5.12
 obstacle(foot+U*3.59,Vector3(6.39,9.91,5.56))
 solid(foot+U*2.49,Vector3(2.64,4.98,2.64))
 for j in 10:
  var y:=j*.503
  var r:=1.65-j*.057
  pipe(foot+U*y,foot+U*(y+.51),r,CREAM if j>1 else STONE)
  pipe(foot+U*y,foot+U*(y+.078),r+.029,TEAK if j%3==0 else PATH)
  if j in [3,7]:
   for k in 6:
    var t:=Transform3D(Basis(U,k*TAU/6.),foot+U*(y+.22))
    kit.part(t,Vector3(0,0,r),Vector3(.315,.395,.11),DARK)
    kit.part(t,Vector3(0,0,r+.067),Vector3(.193,.29,.06),"ffda94")
 for i in 9:
  var q:=foot+U*(4.93+i*.181)
  pipe(q,q+U*.195,1.61-i*.184,TERRA if i%2 else "a13e31")
 pipe(foot+U*6.44,foot+U*7.07,.058,COPPER)
 oval(foot+U*6.978,Vector3.ONE*.176,TRIM)
 var hub:=foot+Vector3(0,height,2.12)
 pipe(hub-Vector3.BACK*2.19,hub+Vector3.BACK*.21,.188,TEAK)
 mill=Node3D.new();parent.add_child(mill);mill.position=hub
 kit=Settlement.new();kit.body.free()
 for i in 5:
  var t:=Transform3D(Basis(Vector3.BACK,TAU*i/5.),Vector3.ZERO)
  kit.tube(t,Vector3.ZERO,U*3.66,.072,DARK)
  kit.tube(t,Vector3(-.596,1.14,0),Vector3(-.596,3.64,0),.031,TEAK)
  for j in 8:
   kit.part(t,Vector3(-.33,1.22+j*.306,0),Vector3(.556,.298,.051),TERRA if j in [0,6] else CREAM)
   kit.part(t,Vector3(-.29,1.077+j*.306,.037),Vector3(.727,.035,.052),COPPER)
 oval(Vector3.ZERO,Vector3(.38,.38,.32),PATINA)
 kit.flush(mill,art,222.)
 kit=base_kit

func packing_house(art:ShipInterior) -> void:
 var center:=Vector3(7.42,STEP*2,17.18)
 obstacle(center+U*1.46,Vector3(6.86,3.81,4.28))
 for s:float in [-1,1]:
  for side:float in [-1,1]:
   var p:=center+Vector3(2.94*side,0,1.57*s)
   pipe(p-U*.22,p+U*2.62,.118,PATINA)
   for y in [.1,1.82,2.38]:pipe(p+U*y,p+U*(y+.144),.143,TRIM)
   lantern(p+Vector3(-side*.22,2.,.097))
   solid(p+U*1.16,Vector3(.22,2.32,.22))
  box(center+Vector3(0,2.464,1.64*s),Vector3(6.35,.172,.117),TEAK)
  for j in 17:
   var q:=center+Vector3((j-8)*.381,2.94,1.061*s)
   box(q,Vector3(.385,.127,2.44),TERRA if j%4 else CREAM,0.,.37*s)
   box(q+Vector3(0,-.562,1.077*s),Vector3(.39,.315,.079),TERRA if j%4 else CREAM)
 box(center+U*3.41,Vector3(6.69,.151,.153),TRIM)
 var bench:=center+Vector3(0,.323,.927)
 box(bench,Vector3(4.61,.645,.733),PATINA)
 box(bench+U*.324,Vector3(4.83,.074,.824),PATH)
 solid(bench,Vector3(4.61,.67,.754))
 for j in 19:box(bench+Vector3((j-9)*.243,0,.377),Vector3(.175,.517,.047),TEAK)
 box(DESK_FRUIT,Vector3(.71,.428,.13),INK)
 for i in 4:box(DESK_FRUIT+Vector3(.141*i-.206,0,.093),Vector3(.096,.121+.034*i,.054),"99e4dc")
 display=title(art,center+Vector3(0,1.99,1.634),4.49,"",39)
 shift=title(art,center+Vector3(0,2.573,2.29),3.02,"",34)
 for side:float in [-1.,1.]:
  pipe(center+Vector3(1.22*side,2.56,1.64),center+Vector3(1.22*side,2.56,2.29),.041,TEAK)
  var foot:=center+Vector3(2.446*side,0,.734)
  drum(foot,.242,.512,TEAK)
  plants.add("flower",foot+U*.47,Vector3(.86,1.08,.86),Color("fcc479"),side*1.36)
 for i in 5:
  var stock:=Node3D.new();parent.add_child(stock)
  stock.position=bench+Vector3(-.551+i*.59,.443,0)
  stocks.append(stock)
  var base_kit:=kit
  kit=Settlement.new();kit.body.free()
  box(Vector3.ZERO,Vector3(.556,.17,.63),TEAK)
  for j in 9:
   oval(Vector3((j%3-1)*.169,.129,((j/3)-1)*.184),Vector3.ONE*.093,"eea335" if (j+i)%3 else "c74d2a")
  kit.flush(stock,art,72.)
  kit=base_kit
 box(center+Vector3(0,.134,.092),Vector3(3.66,.268,.742),TEAK)
 solid(center+Vector3(0,.134,.092),Vector3(3.66,.268,.742))
 worker("nursery",center+Vector3(0,.268,.13),1.4,"Kimono_Female",TERRA)

func assembly(node:Node3D,art:ShipInterior,layer:int) -> Array[Callable]:
 seed_rng.seed=44712;plants.rng.seed=44713
 parent.name="CinderTerraces";node.add_child(parent);parent.position=OFFSET
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 return [build_beds,build_glass.bind(art),sow_rows,build_market.bind(art),finish_terraces.bind(art)]

func build_beds() -> void:
 # Level apron joins all three ramps to the landing ring.
 box(Vector3(2.25,-.14,38.9),Vector3(32.5,.265,1.84),PATH)
 solid(Vector3(2.25,-.13,38.9),Vector3(32.5,.26,1.84))
 for i in 26:
  box(Vector3(1.25*i-13.38,-.02,38.9),Vector3(1.23,.048,1.78),PATH if i%3 else "cfa275")
 for row in 3:
  foundation(row);channel(row)

func build_glass(art:ShipInterior) -> void:
 # The first glasshouse straddles the route from the landing ring.
 glasshouse(art,-1.76,STEP,29.27,3.39,3.78,"STARBLOOM")
 glasshouse(art,11.71,STEP*3,12.28,3.52,5.58,"NURSERY")

func sow_rows() -> void:
 for j in 4:
  crop(Vector3(-10.33+2.05*j,STEP,34.37),1.72,5.51,"spike","f7c147")
  crop(Vector3(-10.22+2.13*j,STEP*2,23.25),1.82,5.76,"flower","c392ff" if j%2 else "dd89b7")
 for x in [5.13,8.34,11.53,14.47]:
  for z in [32.83,36.24]:
   orchard_tree(Vector3(x,STEP,z),seed_rng.randf_range(.93,1.31))
 for x in [4.9,7.77,10.64,13.51]:
  crop(Vector3(x,STEP*2,23.18),2.43,5.88,"rosette","b1e86a" if x<9. else "76b474")
 for x in [4.48,6.56]:crop(Vector3(x,STEP*3,12.22),1.71,5.78,"spike","fac35b")
 for x in [-10.,-6.9,-3.68]:orchard_tree(Vector3(x,STEP*3,13.51),1.12)

func build_market(art:ShipInterior) -> void:
 for post in [["lower",29.],["middle",18.],["upper",7.]]:
  var z:float=post[1]
  var h:=roundf((40.-z)/11.)*STEP
  var a:=Vector3(-11.,h, z+.78)
  for i in 3:
   var bin:=a+Vector3(.51*i,0,0)
   crate(bin,.442,COPPER)
   for k in 4:
    oval(bin+Vector3((k%2-.5)*.174,.448,((k>>1)-.5)*.179),Vector3.ONE*.097,TERRA if i==1 else TRIM)
  worker(post[0],a+Vector3(2.58,0,-1.08),1.51,"Casual_Female" if z>10 else "OldClassy_Male",PATINA)
 worker("spring",Vector3(9.59,STEP,29.12),2.16,"OldClassy_Male",TRIM)
 # Spring basin behind the upper promenade.
 var spring:=Vector3(2.46,STEP*3,5.53)
 pipe(spring-U*4.,spring+U*.31,1.31,STONE)
 pipe(spring+U*.303,spring+U*.36,1.22,TRIM)
 pipe(spring+U*.355,spring+U*.384,1.11,POOL)
 pipe(spring,spring+U*1.25,.231,PATINA)
 pipe(spring+U*1.08,spring+U*1.22,.63,COPPER)
 for i in 8:
  var d:=Vector3.RIGHT.rotated(U,TAU*i/8.)
  pipe(spring+d*.57+U*1.19,spring+d*.81+U*.37,.042,"99e4dc")
 solid(spring,Vector3(2.37,.73,2.33))
 for x in [-12.,-9.,-3.,.1,5.,8.,11.,14.,17.]:
  var p:=Vector3(x,STEP*3,5.28)
  pipe(p-U*.12,p+U*.68,.07,PATINA)
  lantern(p+U*.871)
 for x in [-6.76,10.85]:
  box(Vector3(x,STEP*3+.56,5.28),Vector3(14.93,.092,.117),TEAK)
 packing_house(art)

func finish_terraces(art:ShipInterior) -> void:
 wheels(art)
 panes()
 running_water()
 plants.flush(parent,true)
 kit.flush(parent,art,268.);kit.batches.clear()

func duty(value:bool) -> void:
 if active==value:return
 active=value
 for actor in crew:actor.duty(value)

func tick(world,site:int,nearby:bool) -> void:
 var time:float=world.now+world.fraction
 mill.rotation.z=-time*.29
 rotor.rotation.x=time*1.22
 duty(nearby)
 if not active:return
 for actor in crew:actor.step(time)
 if sample_time==world.now:return
 sample_time=world.now
 var district:Dictionary=world.districts[site]
 var available:=Vector2i.ZERO
 for i in 2:
  var good:int=district.output if i==0 else district.need
  available[i]=maxi(0,world.ports[str(site)].stock[good]-world.reserved_exports(site,good))
 if supplies==available:return
 supplies=available
 display.text="FRUIT & HERBS   /   %d AVAILABLE"%supplies.x
 shift.text="FULL HARVEST" if supplies.y>=world.League.shift_cost(district) else "LOW SUPPLIES"
 for i in stocks.size():stocks[i].visible=i*world.LOT<supplies.x
