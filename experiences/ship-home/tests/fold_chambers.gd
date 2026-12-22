# SPDX-License-Identifier: GPL-3.0-or-later
extends "fold_paths.gd"

class BrokenArc extends Fold:
 func wire() -> void:
  super.wire()
  spans.remove_at(spans.find_custom(func(edge):return edge.kind=="rim"))

func hall_loop(v:Fold,wing:Dictionary) -> Array[int]:
 var path:Array[int]=[wing.hall,wing.hatch]
 for idx:int in wing.cells:
  var cell:=v.chambers[idx]
  path.append_array([cell.entry,cell.near,cell.far,cell.goal])
 var back:=path.duplicate()
 back.pop_back();back.reverse()
 path.append_array(back)
 return path

func run() -> void:
 var bad:=BrokenArc.new()
 check(bad.generate("broken-rim",true) and bad.using_fallback and bad.chambers.is_empty(),"No dependence on bridge")
 var total:=0
 var kits:={}
 for i in 128:
  var v:=Fold.new()
  check(v.generate("test/rings/"+str(i),i%2==0) and not v.using_fallback,"Valid levels "+str(i))
  for cell in v.chambers:
   total+=1;kits[cell.style]=true
   check(v.guide.is_point_disabled(cell.deck[0]),"Gap excluded")
   check(v.route(v.nodes[cell.goal].p,0).is_empty(),"Uncharted child sealed")
  for n in v.wings.size():v.reveal(n)
  for cell in v.chambers:check(not v.route(v.nodes[cell.goal].p,0).is_empty(),"Exit via rim")
 check(kits.size()==3,"All three mechanisms")
 print("CELLS 128 seeds / ",total," chambers; broken arc rejected")
 await prepare_islands()
 for machine in f.machines:await examine(machine)
 print("CELLS ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func walk_edge(v:Fold,a:int,b:int) -> void:
 var path:=v.route(v.nodes[a].p,b)
 check(not path.is_empty(),"Connected pads")
 if path.is_empty():return
 w.set_physics_process(false)
 var ok:=traverse({"points":path},false,false)
 w.velocity=Vector3.ZERO;w.set_physics_process(true)
 await frames(4);v.tick(h,.016)
 check(ok and w.is_on_floor() and v.frame.to_local(w.global_position).distance_to(v.nodes[b].p)<.34,"Walk between "+str(a)+" and "+str(b))

func map_shot(v:Fold,cell:Dictionary,label:String) -> void:
 h.set_physics_process(true);h._open_walk_menu();await frames(3)
 var pc=h.computer
 check(pc.visible and pc.port_chart.trail==v,"Map available")
 if pc.visible:
  var pick:int=pc.items.find_custom(func(row):return row.stop==cell.entry)
  check(pick>=0,"Nested stop selectable")
  pc.select(pick);await frames(3);await shot(label)
  if v.destination==cell.entry:pc.close()
  else:pc.activate()
  await frames(2)
  check(v.destination==cell.entry,"Return route selected")
 h.set_physics_process(false)

func toggle(v:Fold,cell:Dictionary,from:int,tag:String) -> void:
 var joining:bool=not cell.joined
 var c:Vector3=cell.center
 check(v.at(w.global_position)==from,"Control in reach")
 tap(JOY_BUTTON_X)
 check(v.travel>0. and not cell.joined,"Turn drive")
 var wheel:float=v.mechanism.wheels[0].rotation.z
 for i in 56:v.tick(h,1./60.)
 await frames(2)
 check(wheel!=v.mechanism.wheels[0].rotation.z and floor_hit(c).is_empty(),"Moving parts are not walkable")
 if joining:
  await view(c+Vector3(-7.*cell.side,8.,8.),c+Vector3(0.,-.6,0.),tag+"-turn")
  w.camera.make_current()
 for i in 60:v.tick(h,1./60.)
 await frames(3)
 check(cell.joined==joining and floor_hit(c).is_empty()!=joining,"Collision follows latch")
 var length:=v.walk_distance(v.nodes[cell.near].p,v.route(v.nodes[cell.near].p,cell.far))
 check(length<cell.radius*2.01 if joining else length>cell.radius*3.,"Navigation follows latch")

func examine(machine) -> void:
 var site:int=h.store.BERTH_KEYS.find(machine.key)
 f.reset(site);h.store.berth=site;h._outside(true);await frames(4)
 var v:=await enter(machine)
 if not v:return
 for n in v.wings.size():
  var wing:=v.wings[n]
  await lap(v,wing)
  v=await enter(machine);wing=v.wings[n]
  await cross_gate(v,wing.ends[0]);await cross_gate(v,wing.seal)
  await walk_edge(v,wing.hall,wing.hatch)
  for idx:int in wing.cells:
   var cell:=v.chambers[idx]
   var c:Vector3=cell.center
   var tag:="ring-"+str(cell.style)
   if not v.archive:tag="meridian"
   tap(JOY_BUTTON_X);await frames(4)
   check(v.active==idx and v.bearing==cell.entry and w.is_on_floor(),"Enter level")
   if v.active!=idx:return
   var p:Vector3=v.nodes[cell.near].p
   var side:float=cell.side
   check(floor_hit(c).is_empty() and not cell.joined,"Broken bridge")
   await view(c+Vector3(3.*side,15.,cell.radius+9.),c+Vector3(0.,1.,-2.),tag+"-open")
   await view(p+Vector3(side*2.1,2.35,2.),c+Vector3(-side*2.6,4.,0.),tag+"-aisle")
   w.camera.make_current()
   await walk_edge(v,cell.entry,cell.near)
   await walk_edge(v,cell.near,cell.far)
   check(v.bearing==cell.far,"Permanent landing reached")
   await map_shot(v,cell,tag+"-map")
   await toggle(v,cell,cell.far,tag)
   if idx==0:await map_shot(v,cell,tag+"-linked")
   await view(c+Vector3(12.*side,10.,cell.radius+2.),c+Vector3(0.,3.,0.),tag+"-built")
   await view(p+Vector3(0.,2.52,2.),c+Vector3(0.,2.4,0.),tag+"-walk")
   w.camera.make_current()
   await walk_edge(v,cell.far,cell.near)
   await walk_edge(v,cell.near,cell.far)
   await walk_edge(v,cell.far,cell.goal)
   if cell.last:
    await scan_samples({v.heart_id(n):v.nodes[cell.goal].p})
    await frames(3)
  var rev:Array=wing.cells.duplicate()
  rev.reverse()
  for idx:int in rev:
   var cell:=v.chambers[idx]
   check(v.active==idx and cell.joined and not floor_hit(cell.center).is_empty(),"Retain parent span")
   await walk_edge(v,cell.goal,cell.far)
   await walk_edge(v,cell.far,cell.near)
   await toggle(v,cell,cell.near,"")
   w.global_position=v.frame.to_global(cell.center+Vector3.DOWN*4.);v.tick(h,.02);await frames(3)
   check(v.at(w.global_position)==cell.near,"Recover on permanent pad")
   await walk_edge(v,cell.near,cell.entry)
   tap(JOY_BUTTON_X);await frames(4)
   check(v.at(w.global_position)==v.gates[cell.entry],"Return through same gate")
  check(v.active<0 and not v.mechanism,"Release nested geometry")
  await walk_edge(v,wing.hatch,wing.hall)
  tap(JOY_BUTTON_X);await frames(4)
  check(v.at(w.global_position)==wing.seal,"Original staircase")
  await emergency(machine,v.saved_gravity)
  v=await enter(machine)
  check(v.chambers[wing.cells.back()].shown and not v.chambers[wing.cells.back()].joined,"Chart saved independently from bridge")
 # Leaving while plates are in motion must neither strand the walker
 # nor create a phantom surface on re-entry.
 var wing:=v.wings[0]
 var first:=v.chambers[0]
 await cross_gate(v,wing.ends[0]);await cross_gate(v,wing.seal)
 await cross_gate(v,wing.hatch)
 await walk_edge(v,first.entry,first.near)
 tap(JOY_BUTTON_X);v.tick(h,.38)
 check(v.travel>0.,"Start assembly")
 tap(JOY_BUTTON_X)
 check(v.assembling,"No double reversal")
 await walk_edge(v,first.near,first.entry)
 tap(JOY_BUTTON_X);await frames(4)
 check(v.active<0 and not v.mechanism and v.travel==0.,"Leave during motion")
 tap(JOY_BUTTON_X);await frames(4)
 check(v.active==0 and not first.joined and floor_hit(first.center).is_empty(),"No phantom deck")
 await walk_edge(v,first.entry,first.near)
 tap(JOY_BUTTON_X);v.tick(h,.39)
 await emergency(machine,v.saved_gravity)
 print("CELLS ",v.key," / ",v.chambers.size()," continuous paths and two-way controls")
 h._outside(false)
