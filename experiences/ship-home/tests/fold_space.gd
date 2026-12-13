# SPDX-License-Identifier: GPL-3.0-or-later
extends "root_archipelago.gd"
const Fold=preload("res://scripts/fold_space.gd")

func run() -> void:
 await prepare_islands()
 var recipes:={}
 for k in 96:
  var a:=Fold.new();a.generate("test/"+str(k),k%2==0)
  var b:=Fold.new();b.generate(a.key,a.archive)
  check(a.nodes==b.nodes and a.legs==b.legs,"Stable recipe")
  var ceiling:=false
  for i in a.legs.size():
   if i>0:check(a.legs[i].face!=a.legs[i-1].face,"Distinct axes")
   if a.legs[i].face==2:ceiling=true
  check(ceiling and a.legs[0].face==0,"Connected inversion")
  recipes[str(a.legs)]=true
 check(recipes.size()>60,"Diverse recipes")
 for machine in f.machines:await explore(machine)
 print("FOLD ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func turn(v:Fold,id:int,axis:int) -> void:
 place(v.nodes[id].p);await frames(4)
 check(h._station()=="axis/"+str(id),"Field switch")
 tap(JOY_BUTTON_X)
 check(v.turning and w.stationary,"Latch on drum")
 for i in 93:
  v.tick(h,1./60.)
  if i==29 and id==1 and axis!=0:
   var here:Vector3=v.nodes[id].p
   await view(here+Vector3(-4.,5.,3.),here+Vector3(1.,9.,-15.),"tilt-"+v.key)
   w.camera.make_current()
 await frames(3)
 check(not v.turning and not w.stationary and v.face==axis,"New axis")
 check(is_equal_approx(w.motor.gravity,v.saved_gravity*v.gravity_scale()),"Gravity strength")

func walk(v:Fold,i:int,reverse:bool) -> void:
 var span:=v.spans[i]
 for p in span.points:check(not floor_hit(p,.63,.82).is_empty(),"Solid bridge after rotation")
 w.set_physics_process(false)
 check(traverse(span,reverse),"Traverse "+str(i))
 w.set_physics_process(true)
 await frames(3)

func explore(machine) -> void:
 var site:int=h.store.BERTH_KEYS.find(machine.key)
 var gravity:=w.motor.gravity
 f.reset(site);h.store.berth=site;h._outside(true);await frames(4)
 formation=machine;place(Fold.APERTURE);await frames(4)
 check(h._station()=="fold_in","Entrance prompt")
 tap(JOY_BUTTON_X);await frames(5)
 var v:Fold=h.fold_space
 if not v:
  check(false,"Enter vault");return
 formation=v
 var tag:="vault" if v.archive else "drum"
 print("FOLD ",v.key," ",v.legs.size()," chambers, ",-v.nodes[v.legs.size()].p.z," m")
 await view(Vector3(0,2.,-4.),Vector3(0,6.,-21.),tag)
 await view(Vector3(-5.,13.,-3.),Vector3(0,9.,-35.),tag+"-wide")
 w.camera.make_current()
 var session=h.region_session
 session.sector=f.avionics.sector
 var packet:Array=session._pose()
 check(session._valid(packet) and packet.size()==8,"Visitor carries gravity")
 var invalid:=packet.duplicate(true)
 invalid[7]=[INF]
 check(not session._valid(invalid),"Reject invalid gravity")
 h.set_physics_process(true);h._open_walk_menu();await frames(4)
 var pc=h.computer
 check(pc.visible and pc.port_chart.trail==v,"Map of interior")
 if pc.visible:
  pc.select(2);await frames(3);await shot(tag+"-map")
  pc.activate();await frames(3)
  check(v.destination==2,"Walking guide")
 h.set_physics_process(false)
 for i in v.legs.size():
  if i>0:
   await turn(v,i,v.legs[i].face)
   if i==1:
    var visitor:Transform3D=v.visitor_transform(f,packet[7][0])
    var offset:Vector3=visitor*(f.BERTHS[site]+Vector3(packet[2],packet[3],packet[4]))
    var expected:Vector3=v.rolling.to_global(Vector3.DOWN*Fold.RADIUS)
    check(f.to_global(offset).distance_to(expected)<.25 and visitor.basis.y.dot(v.rolling.basis.y)>.99,"Visitor remains on original wall")
    w.global_position+=Vector3.DOWN*5.;v.tick(h,.02)
    check(v.at(w.global_position)==i,"Return to safe hub")
   var p:Vector3=v.nodes[i].p
   await view(p+Vector3(-1.,2.2,-3.),p+Vector3(0,5.,-21.),tag+"-"+str(i))
   w.camera.make_current()
  await walk(v,i,false)
 await scan_samples({"fold-"+v.key:v.nodes[v.legs.size()].p})
 for i in range(v.legs.size()-1,-1,-1):
  if i<v.legs.size()-1:await turn(v,i+1,v.legs[i].face)
  await walk(v,i,true)
 place(Vector3.ZERO);await frames(3)
 tap(JOY_BUTTON_X);await frames(4)
 check(h.fold_space==null and h.island_trail()==machine and w.motor.gravity==gravity,"Return to normal gravity")
 formation=machine;place(Fold.APERTURE);await frames(3)
 tap(JOY_BUTTON_X);await frames(3)
 formation=h.fold_space;place(formation.nodes[1].p);await frames(3)
 tap(JOY_BUTTON_X);h._rescue_character()
 check(h.fold_space==null and not w.stationary and w.motor.gravity==gravity,"Recover mid-turn")
 h._outside(false)
