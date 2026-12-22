# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## One works, from the winding house to the thermal caves.
const Plan=preload("res://scripts/kiln_plan.gd")
const Worker=preload("res://scripts/shift_worker.gd")
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const SEAM:=Plan.VEIN
const DESK_ORE:=Plan.DESK
const BASALT:="342c3c"
const PLATE:="345260"
const GREEN:="278687"
const OCHRE:="f4a33f"
const OXIDE:="ae4c32"
const ROCK:="69413c"
const LIME:="99e4dc"
const LAMP:="ffda94"
var bounds:Array[AABB]=[]
var crew:Array=[]
var lifts:Array[AnimatableBody3D]=[]
var carts:Array[Node3D]=[]
var loads:Array[Node3D]=[]
var wheel:Node3D
var ore_label:Label3D
var shift_label:Label3D
var shift_tick:=-1
var active:=false
var dice:=RandomNumberGenerator.new()

func hull(p:Vector3,s:Vector3) -> void:
 bounds.append(AABB(p-s*.5,s))

func block(at:Vector3,extent:Vector3,tint:String) -> void:
 box(at,extent,tint);solid(at,extent)

func plaque(art:ShipInterior,p:Vector3,angle:float,width:float,text:String,size:=40) -> Label3D:
 var frame:=Transform3D(Basis(U,angle),p)
 kit.part(frame,Vector3.ZERO,Vector3(width,.524,.118),INK)
 for y in [-.237,.237]:kit.part(frame,U*y,Vector3(width,.044,.14),OCHRE)
 art.label(parent,text,frame*(Z*.066),angle,size,Color(CREAM))
 var label:Label3D=parent.get_child(-1)
 label.visibility_range_end=60.
 return label

func crewman(post:String,p:Vector3,span:float,rank:String,tint:String,yaw:=0.) -> void:
 var person:=Worker.new()
 person.place(parent,p,span,rank,Color(tint),crew.size()*4.23,"kiln/stand/"+post,"fitter")
 person.rotation.y=yaw;crew.append(person)

func chips(p:Vector3,size:float,ore:=false) -> void:
 for j in 5:
  var r:=size*dice.randf_range(.34,.68)
  var at:=p+(X*dice.randf_range(-.48,.48)+Z*dice.randf_range(-.31,.31))*size+U*r*.2
  var tint:String=[BASALT,ROCK,"56424a","904e3d","ab6247"][j]
  if ore:tint=["274454","537683","497480","39606a","a1b6bb"][j]
  box(at,Vector3(r,r*.9,r*.94),tint,dice.randf_range(-.8,.8),dice.randf_range(-.7,.7))

func quarry(layer:int) -> void:
 preload("res://scripts/kiln_cut.gd").new().build(parent,layer)
 for row in range(1,4):
  var radius:=5.+row*4.
  var last:Vector3
  for i in range(0,Plan.STEPS+1,2):
   var foot:=Plan.bench(row,radius+.19,i)
   if i>=row*18-14 and i<=row*18+3:
    hull(Plan.bench(row,radius+2.,i)-U*1.57,Vector3(4.78,3.74,4.78))
   if i<4 or i>=Plan.STEPS-2:continue
   if i>(row-1)*18+4:
    pipe(foot-U*.12,foot+U*.66,.055,PLATE)
    pipe(foot+U*.52,foot+U*.723,.064,OCHRE)
    if i%8==0:box(foot+U*.77,Vector3(.15,.154,.17),LAMP)
    if last!=Vector3.ZERO:
     for y in [.34,.62]:pipe(last+U*y,foot+U*y,.034,PLATE if y<.5 else OCHRE)
    last=foot
    if i%4==2:
     var base:=Plan.bench(row-1,radius-.46,i)
     chips(base,.82 if row>1 else 1.28,i%12==2)
   var stripe:=Plan.bench(row,radius+2.,i)
   var next:=Plan.bench(row,radius+2.,i+1)
   pipe(stripe+U*.015,next+U*.015,.035,CREAM)
  # The exposed outer face is part of the flight envelope, independent
  # of the height of the original terrain under the ramp.
  for i in range(row*18+4,Plan.STEPS+1,4):
   var at:=Plan.bench(row,radius+2.,i)
   hull(at-U*at.y*.5,Vector3(5.7,at.y+1.,5.7))


