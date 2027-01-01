# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A trip belongs to the platform. A call from the other landing moves the
## empty car, while the caller retains their footing, camera and controls.
const Dock=preload("dock_access.gd")
const Assembly=preload("lift_assembly.gd")
const DeckText=preload("deck_labels.gd")
const SECONDS:=1.75
const NO_ROOM:="The lift path is blocked."
const WAIT:="Wait for the lift to arrive."
var gate:Assembly
var occupied:=false
var departure:={}
var step_from:Vector3
var feet:Vector3
var start:=0.
var stop:=0.
var phase:=0.
var reversing:=false
var speed:=1.
var duration:=SECONDS
var check_in:=0.
var held:=false
var visual:Transform3D
var pivot:Transform3D
var spring:=0.
var lens_near:=0.
var first_person:=false
var toes:Dictionary={}
var support:=preload("lift_support.gd").new()
var active:bool:
 get:return gate!=null

func available(car:Assembly,at:Vector3)->bool:
 if not is_instance_valid(car.platform):return false
 if minf(absf(at.y-car.upper),absf(at.y-car.lower))>.35:return false
 var distance:=Vector2(at.x-car.platform.position.x,at.z-car.platform.position.z).length()
 return distance<car.radius+(.12 if absf(at.y-car.platform.position.y)<.35 else .48)

func call_needed(car:Assembly,at:Vector3)->bool:
 return absf(car.platform.position.y-at.y)>.35

func _people(h)->Array[Vector3]:
 var others:Array[Vector3]=[]
 for guest in h.passengers.guests.values():others.append(guest.node.global_position)
 var bridge=h.crew.bridge
 for guest in bridge.visitors.actors.values():
  if not guest.shore or gate.outer:others.append(guest.root.global_position)
 # The captain cannot see the port from the galley. Still honour an
 # admitted crew member under the lock, even when culled from this view.
 if bridge.guest or h.crew.captain:
  for id in bridge.net.poses:
   if id==bridge.net.visit or not bridge.net.members.has(id):continue
   var packet=bridge.net.poses[id]
   if packet.size()!=14:continue
   var p=packet[13]
   if not bridge.valid(p) or p[0]==bridge.ABSENT:continue
   if p[0] in [bridge.SHORE,bridge.LOCK] and (not gate.outer or p[8]!=h.flight.berth):continue
   others.append(Vector3(p[1],p[2],p[3]))
 if not occupied:others.append(h.walker.global_position)
 return others

# The port is flat, while the island's footpath can slope by several cm.
# Stop flush with the highest piece of walkable ground under the rim. A
# container or a rover must still pass the full clearance check below.
func _ground(h)->float:
 var space:PhysicsDirectSpaceState3D=h.get_world_3d().direct_space_state
 var center:=gate.platform.global_position
 center.y=gate.lower
 var result:=gate.lower
 for i in 9:
  var at:=center if i==8 else center+Vector3.BACK.rotated(Vector3.UP,TAU*i/8.)*(gate.radius-.02)
  var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.12,at-Vector3.UP*.02,h.flight.WALK_LAYER,[gate.platform.get_rid(),h.walker.get_rid()])
  var hit:=space.intersect_ray(ray)
  if not hit.is_empty() and hit.normal.y>.95:result=maxf(result,hit.position.y)
 return result

