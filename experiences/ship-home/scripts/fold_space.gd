# SPDX-License-Identifier: GPL-3.0-or-later
extends "fold_chambers.gd"
## The folded volume uses its own gravity frame. A quarter turn changes
## which *physical* wall carries the next bridge. SDK locomotion stays Y-up.
const APERTURE:=Vector3(1.36,0,17)
const OFFSET:=Vector3(1250,60,0)
const RADIUS:=10.
const AXES:=["Floor","Starboard wall","Ceiling","Port wall"]
const TYPES:=["Iris","Choir","Orrery"]
const QUARTER:=PI*.5
var using_fallback:=false
var rolling:Node3D
var bearing:=0
var saved_gravity:float
var turning:=false
var elapsed:=0.
var change:=0
var archive:bool
var origin:Node3D
var sample_at:Vector3
var _note_locale:=""

func generate(identity:String,inverted:bool) -> bool:
 guide=Compass.new()
 key=identity
 archive=inverted
 seed_key="gravity/v1/"+identity
 # Reserve a ceiling crossing and one side crossing. Grow the remaining
 # chain one neighbouring change at a time, avoiding a repeated face.
 var count:=(5 if archive else 4)+int(sample("tail")>.5)
 var ceiling:=1+floori(sample("inversion")*(count-1))
 var wall:=posmod(ceiling+floori(sample("wall")*(count-2)),count-1)+1
 var pattern:Array[int]=[0]
 for i in range(1,count):
  var options:=[1,3] if i==wall else [0,1,2,3]
  options.erase(pattern.back())
  if i+1==ceiling:options.erase(2)
  pattern.append(2 if i==ceiling else options[floori(sample("axis/"+str(i))*options.size())])
 var point:=Vector3.ZERO
 add_node("Threshold",point,2.2,"exit")
 places.exit=""
 for i in pattern.size():
  var kit:=int(sample("gallery/"+str(i))*TYPES.size())
  if i>0 and kit==legs.back().kit:kit=(kit+1)%TYPES.size()
  var length:=float(24+4*floori(sample("span/"+str(i))*4))
  var toward:Vector3=point+Vector3.FORWARD*length
  legs.append({"face":pattern[i],"kit":kit,"length":length})
  var kind:="joint"+str(i)
  var last:=i==pattern.size()-1
  add_node("Still eye" if last else "Axis "+str(i+1),toward,2.2,kind)
  places[kind]=""
  point=toward
 for n in (2 if archive else 1):branch(n)
 for i in legs.size():
  var path:=PackedVector3Array()
  for j in 9:path.append(nodes[i].p.lerp(nodes[i+1].p,j/8.))
  link(i,i+1,path,"fold")
 wire()
 if not all_routes_safe():
  # Discard the complete augmentation before creating any physical geometry.
  using_fallback=true
  for i in range(legs.size()+1,nodes.size()):
   stops.erase(nodes[i].kind);places.erase(nodes[i].kind)
  nodes.resize(legs.size()+1)
  var spine:=spans.slice(0,legs.size())
  spans.clear();guide=Compass.new()
  for i in nodes.size():guide.add_point(i,nodes[i].p)
  for span in spine:link(span.a,span.b,span.points,"fold")
  clear_chambers()
  wings.clear();rooms.clear();gates.clear();shoulders.clear()
  crossings.clear();pending.clear();veils.clear()
  if not all_routes_safe():return false
 sample_at=point+Vector3(0,1.65,-3.)
 refresh()
 return true

func refresh() -> void:
 places.exit=L.t("This gate takes you back to the entrance bridge.","relic")
 if _note_locale!=L.current():
  _note_locale=L.current()
  for n in wings.size():
   var wing:=wings[n]
   places[nodes[wing.seal].kind]=_stairs_note(wing.a,wing.b)
   if wing.open:_describe_dial(n)
  for room in chambers:
   if room.shown:_describe_cell(room)
 title="Gravity   ·   "+AXES[face]+"   /   "+str(roundi(gravity_scale()*100.))+"%"
 if active>=0:
  var cell:=chambers[active]
  title=nodes[cell.entry].name+"   ·   "+str(cell.level)+" / "+str(wings[cell.wing].cells.size())
 for i in legs.size():
  var node:=nodes[i+1]
  var label:String=L.t(TYPES[legs[i].kit],"atlas-paper")+"   ·   "+AXES[legs[i].face]
  if i==legs.size()-1:
   places[node.kind]=label+"     "+L.t("Scan the light, then go through the gate to return to the entrance bridge.","relic")
  else:
   places[node.kind]=label+" → "+AXES[legs[i+1].face]+"     "+L.t("Turn gravity here to bring the next bridge underfoot. Turn it again to go back.","relic")

