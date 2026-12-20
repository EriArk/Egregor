# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## The founding fishery. Metres relative to the centreline of the existing
## public pier, z measured from the island centre. The root trail runs west.
const Fleet=preload("res://scripts/fishing_fleet.gd")
const Worker=preload("res://scripts/shift_worker.gd")
const DECK:=Vector3(-30,.112,0)
const EXPORT:=Vector3(3.71,.813,75.02)
const RUST:="b65039"
const SEA:="226d77"
const CLOTH:="f1cf98"
const DARK:="483c39"
const U:=Vector3.UP
var boats:Array[Node3D]=[]
var crew:Array=[]
var catch_count:Label3D
var bins:Array[Node3D]=[]
var clock_sample:=-1
var active:=false
var bounds:Array[AABB]=[]

func hull(p:Vector3,extent:Vector3) -> void:
 bounds.append(AABB(p+DECK-extent*.5,extent))

func jetty(left:float,right:float,a:float,b:float) -> void:
 planks(left,right,a,b)
 for x:float in [left+.16,right-.16]:
  box(Vector3(x,-.195,(a+b)*.5),Vector3(.19,.21,b-a),DARK)
  var n:=ceili((b-a)/3.06)
  for j in n+1:
   var p:=Vector3(x,0,lerpf(a+.15,b-.15,float(j)/n))
   pipe(p-U*4.5,p-U*.12,.125,TEAK)
   pipe(p-U*1.12,p+Vector3(.64 if x<left+.2 else -.64,-.17,0),.066,TEAK)
 for z:float in [a,b]:
  box(Vector3((left+right)*.5,-.112,z),Vector3(right-left,.16,.092),SEA)

func post(p:Vector3,lamp:=false) -> void:
 pipe(p-U*1.17,p+U*.62,.108,TEAK)
 for y in [.33,.38,.43]:pipe(p+U*y,p+U*(y+.033),.117,CLOTH)
 pipe(p+U*.59,p+U*.65,.123,IRON)
 if lamp:lantern(p+U*.85)

func line(a:Vector3,b:Vector3,lamps:bool) -> void:
 var previous:=a
 for i in range(1,15):
  var t:=i/14.
  var p:=a.lerp(b,t)-U*sin(t*PI)*.5
  pipe(previous,p,.016,INK)
  if i%2==1:
   if lamps:
    pipe(p,p-U*.18,.012,DARK);lantern(p-U*.29)
   else:
    var axis:=(b-a).normalized()
    var c:=Transform3D(Basis.looking_at(axis.cross(U)),p)
    kit.part(c.rotated_local(Vector3.RIGHT,PI),Vector3.UP*.182,Vector3(.295,.366,.042),[RUST,"ffda94",SEA,"e1ac50"][(i>>1)%4],true)
  previous=p

# Window boxes and salt-tolerant flowers, batched with the surrounding timber.
func garden(frame:Transform3D,blossom:String) -> void:
 kit.part(frame,Vector3.ZERO,Vector3(1.17,.21,.265),"924932")
 kit.part(frame,U*.084,Vector3(1.23,.061,.31),CLOTH)
 for i in 8:
  var stem:=frame.translated_local(Vector3((i-3.5)*.142,.163,.018))
  var tilt:=(i%3-1)*.65
  kit.round_part(stem.rotated_local(Vector3.FORWARD,tilt).scaled_local(Vector3(.111,.19,.128)),"679442" if i%2 else "416945",true)
  if i%3!=1:
   kit.round_part(stem.translated_local(Vector3(.025,.111,.086)).scaled_local(Vector3(.073,.076,.072)),blossom,true)