func panel(p:Vector3,w:float,d:float) -> void:
 block(p-U*.19,Vector3(w,.38,d),PLATE)
 for s:float in [-1,1]:
  box(p+X*s*(w*.5-.084),Vector3(.127,.032,d),OCHRE)

func track(p:Vector3,axis:Vector3,length:float,art:ShipInterior) -> void:
 var frame:=Transform3D(Basis(U,atan2(-axis.z,axis.x)),p)
 for side:float in [-1.,1.]:
  kit.part(frame,Vector3(0,.077,side*.449),Vector3(length,.093,.077),"929699")
  kit.part(frame,Vector3(0,.121,side*.449),Vector3(length,.024,.097),"c8b598")
 for j in int(length/.61):
  kit.part(frame,Vector3((j+.5)*.61-length*.5,.02,0),Vector3(.149,.076,1.46),TEAK)
 var car:=Node3D.new();parent.add_child(car);car.transform=frame;carts.append(car)
 car.set_meta("origin",p);car.set_meta("dir",axis);car.set_meta("range",length*.5-1.56)
 var base:=kit
 kit=Settlement.new();kit.body.free()
 box(U*.387,Vector3(1.85,.172,1.07),INK)
 for side:float in [-1.,1.]:
  for x:float in [-.669,.669]:
   var axle:=Vector3(x,.259,side*.45)
   pipe(axle-Z*.087,axle+Z*.087,.161,IRON)
   pipe(axle-Z*.111,axle+Z*.111,.084,BRASS)
  box(Vector3(0,.674,.534*side),Vector3(1.77,.609,.097),OXIDE,0.,.23*side)
  box(Vector3(0,1.016,.622*side),Vector3(1.93,.077,.119),CREAM)
  box(Vector3(.857*side,.709,0),Vector3(.1,.647,1.14),OXIDE,-.16*side)
  for i in 3:box(Vector3((i-1)*.64,.694,.592*side),Vector3(.082,.69,.086),TEAK,0.,.23*side)
 kit.flush(car,art,116.)
 var load_node:=Node3D.new();car.add_child(load_node);loads.append(load_node)
 kit=Settlement.new();kit.body.free()
 for x in [-.51,0,.51]:chips(Vector3(x,.941,0),.72,true)
 kit.flush(load_node,art,105.);kit=base

func portal(p:Vector3,rot:float,width:float,h:float,index:int) -> void:
 var f:=Transform3D(Basis(U,rot),p)
 for side:float in [-1.,1.]:
  var end:=X*(width/2.-.25)*side
  kit.part(f,end+U*(h*.5),Vector3(.214,h,.226),PLATE)
  kit.tube(f,end+U*(h-1.29),end-X*side*.862+U*(h-.26),.098,OXIDE)
  kit.part(f,end+U*.62,Vector3(.273,.73,.265),OCHRE)
  for j in 3:kit.part(f,end+U*(.41+j*.199),Vector3(.278,.069,.268),INK)
  kit.part(f,end-X*side*.246+U*1.65,Vector3(.073,.66,.11),LIME if index%3==0 else LAMP)
 kit.part(f,U*(h-.146),Vector3(width,.284,.289),IRON)
 kit.part(f,U*(h-.364),Vector3(1.63,.094,.206),LAMP)
 if index%3==0:
  var light:=OmniLight3D.new();light.position=p+U*(h-.72)
  light.light_color=Color("ffc997") if index%2 else Color("8fdefb")
  light.omni_range=5.8;light.light_energy=1.31;light.shadow_enabled=false
  light.distance_fade_enabled=true;light.distance_fade_begin=15.;light.distance_fade_length=6.
  parent.add_child(light)

