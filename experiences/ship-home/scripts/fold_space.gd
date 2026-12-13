# SPDX-License-Identifier: GPL-3.0-or-later
extends "island_trail.gd"
## The folded volume uses its own gravity frame. A quarter turn changes
## which *physical* wall carries the next bridge. SDK locomotion stays Y-up.
const APERTURE:=Vector3(1.36,0,17)
const OFFSET:=Vector3(1250,60,0)
const RADIUS:=10.
const AXES:=["Floor","Starboard wall","Ceiling","Port wall"]
const TYPES:=["Iris","Choir","Orrery"]
const QUARTER:=PI*.5
var legs:Array[Dictionary]=[]
var rolling:Node3D
var face:=0
var bearing:=0
var saved_gravity:float
var turning:=false
var elapsed:=0.
var change:=0
var archive:bool
var origin:Node3D
var sample_at:Vector3

func generate(identity:String,inverted:bool) -> void:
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
 places.exit="Return to the entrance bridge."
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
 for i in legs.size():
  var path:=PackedVector3Array()
  for j in 9:path.append(nodes[i].p.lerp(nodes[i+1].p,j/8.))
  link(i,i+1,path,"fold")
 sample_at=point+Vector3(0,1.65,-3.)
 refresh()

func refresh() -> void:
 title="Gravity   ·   "+AXES[face]+"   /   "+str(roundi(gravity_scale()*100.))+"%"
 for i in legs.size():
  var node:=nodes[i+1]
  var label:String=TYPES[legs[i].kit]+"   ·   "+AXES[legs[i].face]
  places[node.kind]=label+"     "+("Scan the light, then leave through the gate." if i==legs.size()-1 else "Rotate here to connect "+AXES[legs[i+1].face]+". Rotate again to return.")

func gravity_scale() -> float:
 return .52 if face==2 else (.74 if face!=0 else 1.)

func open(h,machine) -> void:
 generate(machine.key,machine.archive)
 saved_gravity=h.walker.motor.gravity
 machine.destination=-1
 origin=machine.frame
 frame=Node3D.new();origin.add_child(frame);frame.position=OFFSET
 rolling=Node3D.new();frame.add_child(rolling);rolling.position.y=RADIUS
 var geometry=load("res://scripts/fold_vault.gd").new()
 geometry.build(self,h.flight.WALK_LAYER)
 h.kit.stow()
 place(h,0)
 h.notify("Gravity chamber  ·  Follow the illuminated bridge")

func place(h,id:int) -> void:
 bearing=id
 h.walker.stop_maneuvers()
 h.walker.velocity=Vector3.ZERO
 h.walker.global_position=frame.to_global(nodes[id].p+Vector3.UP*.07)
 h.walker.yaw=0. if id<legs.size() and face==legs[id].face else PI
 h.walker.pitch=-.11
 h.walker.reset_physics_interpolation()
 destination=-1;next_step=Vector3.INF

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
 for i in nodes.size():
  if local.distance_squared_to(nodes[i].p)<4.84:return i
 return -1

func other(id:int) -> int:
 return legs[id-1].face if face==legs[id].face else legs[id].face

func caption(id:int) -> String:
 if id==0 or id==legs.size():return "Return to entrance bridge"
 return "Turn gravity  ·  "+AXES[other(id)]

func use(h,id:int) -> void:
 if id<0 or at(h.walker.global_position)!=id:return
 h.kit.stow()
 if id==0 or id==legs.size():
  close(h,true);return
 var target:=other(id)
 change=posmod(target-face+2,4)-2
 turning=true;elapsed=0.;bearing=id
 h.walker.stationary=true
 h.walker.global_position=frame.to_global(nodes[id].p+Vector3.UP*.06)
 h.walker.velocity=Vector3.ZERO

func tick(h,dt:float) -> void:
 if turning:
  elapsed=minf(1.,elapsed+dt/(1.42 if absi(change)==2 else .94))
  rolling.rotation.z=-QUARTER*(face+change*smoothstep(0.,1.,elapsed))
  if elapsed<1.:return
  face=posmod(face+change,4);turning=false
  rolling.basis=Basis(Vector3.BACK,-QUARTER*face).orthonormalized()
  h.walker.stationary=false;h.walker.motor.gravity=saved_gravity*gravity_scale()
  h.walker.require_neutral=true
  destination=bearing+1 if face==legs[bearing].face else bearing-1
  h.walker.yaw=0. if destination>bearing else PI
  update_guide(nodes[bearing].p)
  refresh();h.notify(title)
  return
 var p:=frame.to_local(h.walker.global_position)
 if p.y< -2. or absf(p.x)>16. or p.y>24. or p.z>6. or p.z<nodes[-1].p.z-6.:
  place(h,bearing)
  h.notify("Recovered at "+nodes[bearing].name)
  return
 var node:=at(h.walker.global_position)
 if node>=0 and h.walker.is_on_floor():bearing=node

# Visitors keep their own gravity. Rotate around the common axis, not the pad.
func visitor_transform(flight,remote_angle:float) -> Transform3D:
 var pivot:Vector3=flight.to_local(rolling.global_position)
 var rotation:=rolling.basis*Basis(Vector3.BACK,-remote_angle)
 return Transform3D(rotation,pivot-rotation*pivot)