func shed(x:float,z:float,angle:float,paint:String,floors:int) -> void:
 var frame:=Transform3D(Basis(U,angle),Vector3(x,0,z))
 const W:=3.46
 const D:=3.12
 var h:=1.88*floors
 var roof:="395c67" if paint!=SEA else "a74935"
 kit.part(frame,U*h*.5,Vector3(W,h,D),paint)
 kit.collision(frame.translated_local(U*(h*.5)),Vector3(W,h,D))
 hull(frame.origin+U*(h*.5),Vector3(D,h+1.18,W))
 for side:float in [-1.,1.]:
  for edge:float in [-1.,1.]:
   var at:=Vector3(side*1.707,0,edge*1.552)
   kit.tube(frame,at-U*.43,at+U*(h+.19),.098,DARK)
   for y in [.12,h-.19]:kit.tube(frame,at+U*y,at+U*(y+.094),.107,BRASS)
  for row in floors:
   var y:=row*1.88+.87
   kit.part(frame,Vector3(side*1.75,y,0),Vector3(.08,.772,1.88),DARK)
   for k in 5:
    kit.part(frame,Vector3(side*1.802,y,(k-2)*.369),Vector3(.045,.638,.316),"ffda94" if (k+row+floors)%3!=0 else "91bdba")
   for y0 in [-.411,.405]:
    kit.part(frame,Vector3(side*1.816,y+y0,0),Vector3(.25,.075,2.35),TEAK)
   kit.part(frame,Vector3(0,y+.869,0),Vector3(3.77,.099,3.46),DARK)
  # Ridge with swept eaves and exposed scarf joints.
  for i in 3:
   var pitch:float=[.551,.408,.18][i]
   var at:=Vector3(side*(i+.5)*.71,h+[.87,.51,.287][i],0)
   var band:=frame.translated_local(at).rotated_local(Vector3.BACK,-pitch*side)
   kit.part(band,Vector3.ZERO,Vector3(.71/cos(pitch)+.03,.121,3.98),roof)
   for rib in 10:
    kit.part(band,Vector3(0,.068,(rib-4.5)*.432),Vector3(.77,.066,.049),BRASS if rib in [0,9] else roof)
   kit.part(band,Vector3(0,-.123,1.955),Vector3(.842,.15,.092),CLOTH)
 kit.part(frame,Vector3(0,h+.47,0),Vector3(3.47,1.08,3.17),DARK,true)
 kit.tube(frame,Vector3(0,h+1.088,-2.05),Vector3(0,h+1.088,2.05),.119,BRASS)
 kit.part(frame,Vector3(-.83,.704,1.607),Vector3(.816,1.408,.122),DARK)
 for i in 5:kit.part(frame,Vector3(-1.106+.137*i,.68,1.676),Vector3(.117,1.29,.025),TEAK)
 for row in floors:
  for i in (2 if row else 1):
   var p:=Vector3(.63-i*1.41,.947+1.88*row,1.626)
   kit.part(frame,p,Vector3(1.21,.82,.136),DARK)
   for j in 3:kit.part(frame,p+Vector3(.345*(j-1),0,.082),Vector3(.291,.65,.028),"ffda94")
   kit.part(frame,p+Vector3(0,-.04,.13),Vector3(1.11,.043,.028),TEAK)
   kit.part(frame,p+Vector3(0,-.45,.206),Vector3(1.31,.131,.38),BRASS)
   garden(frame.translated_local(p+Vector3(0,-.321,.202)), "ffd779" if paint==SEA else "fb9177")
 kit.part(frame,Vector3(-.54,1.545,1.891),Vector3(2.32,.116,.81),SEA)
 lantern(frame*Vector3(-1.47,1.29,1.859))
 var flue:=Vector3(1.04,h-.05,-.882)
 kit.tube(frame,flue,flue+U*1.68,.16,IRON)
 kit.tube(frame,flue+U*1.62,flue+U*1.71,.222,BRASS)

func lighthouse() -> void:
 var foot:=Vector3(-7.3,0,103.15)
 hull(foot+U*4.,Vector3(3.3,9.85,3.3))
 solid(foot+U*3.36,Vector3(2.12,6.72,2.12))
 for i in 10:
  var r:=1.28-.057*i
  var p:=foot+U*i*.64
  pipe(p,p+U*.653,r,RUST if i in [2,3,6,7] else CREAM)
  pipe(p,p+U*.057,r+.041,IRON)
  if i%2==1:
   for side in [-1,1]:box(p+Vector3(side*r,.32,0),Vector3(.045,.423,.242),INK)
 for u in [6.39,7.98]:
  pipe(foot+U*u,foot+U*(u+.14),1.55 if u<7 else 1.193,INK)
 for i in 14:
  var d:=Vector3.RIGHT.rotated(U,TAU*i/14.)
  var n:=Vector3.RIGHT.rotated(U,TAU*(i+1)/14.)
  var p:=foot+d*1.4+U*6.51
  pipe(p,p+U*.55,.03,IRON)
  pipe(p+U*.55,foot+n*1.4+U*7.06,.028,BRASS)
  pipe(foot+d*.87+U*6.5,foot+d*.87+U*8.,.055,DARK)
  for y in [6.88,7.57]:pipe(foot+d*.87+U*y,foot+n*.87+U*y,.027,BRASS)
 box(foot+U*7.24,Vector3(1.07,1.33,1.07),"ffda94")
 for i in 7:
  var p:=foot+U*(8.08+.115*i)
  pipe(p,p+U*.133,1.17-i*.146,SEA)
 pipe(foot+U*8.81,foot+U*9.64,.063,BRASS)
 box(foot+Vector3(.414,9.42,0),Vector3(.817,.45,.054),RUST)
 box(foot+Vector3(1.225,.764,0),Vector3(.184,1.49,.911),DARK)
 lantern(foot+Vector3(1.36,1.6,0))