func drifts(art:ShipInterior) -> void:
 # The haul road runs behind the ore face. Its northern branch loops back
 # into the main drift, independently of the lift or a moving wagon.
 var bed:=U*Plan.LOW
 for rect:Rect2 in [Plan.FLOOR,Rect2(-37,16,4,9.8),Rect2(-79,12,6,13.8),Rect2(-62,12,6,13.8),Plan.NORTH]:
  var p:=Vector3(rect.get_center().x,Plan.LOW,rect.get_center().y)
  var size:=Vector3(rect.size.x,.36,rect.size.y)
  block(p-U*.18,size,"564148")
  if rect.position.x==-37.:
   p+=Z*2.;size.z-=4.
  block(p+U*4.48,size,BASALT)
 for wall:Rect2 in [Rect2(-79.3,12,.3,20.2),Rect2(-79,32.2,46,.32),Rect2(-79,11.7,23,.3),
    Rect2(-56,12,.3,13.8),Rect2(-56,25.5,19,.3),Rect2(-73,18,11,7.8)]:
  block(Vector3(wall.get_center().x,Plan.LOW+2.15,wall.get_center().y),Vector3(wall.size.x,4.3,wall.size.y),ROCK)
 block(Vector3(-32.86,Plan.LOW+2.15,29),Vector3(.28,4.3,6.4),ROCK)
 for side:float in [-1.,1.]:
  block(Vector3(-35+side*2.06,Plan.LOW*.5,20.9),Vector3(.12,-Plan.LOW,9.8),BASALT)
 block(Vector3(-35,-3.15,20.13),Vector3(4.,6.3,.26),PLATE)
 for i in 12:
  var p:=bed+Vector3(-77.35+i*3.85,0,29)
  portal(p,PI/2.,6.4,4.3,i)
  if i<11:
   for y in [.39,.83,3.44]:pipe(p+Vector3(0,y,2.77),p+Vector3(3.85,y,2.77),.118,OXIDE if y<1 else GREEN)
   box(p+Vector3(1.9,.012,-.11),Vector3(1.83,.02,.067),OCHRE)
  if i>5 and i<10:chips(p+Vector3(1.6,.12,-2.71),1.15)
 for i in 6:portal(Vector3(-77+3.8*i,Plan.LOW,15),PI/2.,6.,4.3,i+1)
 for x in [-76.,-59.]:
  for i in 2:portal(Vector3(x,Plan.LOW,20+i*4),0,6.,4.3,i+2)
  for side:float in [-1.,1.]:
   var v:=Vector3(x+2.44*side,Plan.LOW+3.68,17.)
   pipe(v,v+Z*9.,.157,OXIDE)
   for i in 3:chips(v+Z*(1.73+i*2.6)-U*3.55,.93,true)
 for i in 15:
  var p:=Vector3(-78+i*1.46,Plan.LOW,12.57)
  chips(p,1.56,i%4==3)
  for j in 3:
   box(p+U*dice.randf_range(.48,1.66)+X*(j-1)*.38,Vector3(.29,2.22,.321),
    ["467986","90dfd8","52647b"][j],dice.randf_range(-.42,.42))
 for i in 40:
  var ore:=Vector3(-78.44+i*1.13,Plan.LOW,31.94)
  box(ore+U*2.24,Vector3(1.31,4.77,dice.randf_range(.43,.97)),[ROCK,"70433d","77453e"][i%3],.14*sin(i),.02)
 for x in [-72.16,-67.93]:
  chips(Vector3(x,Plan.LOW,26.49),1.36,true)
  box(Vector3(x,Plan.LOW+1.07,26.23),Vector3(.61,2.56,.694),PLATE,-.27 if x< -70 else .27)
 track(Vector3(-56,Plan.LOW,31.13),X,39.,art)
 for i in 21:
  var a:=Vector3(-77.2+i*1.94,Plan.LOW,30.17)
  pipe(a,a+U*.87,.053,IRON)
  if i<20:
   for y in [.39,.79]:pipe(a+U*y,a+U*y+X*1.94,.041,OCHRE)
 solid(Vector3(-57.8,Plan.LOW+.39,30.17),Vector3(38.88,.78,.11))
 for i in range(5,9):
  var panel_at:=Vector3(-74.2+i*4.12,Plan.LOW+2.24,25.97)
  for j in 3:box(panel_at+Vector3((j-1)*.272,0,.024),Vector3(.127,.637,.072),OCHRE,-.44)
 portal(Vector3(-35,Plan.LOW,24),0.,4.,4.3,0)
 plaque(art,Vector3(-35,Plan.LOW+3.15,24),0.,3.17,"LIFT   /   HOT SPRINGS")
 plaque(art,Vector3(-35,Plan.LOW+3.15,24),PI,3.17,"MAGNETITE    >")
 plaque(art,Plan.VEIN+U*2.55+Z*.05,0.,3.66,"04    /    MAGNETITE")
 plaque(art,Vector3(-61.9,Plan.LOW+3.1,29.),-PI/2,2.78,"EXIT   /   LIFT")
 plaque(art,Vector3(-62,Plan.LOW+3.1,29.),PI/2,2.78,"04    /    ORE")
 crewman("lower",Vector3(-66,Plan.LOW,26.51),.57,"OldClassy_Male",OCHRE)
 for i in 6:crate(Vector3(-72.5+i*.73,Plan.LOW,17.51),.61,TEAK if i%2 else GREEN)