func _clear(h,destination:float)->bool:
 var axis:=gate.platform.global_position
 var low:=minf(axis.y,destination)
 var high:=maxf(axis.y,destination)
 var space:PhysicsDirectSpaceState3D=h.get_world_3d().direct_space_state
 var q:=PhysicsShapeQueryParameters3D.new()
 q.exclude=[gate.platform.get_rid(),gate.barrier.get_rid(),h.walker.get_rid()]
 q.collision_mask=7|h.flight.WALK_LAYER if gate.outer else 7
 # The cabin and the field occupy separate layers. Check the swept load,
 # including the rider's head, independently of the moving door colliders.
 var shape:=CylinderShape3D.new()
 shape.radius=gate.radius-.04;shape.height=high-low+1.43
 q.shape=shape
 q.transform=Transform3D(Basis.IDENTITY,Vector3(axis.x,low+.026+shape.height*.5,axis.z))
 if not space.intersect_shape(q,1).is_empty():return false
 var crowd:=_people(h)
 for person in crowd:
  if person.y<low-1.36 or person.y>high+1.39:continue
  if Vector2(person.x-axis.x,person.z-axis.z).length()<gate.radius+.22:return false
 if gate.outer and low<gate.lower+1.45:
  # A parked rover has no collision layer when the field is culled.
  var cart:Dictionary=h.rover.data()
  if not h.rover.berthed() and int(cart.get("site",1))==h.flight.berth:
   var buggy:Vector3=h.rover.global_position if h.rover.visible else h.flight.to_global(h.rover.origin()+Vector3(cart.x,cart.y,cart.z))
   if Vector2(buggy.x-axis.x,buggy.z-axis.z).length()<gate.radius+1.23:return false
 if not occupied:return true
 # A free disk is insufficient if every path off it ends in a wall.
 var landing:=Vector3(axis.x,destination,axis.z)
 var car_foot:=landing+feet
 var capsule:=CapsuleShape3D.new();capsule.radius=.25;capsule.height=1.30
 q.shape=capsule
 q.collision_mask=h.flight.WALK_LAYER if gate.outer and absf(destination-gate.lower)<.2 else 3
 for i in 12:
  var outward:=Vector3.BACK.rotated(Vector3.UP,TAU*i/12.)
  var at:=landing+outward*(gate.radius+.35)
  var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.14,at-Vector3.UP*.23,q.collision_mask,q.exclude)
  var hit:=space.intersect_ray(ray)
  if hit.is_empty() or hit.normal.y<.8:continue
  q.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*(maxf(.0,hit.position.y-at.y)+.701))
  q.motion=Vector3.ZERO
  if not space.intersect_shape(q,1).is_empty():continue
  q.motion=car_foot-at
  if space.cast_motion(q)[0]<1.:continue
  var clear:=true
  for person in crowd:
   if person.distance_to(at)<.49:clear=false;break
  if clear:return true
 return false

func begin(h,car:Assembly,target:float)->void:
 if active or h.riding:
  h.notify(DeckText.t(WAIT));return
 var w:ShipWalker=h.walker
 if not available(car,w.position):return
 departure={}
 if car.outer and h.crew.bridge.guest:
  departure=Dock.ticket(h.crew.bridge,car)
  if departure.is_empty() or not Dock.reachable(h,car):
   departure={};Dock.reject(h);return
 elif car.outer and h.outside:
  if car!=h.studio.dock_gate or not h.day.board_at_lift():return
  if h.day.yard_lift():
   departure=h.day.boarding.ticket(h.day,car)
   if departure.is_empty():return
 gate=car;start=car.platform.position.y
 occupied=not call_needed(gate,w.position)
 stop=target if occupied else (car.upper if absf(w.position.y-car.upper)<.35 else car.lower)
 if gate.outer and stop==gate.lower:stop=_ground(h)
 step_from=w.position-car.platform.position
 feet=step_from.slide(Vector3.UP).limit_length(gate.radius-.36)
 if gate.outer:feet.x=clampf(feet.x,-.255,.255)
 if not occupied and step_from.slide(Vector3.UP).length()<car.radius+.23:
  h.notify(DeckText.t("Step outside the ring to call the lift."));gate=null;return
 if not _clear(h,stop):
  h.notify(DeckText.t(NO_ROOM));gate=null;return
 gate.update(0.)
 phase=0.;speed=1.;check_in=.16;reversing=false;held=false;duration=SECONDS
 if not occupied:
  h.notify(DeckText.t("Lift on its way."));return
 duration+=clampf((step_from.slide(Vector3.UP)-feet).length()-.22,0.,.18)
 h.ride_platform=car.platform;h.lift_start=start;h.lift_end=stop
 h.ride_time=0.;h.riding=true;h.message_time=0.
 w.stationary=true;w.velocity=Vector3.ZERO;w.is_moving=false
 w.lift_view=true;w.shadow.hide()
 visual=w.visual.transform;pivot=w.pivot.transform;spring=w.arm.spring_length
 lens_near=w.camera.near;first_person=w.sight.active
 if first_person:w.sight.hide()
 if w.motion:w.motion.pose_at_rest()
 toes.clear()
 support.side=""
 if w.skeleton:
  if not w.equipment.presented_item:support.choose(w.pose,w.visual,feet,gate)
  for side in ["L","R"]:
   var foot:int=w.pose.bones["foot."+side]
   toes[side]=w.skeleton.to_global(w.pose.point(foot))-w.position

func cancel()->void:
 if active and phase<.96 and not reversing:
  reversing=true;check_in=0.

func _position(h,height:float)->void:
 if gate.outer:h.studio.set_exit_height(height)
 else:gate.platform.position.y=height

func abort(h)->void:
 departure={}
 if not active:return
 _position(h,start)
 gate.update(0.)
 if occupied:
  h.walker.position=gate.platform.position+step_from
  _restore(h)
  h.riding=false;h.ride_platform=null;h.walker.stationary=false
  if gate.outer:h._set_ship_view(h.outside)
 gate=null