func display_fish(p:Vector3,yaw:float,tint:String) -> void:
 var frame:=Transform3D(Basis(U,yaw),p)
 kit.round_part(frame.scaled_local(Vector3(.18,.075,.064)),tint,true)
 kit.part(frame.translated_local(Vector3(-.185,0,0)).rotated_local(Vector3.FORWARD,PI*.5),Vector3.ZERO,Vector3(.172,.144,.034),tint,true)
 kit.part(frame,Vector3(.098,.048,-.03),Vector3(.025,.025,.028),INK)

func cold_hall(art:ShipInterior) -> void:
 # The baskets report remaining export lots, after all actual commitments.
 var center:=Vector3(5.41,0,75.5)
 hull(center+U*1.52,Vector3(6.44,3.78,6.78))
 for side:float in [-1,1]:
  for z in [-2.8,0.,2.8]:
   var foot:=center+Vector3(side*2.77,0,z)
   pipe(foot-U*.46,foot+U*2.73,.118,SEA)
   for y in [.21,2.25]:pipe(foot+U*y,foot+U*(y+.16),.142,BRASS)
   solid(foot+U*1.26,Vector3(.24,2.52,.24))
   pipe(foot+U*1.92,foot+Vector3(-side*.77,2.71,0),.068,DARK)
   lantern(foot+Vector3(-side*.15,2.03,-.12))
  for j in 8:
   var p:=center+Vector3(side*(j+.5)*.406,3.81-(j+.5)*.137,0)
   box(p,Vector3(.457,.132,6.65),SEA if j%3 else CLOTH,-side*.323)
   for z in [-3.25,3.25]:box(p+Vector3(0,-.07,z),Vector3(.471,.184,.14),TEAK,-side*.323)
  box(center+Vector3(0,2.59,side*2.82),Vector3(5.94,.214,.17),DARK)
  box(center+Vector3(0,3.09,side*2.93),Vector3(3.17,.586,.146),INK)
  art.label(parent,"REEDWATER   /   ICE HOUSE",center+Vector3(0,3.08,side*3.021),PI if side<0 else 0.,41,Color(CREAM))
 box(center+U*3.912,Vector3(.22,.236,7.18),BRASS)
 box(center+U*.294,Vector3(4.38,.588,.916),SEA)
 solid(center+U*.28,Vector3(4.41,.57,.92))
 box(center+U*.609,Vector3(4.57,.054,1.044),CREAM)
 for i in 18:box(center+Vector3((i-8.5)*.236,.286,-.481),Vector3(.208,.491,.046),TEAK)
 for i in 4:
  var bin:=center+Vector3(-.908+i*.793,.664,0)
  box(bin,Vector3(.742,.065,.762),IRON)
  box(bin+U*.047,Vector3(.68,.054,.701),"bde9df")
  for z in [-.39,.39]:box(bin+Vector3(0,.087,z),Vector3(.747,.15,.048),TEAK)
  for j in 4:
   display_fish(bin+Vector3((j%2)*.16-.08,.158,.148*j-.21),.24+.15*j,"589a9f" if i%2 else "c58358")
 box(EXPORT,Vector3(.593,.38,.13),INK)
 for i in 4:box(EXPORT+Vector3(.114*i-.177,0,-.085),Vector3(.068,.175-.024*i,.04),"99e4dc")
 box(center+Vector3(0,1.839,.084),Vector3(3.7,.477,.126),DARK)
 for x in [-1.68,1.68]:pipe(center+Vector3(x,1.98,.069),center+Vector3(x,3.66,.069),.015,INK)
 art.label(parent,"",center+Vector3(0,1.84,.008),PI,34,Color(CREAM))
 catch_count=parent.get_child(-1)
 for i in 5:
  var stock:=Node3D.new();parent.add_child(stock);bins.append(stock)
  stock.position=Vector3(7.54,.156+i*.313,77.49)
  var tray:=kit
  kit=Settlement.new();kit.body.free()
  box(Vector3.ZERO,Vector3(.65,.31,.57),SEA)
  for y in [-.117,.121]:box(U*y,Vector3(.682,.044,.602),BRASS)
  kit.flush(stock,art,90.)
  kit=tray
 box(Vector3(5.41,.066,76.42),Vector3(3.46,.132,.635),TEAK)
 steward("auction",Vector3(5.41,.132,76.42),1.36,"OldClassy_Male",SEA)
 steward("receiving",Vector3(5.49,0,78.345),1.01,"Kimono_Female",RUST)