func hoist(art:ShipInterior,layer:int,p:Vector3,top:float,bottom:float,w:float) -> void:
 var low:=p+U*bottom
 var high:=p+U*top
 var h:=top-bottom+3.95
 var cage:=AnimatableBody3D.new()
 cage.name="Mine cage" if bottom<0 else "Rim lift"
 cage.sync_to_physics=false;cage.collision_layer=layer;cage.collision_mask=0
 parent.add_child(cage);cage.position=p;lifts.append(cage)
 var floor_shape:=CollisionShape3D.new()
 var deck:=BoxShape3D.new();deck.size=Vector3(w-.15,.19,w-.13)
 floor_shape.shape=deck;floor_shape.position.y=-.095;cage.add_child(floor_shape)
 var base:=kit
 kit=Settlement.new();kit.body.free()
 box(-U*.095,deck.size,IRON)
 for s:float in [-1.,1.]:
  box(Z*(w/2.-.2)*s,Vector3(w-.22,.036,.137),OCHRE)
  var side:=X*(w/2.-.34)*s
  box(side+U*.48,Vector3(.115,.96,w-.59),GREEN)
  for i in 7:box(side+Vector3(0,.61,(i-3)*.34),Vector3(.154,.483,.083),LIME)
  for z:float in [-1.,1.]:pipe(side+Z*z*1.11,side+Z*z*1.11+U*2.85,.066,OCHRE)
  pipe(side+U,side+U+Z*1.4,.061,OCHRE)
  pipe(side+U,side+U-Z*1.4,.061,OCHRE)
 box(U*2.86,Vector3(w-.44,.115,2.64),PLATE)
 box(U*2.79,Vector3(1.68,.088,.31),LAMP)
 kit.flush(cage,art,110.);kit=base
 for s:float in [-1.,1.]:
  var foot:=low+X*(w/2.-.126)*s
  for z:float in [-1.,1.]:
   block(foot+U*h*.5+Z*z*1.49,Vector3(.2,h,.21),IRON)
   pipe(foot+Z*z*1.26,foot+U*h+Z*z*1.26,.053,BRASS)
   for i in 5:
    var a:=foot+U*(2.83*i)
    pipe(a+Z*z*1.47,a+Z*(-1.47*z)+U*2.83,.073,OXIDE)
  pipe(foot+U*.1,foot+U*h,.078,LIME)
 box(high+U*3.97,Vector3(w+.44,.21,3.65),GREEN)
 for j in 3:
  var axle:=high+U*4.39+X*(j-1)*1.11
  pipe(axle-X*.5,axle+X*.5,.341,INK)
  for s:float in [-1.,1.]:pipe(axle+X*s*.41,axle+X*s*.49,.418,OCHRE)
 var legend:="MINE   /   04" if bottom<0 else "RIM   /   03"
 plaque(art,high+Vector3(0,3.46,1.55),0.,w-.44,legend)
 if bottom<0:
  plaque(art,low+Vector3(0,3.39,-1.62),PI,w-.44,"LIFT TO YARD")
 else:
  plaque(art,low+Vector3(0,3.46,1.55),0.,w-.44,legend)
  panel(high-Z*3.06,3.48,2.94)
 hull(p+U*(top+4.9)*.5,Vector3(w+.4,top+4.9,3.82))

