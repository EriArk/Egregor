# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Wild=preload("res://scripts/field_fauna.gd")
const Store=preload("res://scripts/layout_store.gd")
const Guide=preload("res://scripts/field_catalogue.gd")
const Shore=preload("res://scripts/shared_shore.gd")
const Eco=Wild.Habitat.Ecology
const WEB="orchard/land/49/2"
var points:Array[Vector3]=[]
var errors:=[]
var main:=Node3D.new()
var wild:=Wild.new()
var peer:=Wild.new()

func check(ok:bool,reason:String):
 if not ok and reason not in errors:errors.append(reason);push_error(reason)

func _initialize():start.call_deferred()

func start():
 root.add_child(main)
 for i in 7:points.append(Vector3.RIGHT.rotated(Vector3.UP,TAU*i/7.)*2.85)
 for key in Wild.Species.KINDS:
  check(Eco.ROLES.has(Wild.Species.KINDS[key][1]),"No role "+key)
  check(Guide.entry(key).size()==3,"Missing notes "+key)
 for rig in Wild.LABELS:check(Eco.ROLES.has(rig),"Legacy "+rig)
 wild.make(main,Vector3.ZERO,points,WEB,"orchard",false)
 var area:=wild.group
 var eco:=area.ecology
 check(eco.spider>=0 and area.animals.size()==3,"Web sample population")
 var trapped:={}
 var max_web:=0
 var escape:=false
 var linked:=false
 var fed:=false
 var grown:=false
 var before_hunt:=0
 var had_snare:=false
 for i in 5400:
  area.step(1./30.,Vector3.ONE*55.,false)
  if eco.pollen>0. and eco.humus>0.:fed=true
  if area.young and area.young.visible and area.young.scale.x>.53:grown=true
  max_web=maxi(max_web,eco.webs())
  var snared:=false
  for k in eco.colony.size():
   var m:Dictionary=eco.colony[k]
   if m.net<0:continue
   snared=true
   trapped[m.wing]=true
   check(area.animals[k].behavior=="Snared","Snared state")
   if not linked:
    peer.make(main,Vector3.ZERO,points,WEB,"orchard",false)
    var raw:=JSON.stringify(wild.snapshot())
    check(raw.to_utf8_buffer().size()<=600,"Shore payload cap")
    var state:Array=JSON.parse_string(raw)
    peer.follow(state);peer.smooth(.15)
    check(peer.group.ecology.colony[k].net==m.net and peer.group.animals[k].behavior=="Snared","Host trap on peer")
    var backup:=peer.snapshot()
    state[-1][8+9]=999
    peer.follow(state)
    check(peer.snapshot()==backup,"Reject invalid target without partial update")
    linked=true
  if had_snare and not snared and eco.prey_taken==before_hunt:
   escape=true
   peer.follow(JSON.parse_string(JSON.stringify(wild.snapshot())))
   check(peer.group.animals.any(func(a):return a.behavior=="Escaped"),"Peer sees escape")
  had_snare=snared;before_hunt=eco.prey_taken
 check(fed,"Pollination and soil recovery")
 check(grown,"Nest, birth and growth")
 check(trapped.has(true) and trapped.has(false) and eco.prey_taken>0 and max_web>=3,"Ground, flying and colony growth")
 check(escape,"Prey could escape without intervention")
 var saved:=Store.new()
 saved.directory="user://test-living-"+str(Time.get_ticks_usec())
 var rows:=saved.load_home("keeper")
 saved.meadows=wild.archive()
 check(saved.save(rows),"Save ecology "+saved.error)
 saved.load_home("keeper")
 check(saved.writable and saved.meadows.has(WEB),"Load archive "+saved.error)
 peer.load_archive(saved.meadows)
 peer.make(main,Vector3.ZERO,points,WEB,"orchard",false)
 check(peer.group.ecology.webs()==eco.webs() and absf(peer.group.food.patches[2].stock-area.food.patches[2].stock)<.006,"Keep colony and forage")
 check(Wild.validated({WEB:[[],[],0,[]]}).is_empty(),"Malformed optional archive")
 var e:=peer.group.ecology
 e.silk=2.;e.colony[1].net=0;e.colony[1].snare=4.
 var centre:=e.lanes[0][0].lerp(e.lanes[0][1],.5)+Vector3.UP*.92
 var normal:Vector3=(e.lanes[0][0]-e.lanes[0][1]).cross(Vector3.UP).normalized()
 peer.shoot(centre-normal*.3,centre+normal*.3)
 check(e.webs()==0 and e.colony[1].net<0 and e.pause>0.,"A pulse cuts the strand and frees prey")
 var input={"p":[3,0,1,0,0],"i":[1,[1,0,1]],"g":"abc","b":3,"w":[1,2,0],"cut":[3,1]}
 check(Shore.valid_input(input),"Bounded peer request")
 input.cut=[1,4]
 check(not Shore.valid_input(input),"No invalid lane")
 print("WEB ",eco.catches," contacts, ",eco.prey_taken," captures, ",max_web," sheets. Escape ",escape)
 peer.leave();wild.leave()
 check(Wild.near(WEB,"orchard/land/50/1") and not Wild.near(WEB,"other/land/49/1"),"Island boundary")
 assess_neighbours()
 assess_hunter()
 print("LIVING MEADOWS ", "PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))

func assess_neighbours():
 var herd:=Wild.new()
 herd.make(main,Vector3.ZERO,points,WEB,"orchard",false)
 var area:=herd.group
 var eco:=area.ecology
 var grazer:=-1
 for i in area.animals.size():
  if area.animals[i].genes.key=="pearpuff":grazer=i
 if grazer<0:check(false,"No grazer on reference meadow");herd.leave();return
 # Native family, growth and dispersal through the same age integrator.
 for i in 3:eco.feed(grazer,i)
 for j in 240:area.step(1./30.,Vector3.ONE*99.,false)
 check(area.young and area.sibling and area.young.visible and area.sibling.visible,"Small herd formed")
 var former:=area.young.position
 for j in 50:area.step(1./30.,area.animals[grazer].position,true)
 check(area.young.position.distance_to(former)>.12,"Young follow a fleeing herd")
 eco.growing=47.99;eco.tick(.1);herd.disperse()
 check(herd.journeys.size()==1,"Leaving natal meadow")
 eco.silk=3.1
 check(eco.projected_silk(90.)>eco.silk,"Uncontrolled spread while away")
 herd.clear()
 var joined:=false
 var connected:=false
 for x in range(47,52):
  for z in range(0,5):
   var id:="orchard/land/%d/%d"%[x,z]
   if id==WEB:continue
   herd.make(main,Vector3.ZERO,points,id,"orchard",false)
   var cell:=herd.group.ecology
   if cell.webs()>0:connected=true
   if cell.brood>=0 and herd.group.animals[cell.brood].genes.key=="pearpuff":
    joined=true
    check(herd.journeys.is_empty(),"One arrival per journey")
   herd.clear()
 check(joined,"Settlement on a compatible neighbouring patch")
 check(connected,"Satellite web on nearby suitable habitat")
 herd.leave()

func assess_hunter():
 var area:=Wild.Habitat.new()
 main.add_child(area)
 var archer:=Wild.Species.specimen("pip-skink","seeds")
 var weaver:Dictionary=Wild.species("fen","seeds")[0]
 area.populate("predator",[weaver,archer],"seeds",2.5,points,2,.062,true)
 var eco:=area.ecology
 var spider:=eco.spider
 var predator:=1-spider
 eco.silk=3.25;eco.age=19.
 check(eco.projected_silk(90.)<eco.silk,"Predation limits distant webs")
 eco.colony[predator].hunger=4.
 area.animals[spider].position=Vector3.ZERO
 area.animals[predator].position=Vector3.RIGHT*.37
 area.step(.033,Vector3.ONE*50.,false)
 check(not area.animals[spider].visible and eco.webs()==0 and eco.prey_taken==1,"Predator breaks a colony")
 for j in 1020:area.step(.033,Vector3.ONE*50.,false)
 check(area.animals[spider].visible,"Recolonisation after pressure eases")
 area.free()