func steward(post:String,at:Vector3,reach:float,outfit:String,dye:String,rotation_y:=0.) -> void:
 var worker:=Worker.new()
 worker.place(parent,at,reach,outfit,Color(dye),crew.size()*4.8,"delta/stand/"+post)
 worker.rotation.y=rotation_y;crew.append(worker)

func nets(x:float,z:float) -> void:
 var p:=Vector3(x,0,z)
 for side:float in [-1,1]:
  var foot:=p+Vector3(1.31*side,0,0)
  pipe(foot-U*.47,foot+U*1.83,.061,DARK)
  pipe(foot+U*1.61,foot+U*1.73,.071,CREAM)
 for i in 15:
  var a:=p+Vector3((i-7)*.182,1.58-.31*sin(i*PI/14.),0)
  if i%2==0:pipe(a-U*.096,a+U*.042,.086,RUST if i%4 else CREAM)
  for j in 2:
   var b:=a+Vector3((1. if j else -1.)*.39,-1.06,.092)
   pipe(a,b,.012,CLOTH)
   pipe(b,b+U*.065,.038,IRON)
 solid(p+U*.742,Vector3(2.76,1.48,.135))

func mooring(a:Vector3,b:Vector3) -> void:
 post(a)
 var prev:=a+U*.38
 for i in range(1,9):
  var t:=i*.125
  var p:=(a+U*.38).lerp(b,t)-U*(.198*sin(t*PI))
  pipe(prev,p,.018,CLOTH)
  prev=p

func moor(art:ShipInterior,x:float,z:float,yaw:float,dye:String,sail:bool) -> void:
 var boat:=Fleet.new().build(art,dye,sail)
 parent.add_child(boat)
 boat.position=Vector3(x,-1.063,z);boat.rotation.y=yaw
 boats.append(boat)
 hull(boat.position+U*1.88,Vector3(3.63,5.3,5.98))