func call_empty_lifts(foot:Vector3,delta:float) -> void:
 # A visitor can take a different way back. Bring an unattended platform
 # to that entrance before the visitor reaches the open shaft.
 for i in 2:
  var at:=Plan.SHAFT if i==0 else Plan.SKY
  var end:=Plan.LOW if i==0 else Plan.RISE*3.
  var d:=foot-at
  if absf(d.x)>5. or absf(d.z)>12.:continue
  var landing:=0. if absf(d.y)<1. else end
  if absf(d.y-landing)>1. or lifts[i].position.y==landing:continue
  var distance:=Vector2(d.x,d.z).length()
  lifts[i].position.y=landing if distance<3.6 else move_toward(lifts[i].position.y,landing,delta*9.)

func nearby(at:Vector3) -> String:
 var foot:=parent.to_local(at)
 if foot.distance_to(Plan.DESK)<1.64:return "ore_exchange"
 for i in 2:
  var d:=foot-(Plan.SHAFT if i==0 else Plan.SKY)
  if absf(d.x)>1.54 or absf(d.z)>3.54:continue
  if absf(d.y)<.96 or absf(d.y-(Plan.LOW if i==0 else Plan.RISE*3.))<.96:
   return "pit_lift" if i==0 else "rim_lift"
 return ""

func caption(action:String,at:Vector3) -> String:
 var y:=parent.to_local(at).y
 if action=="ore_exchange":return "Metal · Local cargo"
 if action=="pit_lift":return "Mine gallery" if y>Plan.LOW*.5 else "Return to yard"
 return "Quarry rim" if y<Plan.RISE*1.5 else "Return to yard"

func target(action:String,at:Vector3) -> Vector3:
 if action=="ore_exchange":return parent.to_global(Plan.DESK)
 var p:=Plan.SHAFT if action=="pit_lift" else Plan.SKY
 p.y=parent.to_local(at).y+.91
 return parent.to_global(p)

func ride(home,action:String) -> void:
 var cage:=lifts[0 if action=="pit_lift" else 1]
 var other:=Plan.LOW if action=="pit_lift" else Plan.RISE*3.
 var ground:=absf(parent.to_local(home.walker.global_position).y)<1.
 cage.position.y=0. if ground else other
 home._ride(cage,other if ground else 0.)

