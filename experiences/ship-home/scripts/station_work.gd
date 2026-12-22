# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The stock readout and terminal both use the local port ledger. The moving
## parts are separate batches so static batching cannot bake them into the wall.
const Kit=preload("res://scripts/island_settlement.gd")
const DARK:="213841"
const METAL:="57757a"
const IVORY:="ede2bc"
const CU:="c1824c"
const LIT:="99e4dc"
const LAMP:="ffda94"
const PANEL:=Vector3(-1.08,.87,.41)
var worker:=preload("res://scripts/shift_worker.gd").new()
var kit:=Kit.new()
var moving:=Node3D.new()
var stock_text:Label3D
var job:String

func box(p:Vector3,size_m:Vector3,tint:String) -> void:
 kit.part(Transform3D.IDENTITY,p,size_m,tint)
func tube(a:Vector3,b:Vector3,r:float,tint:String) -> void:
 kit.tube(Transform3D.IDENTITY,a,b,r,tint)

func build(port:int,art:ShipInterior,color:Color) -> void:
 position=Vector3(-3.91,0,22.88);rotation.y=PI*.5
 job={0:"DISPATCH",2:"TELEMETRY",4:"DRIVE SERVICE",6:"CULTURES",7:"TELEMETRY",8:"ASSAY"}.get(port,"CULTURES")
 var tone:=color.to_html(false)
 kit.body.collision_layer=8;kit.body.collision_mask=0;add_child(kit.body)
 kit.collision(Transform3D(Basis.IDENTITY,Vector3(0,.49,.3)),Vector3(3.08,.98,.62))
 box(Vector3(0,1,.05),Vector3(3.06,2,.09),DARK)
 for side in [-1.,1.]:
  var x:float=side*1.48
  box(Vector3(x,1,.18),Vector3(.11,2,.24),tone)
  tube(Vector3(x,.17,.33),Vector3(x,1.91,.33),.034,CU)
  for y in [.32,.66,1.45,1.86]:tube(Vector3(x,y,.33),Vector3(x,y+.052,.33),.049,IVORY)
 box(Vector3(0,.29,.28),Vector3(2.92,.58,.51),DARK)
 for i in 5:
  var x:float=(i-2)*.56
  for row in 2:
   var y:float=.17+row*.232
   box(Vector3(x,y,.55),Vector3(.539,.209,.04),tone)
   box(Vector3(x,y+.051,.577),Vector3(.21,.025,.035),IVORY)
  box(Vector3(x,.026,.562),Vector3(.35,.018,.018),LAMP)
 box(Vector3(0,.566,.33),Vector3(3.09,.066,.63),IVORY)
 box(Vector3(0,1.884,.284),Vector3(3.13,.22,.5),METAL)
 box(Vector3(0,1.76,.384),Vector3(2.68,.035,.18),LAMP)
 art.label(self,job,Vector3(0,1.89,.542),0.,31,Color(IVORY))
 # Inventory terminal and sequencer.
 box(Vector3(-1.08,1.1,.2),Vector3(.66,.98,.18),METAL)
 box(Vector3(-1.08,1.13,.33),Vector3(.59,.84,.112),DARK)
 for j in 5:
  for i in 8:
   box(Vector3(-1.306+.064*i,1.27+.05*j,.393),Vector3(.045,.023,.013),[LIT,CU,METAL][(j*i+port)%3])
 art.label(self,"STOCK   /   HELD",PANEL+Vector3.UP*.22,0.,15,Color(LIT))
 art.label(self,"",PANEL+Vector3.UP*.071,0.,23,Color(IVORY))
 stock_text=get_child(-1)
 for i in 4:box(Vector3(-1.28+i*.13,.77,.401),Vector3(.083,.045,.05),LAMP if i==0 else tone)
 for y in [1.51,1.63]:
  tube(Vector3(-.7,y,.154),Vector3(1.42,y,.154),.039,CU)
  for x in [-.54,.04,1.2]:tube(Vector3(x,y,.154),Vector3(x+.067,y,.154),.053,METAL)
 add_child(moving)
 var fixed:=kit
 kit=Kit.new();moving.add_child(kit.body)
 match job:
  "CULTURES","ASSAY":
   moving.position=Vector3(.33,.664,.34)
   for i in 8:
    var p:=Vector3(.21*cos(TAU*i/8.),0,.21*sin(TAU*i/8.))
    tube(p,p+Vector3.UP*.25,.05,[CU,"7eb99b","987b9a"][i%3])
    tube(p+Vector3.UP*.23,p+Vector3.UP*.28,.055,IVORY)
   tube(Vector3.ZERO,Vector3.UP*.046,.29,METAL)
  "DRIVE SERVICE":
   moving.position=Vector3(.28,1.07,.38)
   for i in 16:
    var frame:=Transform3D(Basis(Vector3.BACK,TAU*i/16.),Vector3.ZERO)
    kit.part(frame,Vector3(0,.26,0),Vector3(.064,.3,.184),CU if i%2 else IVORY)
   tube(Vector3.FORWARD*.15,Vector3.BACK*.14,.157,METAL)
   tube(Vector3.BACK*.14,Vector3.BACK*.168,.085,LIT)
  "TELEMETRY":
   moving.position=Vector3(.32,1.045,.243)
   box(Vector3(.37,0,0),Vector3(.74,.012,.012),LIT)
  _:
   for y in [0.,.04]:box(Vector3(0,y,0),Vector3(.32,.28,.28),tone if y==0 else CU)
   box(Vector3(0,.06,.151),Vector3(.19,.08,.02),IVORY)
   box(Vector3(.14,0,0),Vector3(.038,.39,.31),DARK)
 kit.flush(moving,art);kit=fixed
 match job:
  "CULTURES","ASSAY":
   tube(Vector3(.33,.60,.34),Vector3(.33,.667,.34),.302,DARK)
   for i in 4:
    var x:float=[-.53,-.239,.914,1.211][i]
    tube(Vector3(x,.608,.342),Vector3(x,1.395,.342),.122,["548981","b88059","8679a0","427882"][i])
    for y in [.614,1.306]:tube(Vector3(x,y,.342),Vector3(x,y+.084,.342),.135,IVORY)
    for n in 5:box(Vector3(x,.74+n*.106,.468),Vector3(.037,.01,.01),LIT)
   box(Vector3(.33,1.254,.27),Vector3(.69,.29,.196),METAL)
   for i in 8:box(Vector3(.071+i*.074,1.26,.38),Vector3(.03,.168,.047),LIT if i%3 else DARK)
  "TELEMETRY":
   box(Vector3(.32,1.045,.14),Vector3(1.96,.826,.12),"102733")
   for radius in [.14,.254,.37]:
    for i in 32:
     var a:=TAU*i/32.
     tube(Vector3(radius*cos(a)+.32,radius*sin(a)+1.045,.216),Vector3(radius*cos(a+TAU/32.)+.32,radius*sin(a+TAU/32.)+1.045,.216),.006,METAL)
   for i in 23:box(Vector3(.32+.89*cos(i*1.2),1.045+.34*sin(i*3.8),.224),Vector3(.023,.023,.015),LIT if i%4 else LAMP)
  "DRIVE SERVICE":
   for x in [-.51,1.11]:
    box(Vector3(x,1,.25),Vector3(.24,.8,.28),METAL)
    for i in 8:box(Vector3(x,.715+i*.079,.404),Vector3(.16,.035,.064),DARK if i<6 else LAMP)
  _:
   for i in 14:
    var x:float=-.621+i*.151
    tube(Vector3(x,.64,.14),Vector3(x,.64,.535),.055,METAL)
   for x in [.09,.56]:
    box(Vector3(x,.955,.16),Vector3(.062,.693,.076),IVORY)
    box(Vector3(x,1.295,.35),Vector3(.081,.068,.469),IVORY)
    box(Vector3(x,1.25,.35),Vector3(.069,.029,.36),LIT)
 kit.flush(self,art);kit.batches.clear()
 var light:=OmniLight3D.new();add_child(light)
 light.position=Vector3(0,1.61,.77);light.omni_range=2.6;light.light_color=Color("ffe2ba")
 light.light_energy=.85;light.distance_fade_enabled=true;light.distance_fade_begin=6.;light.distance_fade_length=4.
 worker.place(self,Vector3(.36,0,.98),.71,"OldClassy_Male" if port%2 else "Casual_Female",color.lightened(.2),float(port)*2.8,"station/%d/workbench"%port,"fitter")
 animate(0.)

func stock(total:int,held:int) -> void:
 stock_text.text="%d  /  %d"%[total,held]

var chatting:=false
var last_step:=0.
var delay:=0.

func greet():
 chatting=true
 worker.person.rotation.y=0.
 worker.player.play("Idle",.16)

func farewell():
 chatting=false

func animate(clock:float) -> void:
 if chatting:delay=clock-last_step
 else:
  last_step=clock-delay
  worker.step(last_step)
 match job:
  "TELEMETRY":moving.rotation.z=-fposmod(clock*.87,TAU)
  "CULTURES","ASSAY":moving.rotation.y=fposmod(clock*.7,TAU)
  "DRIVE SERVICE":moving.rotation.z=fposmod(clock*1.58,TAU)
  _:moving.position=Vector3(.33+.774*sin(clock*.89),.85,.36)