func gravity_scale() -> float:
 return .52 if face==2 else (.74 if face!=0 else 1.)

func open(h,machine) -> void:
 if not generate(machine.key,machine.archive):
  h.fold_space=null;h.notify(L.t("The chamber is unstable. You can still cross the bridge.","relic"));return
 for n in wings.size():
  if h.kit.known(heart_id(n)):
   reveal(n)
   for idx:int in wings[n].cells:chart_cell(idx)
  elif h.kit.known(record_id(n)):reveal(n)
 saved_gravity=h.walker.motor.gravity
 machine.destination=-1
 origin=machine.frame
 frame=Node3D.new();origin.add_child(frame);frame.position=OFFSET
 rolling=Node3D.new();frame.add_child(rolling);rolling.position.y=RADIUS
 var geometry=load("res://scripts/fold_vault.gd").new()
 geometry.build(self,h.flight.WALK_LAYER)
 if not wings.is_empty():
  var stairs=load("res://scripts/fold_stairs.gd").new()
  stairs.build(self,h.flight.WALK_LAYER)
 h.kit.stow()
 place(h,0)
 h.notify(L.t("Gravity chamber  ·  Follow the lights along the bridge.","relic"))

func record_id(n:int) -> String:
 return "dial-"+key+"-"+str(n)

func place(h,id:int) -> void:
 bearing=id
 h.walker.stop_maneuvers()
 h.walker.velocity=Vector3.ZERO
 h.walker.global_position=frame.to_global(nodes[id].p+Vector3.UP*.07)
 if hatches.has(id):h.walker.yaw=PI
 elif inner.has(id):
  var cell:=chambers[inner[id]]
  h.walker.yaw=PI if id in [cell.far,cell.goal] else 0.
 elif shoulders.has(id):h.walker.yaw=signf(nodes[id].p.x)*QUARTER
 elif veils.has(id):h.walker.yaw=0.
 elif rooms.has(id):
  var run:Array=wings[rooms[id]].run
  var step:=run.find(id)
  var next:int=run[step+1 if step<run.size()-1 else step-1]
  var aim:Vector3=nodes[next].p-nodes[id].p
  h.walker.yaw=atan2(-aim.x,-aim.z)
 else:h.walker.yaw=0. if id<legs.size() and face==legs[id].face else PI
 h.walker.pitch=-.11
 h.walker.reset_physics_interpolation()
 update_guide(nodes[id].p)

func close(h,return_to_entry:bool) -> void:
 if turning:h.walker.stationary=false
 h.walker.motor.gravity=saved_gravity
 if return_to_entry:
  h.walker.stop_maneuvers();h.walker.velocity=Vector3.ZERO
  h.walker.global_position=origin.to_global(APERTURE+Vector3(-1.36,.07,-2.75))
  h.walker.yaw=0.;h.walker.pitch=-.13
  h.walker.reset_physics_interpolation()
 frame.hide();frame.process_mode=Node.PROCESS_MODE_DISABLED;frame.queue_free()
 h.fold_space=null

func at(pos:Vector3) -> int:
 if turning:return -1
 var local:=frame.to_local(pos)
 for i:int in drives:
  if local.distance_squared_to(nodes[i].p)<nodes[i].r*nodes[i].r:return i
 for i:int in gates:
  if local.distance_squared_to(nodes[i].p)<nodes[i].r*nodes[i].r:return i
 if watch and regulator>=0 and local.distance_squared_to(nodes[regulator].p)<nodes[regulator].r*nodes[regulator].r:return regulator
 for i in legs.size()+1:
  if local.distance_squared_to(nodes[i].p)<4.84:return i
 return -1

func other(id:int) -> int:
 return legs[id-1].face if face==legs[id].face else legs[id].face

func caption(id:int) -> String:
 if id==0 or id==legs.size():return "Return to entrance bridge"
 if id>=0 and id==regulator:return Ledger.t("access")
 if inner.has(id) or hatches.has(id):return chamber_caption(id)
 if shoulders.has(id):
  var wing:=wings[rooms[gates[id]]]
  return "Take "+SIGN[rooms[gates[id]]]+" stairs  ·  Axis "+str(wing.b if shoulders[id]==wing.a else wing.a)
 if veils.has(id):return "Back to "+SIGN[rooms[id]]+" stairs"
 if rooms.has(id):
  if veils.has(gates[id]):return "Enter "+HALL[rooms[id]] if wings[rooms[id]].open else "Unseal the engraving"
  return "Return to axis "+str(shoulders[gates[id]])
 return "Turn gravity  ·  "+AXES[other(id)]