func refinery(art:ShipInterior) -> void:
 # Sintering stacks, hot metal line and the raised dispatch office.
 var center:=Vector3(-51.62,0,27.72)
 block(center+U*1.52,Vector3(6.54,3.04,6.21),PLATE)
 hull(center+U*3.75,Vector3(6.69,7.5,6.25))
 for side:float in [-1.,1.]:
  var base:=center+X*side*1.54-Z*.96
  for i in 2:
   var flue:=base-Z*i*3.65
   var h:=8.27+(side+1.)*1.43+i*2.1
   drum(flue,1.166,4.74,GREEN if i==0 else INK)
   pipe(flue+U*4.6,flue+U*5.54,.972,BRASS)
   pipe(flue+U*5.3,flue+U*h,.71,OXIDE)
   for j in 3:pipe(flue+U*(h-.41-j*.91),flue+U*(h-.145-j*.91),.73,CREAM)
   pipe(flue+U*h,flue+U*(h+.21),.812,INK)
   pipe(flue+U*h,flue+U*(h+.234),.697,LAMP)
   hull(flue+U*h*.5,Vector3(2.21,h+.3,2.21))
   if i==1:solid(flue+U*2.38,Vector3(2.19,4.78,2.19))
   for j in 8:
    var d:=(X*cos(j*PI/4)+Z*sin(j*PI/4))*1.125
    pipe(flue+d,flue+d+U*4.66,.081,IRON)
  var face:=base+Z*3.48
  block(face+U*3.75,Vector3(2.99,4.86,2.09),OXIDE)
  box(face+U*6.19,Vector3(3.07,.23,2.21),BRASS)
  for j in 6:box(face+U*(3.07+j*.219)+Z*1.05,Vector3(2.36,.112,.073),LAMP if j%3 else OCHRE)
  plaque(art,face+U*5.38+Z*1.08,0.,2.27,"K   /   0%d"%(1 if side<0 else 2))
  for s:float in [-1.,1.]:
   var a:=face+X*s*1.35+Z*1.12
   pipe(a,a+U*5.8,.107,IRON)
   pipe(a+U*5.8,a+U*6.57-Z*.71,.107,IRON)
   pipe(a+U*6.57-Z*.71,a+U*6.57-Z*2.74,.107,IRON)
  var trunk:=center+X*side*3.58
  for i in 3:
   var a:=trunk+U*(1.43+i*.48)
   pipe(a-Z*5.,a+Z*2.94,.176,BRASS if i==2 else GREEN)
   pipe(a+Z*2.94,a+Z*3.37-U*.48,.176,BRASS)
   pipe(a+Z*3.37-U*.48,trunk+Z*3.37,.176,PLATE)
  for i in 8:pipe(trunk+Z*(i-4)-U*.1,trunk+Z*(i-4)+U*2.76,.066,IRON)
 var kiosk:=Vector3(-53.84,0,33.51)
 block(kiosk+U*.129,Vector3(6.71,.258,2.31),PLATE)
 block(kiosk+Z*.817+U*.434,Vector3(6.66,.798,.541),GREEN)
 box(kiosk+Z*.817+U*.84,Vector3(6.78,.086,.59),CREAM)
 block(kiosk+U*1.08-Z*1.12,Vector3(6.66,2.16,.19),INK)
 box(kiosk+U*2.17,Vector3(7.11,.199,2.97),GREEN)
 box(kiosk+U*2.03+Z*1.35,Vector3(6.95,.111,.12),LAMP)
 hull(kiosk+U*1.34,Vector3(7.12,2.68,3.07))
 for x in [-3.24,-.07,3.24]:
  pipe(kiosk+X*x+Z*.44,kiosk+X*x+Z*.44+U*2.08,.074,BRASS)
  solid(kiosk+X*x+Z*.46+U,Vector3(.14,2.,.148))
 for i in 12:box(kiosk+Vector3(-3.+i*.54,.475,1.11),Vector3(.059,.499,.067),IRON)
 for i in 4:
  for j in 2:box(kiosk+Vector3(.51+.581*i,.913+j*.115,.822),Vector3(.471,.104,.27),"9ca9bf")
 ore_label=plaque(art,kiosk+Vector3(-1.41,2.37,1.33),0.,4.03,"METAL   /   DISPATCH")
 shift_label=plaque(art,kiosk+Vector3(2.03,2.37,1.33),0.,2.63,"REFINERY")
 crewman("kiosk",kiosk+Vector3(-1.46,.258,-.22),.86,"Casual_Female",OCHRE)
 crewman("mill",Vector3(-49.72,0,36.73),1.9,"OldClassy_Male",GREEN)
 for i in 5:
  var v:=Vector3(-47.33+(i%2)*.79,0,27.52+i*1.11)
  crate(v,.91,TEAK);solid(v+U*.46,Vector3(.9,.91,.9))
  if i%2==0:crate(v+U*.93,.74,OXIDE)
 for i in 17:
  box(Vector3(-58.22+i*.89,.014,39.8),Vector3(.684,.029,.084),CREAM)
 track(Vector3(-63,0,45.29),X,33.,art)
 # Gantry at the receiving end of the surface line.
 var crane:=Vector3(-50.18,0,45.28)
 for side:float in [-1.,1.]:
  var at:=crane+Z*side*1.52
  for s:float in [-1.,1.]:
   block(at+X*s*1.68+U*2.15,Vector3(.264,4.3,.264),OXIDE)
   pipe(at+X*s*1.68,at-X*s*1.68+U*3.93,.073,BRASS)
  box(at+U*4.13,Vector3(7.48,.475,.272),OCHRE)
 hull(crane+U*2.31,Vector3(7.48,4.62,3.4))
 box(crane+U*4.48,Vector3(1.67,.49,3.66),PLATE)
 for x in [-.44,.44]:pipe(crane+X*x+U*4.29,crane+X*x+U*2.23,.053,INK)
 drum(crane+U*1.99,.68,.677,GREEN)

func assembly(node:Node3D,art:ShipInterior,layer:int) -> Array[Callable]:
 dice.seed=81911
 parent.name="KilnWorks";node.add_child(parent)
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 return [quarry.bind(layer),drifts.bind(art),refinery.bind(art),excavator.bind(art),yard.bind(art),
  hoist.bind(art,layer,Plan.SHAFT,0.,Plan.LOW,4.),hoist.bind(art,layer,Plan.SKY,Plan.RISE*3.,0.,3.56),
  finish_works.bind(art)]

