# SPDX-License-Identifier: GPL-3.0-or-later
extends "fold_space.gd"

class Trap extends Fold:
 func wire() -> void:
  super.wire()
  # Closed loop: both ends put the walker back inside the same stairwell.
  var wing:=wings[0]
  pair(wing.run.front(),wing.run.back())
  pair(wing.ends.front(),wing.ends.back())

func recipes() -> void:
 var states:=0
 for k in 512:
  var v:=Fold.new()
  check(v.generate("fold/test/"+str(k),k%2==0) and not v.using_fallback,"Generated safe seed "+str(k))
  check(v.wings.size()==(2 if v.archive else 1),"Expected stairwells")
  for i in v.nodes.size():states+=v.faces_at(i).size()
  for span in v.spans:
   if span.kind!="stairs":continue
   var delta:Vector3=span.points[-2]-span.points[1]
   check(delta.y>0. and delta.y<Vector2(delta.x,delta.z).length()*.45,"Gentle grade")
  var wing:=v.wings[0]
  v.gates.erase(wing.hall)
  check(not v.all_routes_safe(),"Reject a missing way back")
 var bad:=Trap.new()
 check(bad.generate("trap",true) and bad.using_fallback and bad.wings.is_empty(),"Discard a portal cycle")
 check(bad.guide.get_point_count()==bad.legs.size()*8+1 and bad.route(bad.nodes[-1].p,0).size()==bad.guide.get_point_count(),"No stale shortcuts")
 bad.spans.pop_front()
 check(not bad.all_routes_safe(),"Reject a missing entrance bridge")
 print("PATHS 512 seeds / ",states," states, missing return, closed cycle, disconnected spine")