func construct(node:Node3D,art:ShipInterior,layer:int,pier_z:float,run:float) -> void:
 parent.name="Reedwater";node.add_child(parent);parent.position=DECK
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 # Walk down the centre from the landing ring. Both loops return to the
 # same public boardwalk. Leave its last 20 m to the shared wharf builder.
 var end:=pier_z-5.2-run
 jetty(-1.49,1.49,58.,end)
 var ramp:=Transform3D(Basis(Vector3.RIGHT,-.085),Vector3(0,-.13,56.98))
 kit.part(ramp,Vector3.ZERO,Vector3(2.98,.088,2.11),TEAK)
 kit.collision(ramp,Vector3(2.98,.088,2.11))
 for z in [60.,66.,71.,81.,88.,95.]:
  for x in [-1.36,1.36]:post(Vector3(x,0,z),true)
 jetty(1.49,9.39,70.86,79.88)
 cold_hall(art)
 jetty(-7.62,-1.49,80.,83.13)
 jetty(-12.32,-5.91,83.13,105.63)
 jetty(-5.91,-1.49,97.,99.4)
 for i in 3:shed(-10.151,85.43+4.51*i,PI/2,[RUST,SEA,"bc8a57"][i],2 if i==1 else 1)
 lighthouse()
 nets(-9.84,97.57)
 steward("nets",Vector3(-9.29,0,98.32),1.2,"Casual_Female","cd7650")
 jetty(1.49,10.96,87.41,90.4)
 jetty(1.49,10.96,96.44,99.42)
 jetty(4.88,10.96,90.4,96.44)
 shed(8.91,91.54,-PI/2,"8ba476",2)
 shed(8.91,95.35,-PI/2,RUST,1)
 steward("dock",Vector3(5.62,0,93.28),1.66,"Kimono_Female","386897",-PI/2)
 nets(8.2,98.76)
 for p in [Vector3(8.73,0,72.85),Vector3(8.74,0,73.51),Vector3(-7.97,0,92.6),Vector3(-7.96,0,93.15),Vector3(6.33,0,97.88)]:
  drum(p,.268,.586,SEA)
  solid(p+U*.29,Vector3(.544,.58,.544))
 for i in 3:
  var z:float=[66.,72.07,77.75][i]
  jetty(-7.59,-1.49,[63.,69.,75.][i],[69.,75.,80.][i])
  shed(-5.66,z,PI/2,[SEA,"b27e4c",RUST][i],1 if i==0 else 2)
 line(Vector3(-4.,3.84,73.),Vector3(2.62,2.68,72.74),true)
 line(Vector3(-4.23,3.98,78.5),Vector3(2.62,2.69,78.32),false)
 line(Vector3(-8.4,4.1,89.92),Vector3(7.05,4.1,91.54),true)
 line(Vector3(-7.21,5.1,103.),Vector3(7.05,2.59,96.42),false)
 for side:float in [-1.,1.]:
  var p:=Vector3(side*1.58,0,62.)
  pipe(p-U*.5,p+U*3.49,.133,SEA)
  box(p+U*3.44,Vector3(.413,.13,.413),BRASS)
  lantern(p+U*3.675)
  pipe(p+U*1.93,p+Vector3(-side*.67,2.61,0),.083,DARK)
 box(Vector3(0,2.94,62.),Vector3(4.22,.712,.222),INK)
 for y in [2.592,3.314]:box(Vector3(0,y,62.),Vector3(4.58,.055,.32),BRASS)
 art.label(parent,"REEDWATER   •   FISHERY",Vector3(0,2.94,61.876),PI,61,Color(CREAM))
 art.label(parent,"LANDING    /    ROOT TRAIL",Vector3(0,2.94,62.128),0.,52,Color(CREAM))
 for p in [Vector3(1.29,0,67.53),Vector3(-1.32,0,85.43),Vector3(-1.32,0,92.83),Vector3(9.22,0,77.75),Vector3(-12.10,0,100.13)]:
  garden(Transform3D(Basis(U,PI*.5),p+U*.115),"ffd779")
  box(p+U*.04,Vector3(.26,.08,1.16),DARK)
 mooring(Vector3(-1.36,0,91.7),Vector3(-3.6,-.41,91.94))
 mooring(Vector3(3.15,0,79.71),Vector3(4.83,-.42,81.94))
 mooring(Vector3(10.79,0,98.91),Vector3(12.98,-.41,99.17))
 mooring(Vector3(-11.94,0,105.43),Vector3(-11.68,-.41,107.82))
 # The casting lane continues straight out from the very end of the dock.
 var sign_pos:=Vector3(1.04,0,pier_z+2.28)
 pipe(sign_pos,sign_pos+U*1.61,.054,TEAK)
 box(sign_pos+U*1.429,Vector3(1.4,.377,.126),SEA)
 art.label(parent,"FISHING  ↑",sign_pos+Vector3(0,1.424,-.077),PI,40,Color(CREAM))
 kit.flush(parent,art);kit.batches.clear()
 moor(art,-3.72,90.2,.074,RUST,true)
 moor(art,4.47,83.62,-.216,SEA,false)
 moor(art,13.25,97.6,-.184,"d18340",true)
 moor(art,-11.16,109.6,.28,SEA,true)
 moor(art,6.45,104.4,.49,RUST,false)

func duty(value:bool) -> void:
 if active==value:return
 active=value
 for worker in crew:worker.duty(active)

func tick(world,site:int,close:bool) -> void:
 var clock:float=world.now+world.fraction
 duty(close)
 for i in boats.size():
  var boat:=boats[i]
  boat.position.y=-1.062+.046*sin(clock*1.62+i*1.15)
  boat.rotation.z=.045*sin(clock*1.04+i*2.17)
 if not active:return
 for worker in crew:worker.step(clock)
 if clock_sample==world.now:return
 clock_sample=world.now
 var good:int=world.PORTS[site][0]
 var total:int=world.ports[str(site)].stock[good]
 var left:=maxi(0,total-world.reserved_exports(site,good))
 catch_count.text="CHILLED CATCH   /   %d AVAILABLE"%left
 for i in bins.size():bins[i].visible=i*world.LOT<left