func finish_works(art:ShipInterior) -> void:
 kit.flush(parent,art,178.);kit.batches.clear()

func duty(value:bool) -> void:
 if active==value:return
 active=value
 for actor in crew:actor.duty(value)

func tick(world,site:int,nearby_works:bool) -> void:
 duty(nearby_works)
 if not active:return
 var time:float=world.now+world.fraction
 wheel.rotation.z=-time*.52
 for actor in crew:actor.step(time)
 for i in carts.size():
  var car:=carts[i]
  var phase:=fposmod(time*(.178+i*.059)+i*2.31,TAU)
  car.position=car.get_meta("origin")-car.get_meta("dir")*(float(car.get_meta("range"))*cos(phase))
  loads[i].visible=phase<PI
 if shift_tick==world.now:return
 shift_tick=world.now
 var district:Dictionary=world.districts[site]
 var available:=Vector2i.ZERO
 for i in 2:
  var good:int=district.output if i==0 else district.need
  available[i]=maxi(0,world.ports[str(site)].stock[good]-world.reserved_exports(site,good))
 ore_label.text="METAL   /   %d AVAILABLE"%available.x
 shift_label.text="REFINING" if available.y>=world.League.shift_cost(district) else "LOW SUPPLIES"

func excavator(art:ShipInterior) -> void:
 # The cutting end faces the exposed rock, away from the walking line.
 var base:=Plan.PIT+Vector3(1.39,0,1.)
 var hub:=base+Vector3(-6.91,2.09,0)
 var counter:=base+Vector3(3.94,4.78,0)
 solid(base+U*1.44,Vector3(5.32,2.88,3.39))
 solid(hub+U*.05,Vector3(4.13,4.04,1.54))
 hull(base+U*3.66,Vector3(8.37,7.39,3.44))
 hull(hub+U*.46,Vector3(4.61,4.96,1.72))
 for side:float in [-1.,1.]:
  var at:=base+Z*1.15*side
  box(at+U*.55,Vector3(4.13,1.01,.88),INK)
  for j in 6:
   var a:=at+X*(j-2.5)*.777+U*.55
   pipe(a-Z*.456,a+Z*.456,.531,INK)
   pipe(a-Z*.48,a+Z*.48,.372,IRON)
   pipe(a-Z*.504,a+Z*.504,.141,BRASS)
  for i in 15:box(at+X*(i-7)*.283+U*.13,Vector3(.219,.19,.958),PLATE)
  var mast:=base+Z*side*.95
  for s:float in [-1.,1.]:
   pipe(mast+X*s*1.68+U*2.23,mast+U*7.12,.167,OCHRE)
   pipe(mast+X*s*.53+U*5.65,mast+U*7.12,.198,INK)
  pipe(mast+U*7.12,counter+Z*side*.79,.065,INK)
  pipe(mast+U*7.12,hub+Z*side*.77+X*1.05,.065,INK)
  var beam:=Z*side*.722
  for y in [-.32,.46]:pipe(hub+beam+U*y,counter+beam+U*y,.124,OCHRE)
  for i in 14:
   var a:=hub.lerp(counter,i/14.)+beam
   var b:=hub.lerp(counter,(i+1)/14.)+beam
   pipe(a+U*(.46 if i%2 else -.32),b+U*(-.32 if i%2 else .46),.072,OXIDE)
  pipe(mast+U*7.14-Z*.21,mast+U*7.14+Z*.21,.318,BRASS)
 drum(base+U*1.,1.59,.71,IRON)
 box(base+U*1.91,Vector3(5.33,.51,3.38),OCHRE)
 box(base+U*2.47,Vector3(5.07,.615,3.12),GREEN)
 box(counter-U*.515,Vector3(2.82,2.,2.44),OXIDE)
 for j in 6:box(counter+Vector3((j-2.5)*.424,-.49,1.23),Vector3(.234,1.24,.093),PLATE)
 var cab:=base+Vector3(-1.37,3.54,1.19)
 box(cab,Vector3(1.91,1.76,1.61),OCHRE)
 for j in 3:box(cab+Vector3((j-1)*.604,.21,.815),Vector3(.526,.869,.061),INK)
 box(cab-X*.968+U*.21,Vector3(.064,.869,1.38),INK)
 box(cab+U*.935,Vector3(2.17,.153,1.92),CREAM)
 for s:float in [-1.,1.]:box(cab+Z*.86+X*s*.656-U*.58,Vector3(.44,.179,.099),LAMP)
 plaque(art,base+Z*1.66+U*2.47,0.,2.39,"KILN    /    06")
 var saved:=kit
 kit=Settlement.new();kit.body.free()
 wheel=Node3D.new();parent.add_child(wheel);wheel.position=hub
 for s:float in [-1.,1.]:
  pipe(Z*s*.46,Z*s*.536,.564,BRASS)
  for i in 12:
   var dir:=(X.rotated(Z,i*TAU/12.))
   pipe(Z*s*.456,dir*1.57+Z*s*.456,.113,IRON)
   pipe(dir*1.514+Z*s*.456,dir.rotated(Z,TAU/12.)*1.514+Z*s*.456,.114,OCHRE)
 for i in 12:
  var tr:=Transform3D(Basis(Z,i*TAU/12.),Vector3.ZERO)
  kit.part(tr,X*1.68,Vector3(.397,.565,1.17),OXIDE)
  kit.part(tr,X*1.91+U*.217,Vector3(.23,.15,1.24),BRASS)
 kit.flush(wheel,art,138.);kit=saved
 for j in 9:chips(hub+Vector3(dice.randf_range(-.88,.49),-2.,(j-4.)*.67),1.59,j%3==1)