func run() -> void:
 recipes()
 await prepare_islands()
 for machine in f.machines:await inspect(machine)
 print("PATHS ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func enter(machine) -> Fold:
 formation=machine;place(Fold.APERTURE);await frames(4)
 tap(JOY_BUTTON_X);await frames(5)
 check(h.fold_space!=null,"Enter")
 formation=h.fold_space
 return h.fold_space

func cross_gate(v:Fold,id:int) -> void:
 place(v.nodes[id].p);await frames(4)
 check(h._station()=="axis/"+str(id),"Prompt at "+str(id))
 tap(JOY_BUTTON_X);await frames(5)
 check(v.bearing==v.gates[id] and v.at(w.global_position)==v.gates[id],"Arrival via X at "+str(id))
 check(w.is_on_floor() and not w.stationary and v.faces_at(v.bearing).has(v.face),"Usable destination")

func path_span(v:Fold,a:int,b:int) -> void:
 var idx:=v.spans.find_custom(func(span):return span.a==a and span.b==b or span.a==b and span.b==a)
 check(idx>=0,"Connected "+str(a)+" to "+str(b))
 if idx>=0:await walk(v,idx,v.spans[idx].b==a)

func hall_loop(_v:Fold,wing:Dictionary) -> Array[int]:
 return [wing.hall]

# A complete lap with NO positional reset between any two spans, no falls,
# no emergency action, no scanner unlock and no alternative exit.
func lap(v:Fold,wing:Dictionary) -> void:
 var route:Array[int]=[0]
 for i in range(1,wing.a+1):route.append(i)
 route.append(wing.ends[0])
 for id:int in wing.run:
  route.append(id)
  if id==wing.seal:route.append_array(hall_loop(v,wing));route.append(id)
 route.append(wing.ends[1])
 for i in range(wing.b,-1,-1):route.append(i)
 for i in route.size()-1:
  var a:=route[i];var b:=route[i+1]
  if v.gates.get(a,-1)==b:
   tap(JOY_BUTTON_X);await frames(4)
   check(v.at(w.global_position)==b,"Lap gate "+str(a))
   continue
  var idx:=v.spans.find_custom(func(edge):return (edge.a==a and edge.b==b) or (edge.a==b and edge.b==a))
  if idx<0:check(false,"Gap on lap");return
  var span:=v.spans[idx]
  if span.kind=="fold" and v.face!=v.legs[span.a].face:
   v.destination=b;v.update_guide(v.nodes[a].p)
   check(v.next_step==v.nodes[a].p,"Stop at switch before wrong-way bridge")
   tap(JOY_BUTTON_X)
   for j in 92:v.tick(h,1./60.)
   await frames(3)
   check(v.face==v.legs[span.a].face,"Lap turn")
  w.set_physics_process(false)
  var walked:=traverse(span,span.b==a,false)
  w.velocity=Vector3.ZERO;w.set_physics_process(true)
  await frames(3)
  check(walked and v.frame.to_local(w.global_position).distance_to(v.nodes[b].p)<.35,"No reset on "+str(a)+" to "+str(b))
 check(v.at(w.global_position)==0,"Closed lap has exit")
 tap(JOY_BUTTON_X);await frames(3)
 check(h.fold_space==null,"Lap ends on the entrance bridge")

func emergency(machine,gravity:float) -> void:
 tap(JOY_BUTTON_START);await frames(2)
 var recovery:int=h.menu.items.find_custom(func(b):return b.text=="Emergency return")
 check(h.paused and recovery>=0,"Optional recovery")
 for i in recovery:tap(JOY_BUTTON_DPAD_DOWN)
 tap(JOY_BUTTON_B);await frames(5)
 check(h.fold_space==null and not h.paused and not w.stationary and w.walking and not h.computer.visible,"Emergency exit")
 check(is_equal_approx(w.motor.gravity,gravity) and machine.frame.to_local(w.global_position).distance_to(Fold.APERTURE)<4.,"Safe on bridge")

func inspect(machine) -> void:
 var site:int=h.store.BERTH_KEYS.find(machine.key)
 var gravity:=w.motor.gravity
 f.reset(site);h.store.berth=site;h._outside(true);await frames(4)
 var v:=await enter(machine)
 if not v:return
 for n in v.wings.size():
  var wing:=v.wings[n]
  var run:Array=wing.run
  var ends:Array=wing.ends
  var hub:Vector3=v.nodes[wing.a].p
  for i in wing.a:
   if i>0:await turn(v,i,v.legs[i].face)
   await walk(v,i,false)
  check(not v.places.has(v.nodes[wing.hall].kind) and v.guide.is_point_disabled(wing.hall),"Uncharted hall")
  v.track(wing.seal,hub)
  check(v.next_step==v.nodes[ends[0]].p and v.remaining<64.,"Visor points at nearby portal, no warp metres")
  await path_span(v,wing.a,ends[0])
  await cross_gate(v,ends[0])
  check(v.destination==wing.seal and v.next_step.distance_to(v.nodes[run[0]].p)<9.,"Keep route after crossing")
  var c:Vector3=wing.base
  if n==0:
   await view(c+Vector3(-11.,13.,15.),c+Vector3(0.,7.,0.),"stairs-"+v.key)
   await view(c+Vector3(-9.,29.,14.),c+Vector3(0.,8.,0.),"stairs")
   await view(v.nodes[run.front()].p+Vector3(0.,2.36,.25),c+Vector3(-5.,5.,-6.),"rise-"+v.key)
   w.camera.make_current()
  for j in range(1,run.size()):
   await path_span(v,run[j-1],run[j])
   place(v.nodes[run[j]].p);await frames(4);v.tick(h,.02)
   check(v.bearing==run[j],"Remember landing")
   if run[j]!=wing.seal:continue
   w.global_position+=Vector3.DOWN*35.;v.tick(h,.02)
   check(v.at(w.global_position)==wing.seal,"Recover to same flight")
   await cross_gate(v,wing.seal)
   check(wing.open and v.places.has(v.nodes[wing.hall].kind),"Hall charted")
   var p:Vector3=v.nodes[wing.hall].p
   await view(p+Vector3(-3.72,2.36,1.48),p+Vector3(0.,3.,-4.),"hall-"+v.key+str(n))
   await view(p+Vector3(0.,2.,.35),p+Vector3(0.,3.,-4.),"hall")
   w.camera.make_current()
   await scan_samples({v.record_id(n):p})
   h.set_physics_process(true);h._open_walk_menu();await frames(4)
   var pc=h.computer
   if pc.visible:
    pc.select(0);await frames(3);await shot("map");pc.activate();await frames(3)
   h.set_physics_process(false)
   check(v.destination==0 and v.next_step==p,"Return guide starts at same ring")
   await cross_gate(v,wing.hall)
   check(v.destination==0,"Home guide persists across a portal")
  await cross_gate(v,run.back())
  await path_span(v,ends[1],wing.b)
  await path_span(v,wing.b,ends[1])
  await cross_gate(v,ends[1])
  for j in range(run.size()-1,0,-1):await path_span(v,run[j],run[j-1])
  await cross_gate(v,run.front())
  await path_span(v,ends[0],wing.a)
  for i in range(wing.a-1,-1,-1):
   if v.face!=v.legs[i].face:await turn(v,i+1,v.legs[i].face)
   await walk(v,i,true)
  check(v.at(w.global_position)==0,"Reach original threshold without rescue")
  tap(JOY_BUTTON_X);await frames(4)
  check(not h.fold_space and w.motor.gravity==gravity,"Walk out normally")
  v=await enter(machine)
  check(v.wings[n].open,"Remember scanned room")
 print("PATHS ",v.key," reversible routes: ",v.wings.size())
 for n in v.wings.size():
  await lap(v,v.wings[n])
  v=await enter(machine)
 var first:=v.wings[0]
 await cross_gate(v,first.ends[0])
 await cross_gate(v,first.seal)
 h._open_walk_menu();await frames(3)
 await emergency(machine,gravity)
 v=await enter(machine)
 place(v.nodes[1].p);await frames(4);tap(JOY_BUTTON_X);v.tick(h,.3)
 check(v.turning,"Mid-turn")
 var remote:Vector3=f.to_local(v.frame.to_global(v.nodes[first.seal].p))
 check(v.visitor_transform(f,0.,remote)==Transform3D.IDENTITY,"Annex visitors do not rotate with cylinder")
 await emergency(machine,gravity)
 h._outside(false)