func _restore(h)->void:
 var w:ShipWalker=h.walker
 w.lift_view=false;w.pivot.transform=pivot;w.arm.spring_length=spring;w.camera.near=lens_near
 w.visual.transform=visual;w.visual.visible=not first_person
 if w.motion:w.motion.pose_at_rest()
 w.require_neutral=true

func advance(h,dt:float)->bool:
 # Fast station navigation and profile restore can position the cars without
 # a trip. Reconcile only the mechanical stops, never drag the player along.
 for car:Assembly in [h.studio.deck_gate,h.studio.dock_gate]:
  if car!=gate and not is_equal_approx(car.parked,car.platform.position.y):car.update(0.)
 if not active:return false
 check_in-=dt
 if check_in<=0. and phase<.91:
  check_in=.105
  held=not _clear(h,start if reversing else stop)
  if held:
   speed=0.
   if not reversing:
    h.notify(DeckText.t(NO_ROOM));reversing=true
    held=not _clear(h,start)
   elif phase>.16 and _clear(h,stop):
    # Do not retreat through another passenger. Complete the journey
    # only if that direction has cleared, otherwise wait with rails up.
    reversing=false;held=false
 if held:return false
 speed=move_toward(speed,-1. if reversing else 1.,dt*9.)
 phase=clampf(phase+speed*dt/duration,0.,1.)
 var motion:=smoothstep(.145,.885,phase)
 var height:=lerpf(start,stop,motion)
 _position(h,height)
 gate.update(smoothstep(.08,.21,phase)*(1.-smoothstep(.855,1.,phase)))
 if occupied:
  h.ride_time=phase
  _ride(h,motion,dt)
 if phase>0. and phase<1.:return false
 if phase>=1. and not departure.is_empty():
  if departure.has("visit"):
   if departure!=Dock.ticket(h.crew.bridge,gate):
    abort(h);Dock.reject(h);return false
  elif not h.day.boarding.arrive(h.day,gate,departure,occupied):
   abort(h);return false
 departure={}
 if occupied:
  _restore(h)
  h.ride_time=1.;h.lift_end=gate.lower if absf(height-gate.lower)<.2 else gate.upper
 gate=null
 return occupied

func _ride(h,motion:float,dt:float)->void:
 var w:ShipWalker=h.walker
 var step:=smoothstep(0.,.155,phase)
 w.position=gate.platform.position+step_from.lerp(feet+Vector3.UP*.019,step)
 var rise:=smoothstep(.08,.205,phase)*(1.-smoothstep(.205,.365,phase))
 var brake:=smoothstep(.685,.855,phase)*(1.-smoothstep(.855,1.,phase))
 var weight:float=rise if stop>start else brake
 w.visual.position=visual.origin+Vector3.UP*(.022*sin(PI*step)-.046*weight)
 if w.skeleton and toes.size()==2:
  if w.motion:w.motion.pose_at_rest()
  var forward:=w.visual.global_basis.z.normalized()
  for side in ["L","R"]:
   var sign_side:float=-1 if side=="L" else 1
   var stride:=smoothstep(0.,.10,phase) if side=="L" else smoothstep(.055,.155,phase)
   var foot:=gate.platform.position+step_from.lerp(feet+Vector3.UP*.019,stride)+Vector3(toes[side])
   if step_from.slide(Vector3.UP).distance_to(feet)>.06:foot.y+=.069*sin(PI*stride)
   w.pose.reach(w.pose.bones["thigh."+side],w.pose.bones["shin."+side],w.pose.bones["foot."+side],foot,forward+Vector3.RIGHT*sign_side*.13)
  var grip:=smoothstep(.08,.24,phase)*(1.-smoothstep(.77,.903,phase))
  support.steady(w.pose,gate.platform.global_position,grip)
  w.behavior.correctives.apply(dt)
 # Retract the boom before it could intersect a ceiling. The eye crosses
 # the hull inside the real sleeve, with the seal and trim on both layers.
 var distance:=gate.upper-gate.platform.position.y
 var inside:=smoothstep(.0,.235,phase)*(1.-smoothstep(.77,1.,phase))
 var close:=1. if first_person else inside
 w.arm.spring_length=lerpf(spring,.001,close)
 if not first_person:w.pivot.position.y=lerpf(pivot.origin.y,w.AVATAR_EYE_HEIGHT,inside)+.29*sin(PI*inside)
 w.pivot.rotation.x=lerpf(pivot.basis.get_euler().x,-.21,inside)
 w.camera.near=lerpf(lens_near,.19,close)
 w.visual.visible=not w.camera.current or (not first_person and w.arm.spring_length>.59)
 if gate.outer:
  var outside:=distance>=w.AVATAR_EYE_HEIGHT+.23
  if h.viewing_exterior!=outside:h._set_ship_view(outside)