func yard(art:ShipInterior) -> void:
 # Hopper at the loading end and a covered receiving crane at the other.
 var hopper:=Vector3(-76.61,0,45.29)
 for d:float in [-1.,1.]:
  for s:float in [-1.,1.]:
   var at:=hopper+X*d*1.47+Z*s*1.46
   block(at+U*1.51,Vector3(.214,3.02,.214),PLATE)
   pipe(at,hopper-X*d*1.47+Z*s*1.46+U*2.6,.081,BRASS)
  box(hopper+Z*d*1.39+U*3.19,Vector3(3.29,1.44,.22),GREEN,0.,d*.35)
  box(hopper+X*d*1.49+U*3.19,Vector3(.24,1.44,3.27),GREEN,-d*.32)
 box(hopper+U*3.85,Vector3(3.63,.19,3.61),OCHRE)
 for i in 7:chips(hopper+U*3.93+Vector3(dice.randf_range(-1.,1.),0,dice.randf_range(-1.,1.)),1.28,true)
 hull(hopper+U*2.29,Vector3(3.64,4.59,3.65))
 for i in 11:
  var at:=Vector3(-74.+i*2.16,0,43.99)
  pipe(at,at+U*.94,.082,INK)
  if i<10:
   pipe(at+U*.82,at+U*.82+X*2.16,.056,OCHRE)
   pipe(at+U*.41,at+U*.41+X*2.16,.037,INK)
 solid(Vector3(-63.2,.44,43.99),Vector3(21.68,.88,.146))
 for x in [-58.58,-50.07,-72.35,-79.48]:
  var at:=Vector3(x,0,37.52 if x> -63 else 41.62)
  pipe(at,at+U*3.54,.076,IRON)
  pipe(at+U*3.54,at+U*3.54+Z*.87,.062,BRASS)
  box(at+U*3.49+Z*.75,Vector3(.57,.163,.379),PLATE)
  box(at+U*3.39+Z*.75,Vector3(.49,.069,.324),LAMP)
 for i in 4:
  var stack:=Vector3(-63.36-i*1.18,0,38.48)
  for j in 1+(i%2):
   crate(stack+U*j*.982,.974,TEAK if i%2 else GREEN)
  solid(stack+U*(.49 if i%2==0 else .98),Vector3(.96,.974*(1+i%2),.96))
 crewman("dispatch",Vector3(-65.26,0,37.41),2.13,"Casual_Female",GREEN,PI)
 plaque(art,Vector3(-64.96,1.1,39.09),0.,3.47,"HAULAGE   /   KEEP CLEAR")