func use(h,id:int) -> void:
 if id<0 or at(h.walker.global_position)!=id:return
 h.kit.stow()
 if id==0 or id==legs.size():
  close(h,true);return
 if id==regulator and watch:
  watch.examine(h);return
 if drives.has(id):
  drive(h,id);return
 if gates.has(id):
  var to:int=gates[id]
  if inner.has(id) or inner.has(to):enter_cell(h,to)
  if veils.has(to):reveal(rooms[to])
  face=arrival(to)
  rolling.basis=Basis(Vector3.BACK,-QUARTER*face).orthonormalized()
  h.walker.motor.gravity=saved_gravity*gravity_scale()
  h.walker.require_neutral=true
  place(h,to);refresh()
  if active>=0:
   var hint:=L.t("Follow the lights around the rim.","relic") if not chambers[active].joined else L.t("Bridge ready","atlas-paper")
   h.notify(title+"  ·  "+hint)
  else:h.notify(nodes[to].name+"  ·  "+caption(to))
  return
 var target:=other(id)
 change=posmod(target-face+2,4)-2
 turning=true;elapsed=0.;bearing=id
 h.walker.stationary=true
 h.walker.global_position=frame.to_global(nodes[id].p+Vector3.UP*.06)
 h.walker.velocity=Vector3.ZERO

func tick(h,dt:float) -> void:
 if _note_locale!=L.current():refresh()
 if turning:
  elapsed=minf(1.,elapsed+dt/(1.42 if absi(change)==2 else .94))
  rolling.rotation.z=-QUARTER*(face+change*smoothstep(0.,1.,elapsed))
  if elapsed<1.:return
  face=posmod(face+change,4);turning=false
  rolling.basis=Basis(Vector3.BACK,-QUARTER*face).orthonormalized()
  h.walker.stationary=false;h.walker.motor.gravity=saved_gravity*gravity_scale()
  h.walker.require_neutral=true
  var ahead:bool=face==legs[bearing].face
  if destination<0:destination=bearing+1 if ahead else bearing-1
  h.walker.yaw=0. if ahead else PI
  update_guide(nodes[bearing].p)
  refresh();h.notify(title)
  return
 var p:=frame.to_local(h.walker.global_position)
 var lost:bool=p.y< -2. or absf(p.x)>16. or p.y>24. or p.z>6. or p.z<nodes[legs.size()].p.z-6.
 if active>=0:
  tick_cell(h,dt)
  var cell:=chambers[active]
  var local:Vector3=p-cell.center
  lost=local.y< -2. or local.y>30. or absf(local.x)>cell.radius+6. or absf(local.z)>cell.radius+11.
 elif rooms.has(bearing):
  var wing:=wings[rooms[bearing]]
  var center:Vector3=nodes[bearing].p if veils.has(bearing) or hatches.has(bearing) else wing.base
  lost=p.y< -2. or p.y>39. or absf(p.x-center.x)>21. or absf(p.z-center.z)>21.
  if not lost and not veils.has(bearing) and h.walker.is_on_floor():
   for id:int in wing.run:
    if p.distance_squared_to(nodes[id].p)<5.:bearing=id
 if lost:
  place(h,bearing)
  h.notify(L.t("You’re back at %s.","relic")%nodes[bearing].name)
  return
 var node:=at(h.walker.global_position)
 if node>=0 and h.walker.is_on_floor():
  if not faces_at(node).has(face):
   # Jet-assisted skips must not strand a visitor on an inactive wall.
   place(h,bearing);return
  bearing=node

# Visitors keep their own gravity. Rotate around the common axis, not the pad.
func visitor_transform(flight,remote_angle:float,remote_position:=Vector3.INF) -> Transform3D:
 if remote_position.is_finite():
  var local:=frame.to_local(flight.to_global(remote_position))
  if absf(local.x)>32.:return Transform3D.IDENTITY
 var pivot:Vector3=flight.to_local(rolling.global_position)
 var rotation:=rolling.basis*Basis(Vector3.BACK,-remote_angle)
 return Transform3D(rotation,pivot-rotation*pivot)
