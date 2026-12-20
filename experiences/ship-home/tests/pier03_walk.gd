# SPDX-License-Identifier: GPL-3.0-or-later
extends "pier03_ferry.gd"
## Public approaches, including the boat route and the no-jump path from
## the pad to both counters. Ground the walker and use normal input.
const Map=preload("res://scripts/pier03/layout.gd")
var ship
var centre:Vector3
var approaches:=0
var stride_count:=0

func flat(pos:Vector3)->Vector2:return Vector2(pos.x,pos.z)
func here()->Vector3:return ship.to_local(h.walker.global_position)-centre
func island(pos:Vector3)->Vector3:return ship.to_global(centre+pos)

func place(feet:Vector3)->void:
 h.walker.global_position=island(feet+Vector3.UP*.05)
 h.walker.velocity=Vector3.ZERO
 h.walker.reset_physics_interpolation()
 for i in 15:await physics_frame

func release()->void:
 for name in ["left","right","forward","back"]:
  Input.action_release("walk_"+name)
  Input.action_release("walk_key_"+name)

func stroll(target:Vector2,note:String)->bool:
 var key:="walk_" if Input.get_connected_joypads().is_empty() else "walk_key_"
 var point:=island(Vector3(target.x,0,target.y))
 h.walker.yaw=0.
 var n:=mini(450,ceili(flat(here()).distance_to(target)*29.)+80)
 var moved_from:=here()
 for i in n:
  var gap:Vector3=point-h.walker.global_position
  if flat(gap).length()<.13:break
  if i%36==35:
   if flat(moved_from-here()).length()<.04:break
   moved_from=here()
  for axis in [["right",gap.x],["left",-gap.x],["forward",-gap.z],["back",gap.z]]:
   if axis[1]>.022:Input.action_press(key+axis[0],clampf(axis[1]*2.25,.28,1.))
   else:Input.action_release(key+axis[0])
  stride_count+=1
  await physics_frame
 release()
 for i in 6:await physics_frame
 var distance:=flat(here()).distance_to(target)
 var ok:=check(distance<.36 and h.walker.is_on_floor(),"%s • destination %s, feet %s"%[note,target,here()])
 if ok:approaches+=1
 return ok

func sit_and_rise(seat:Node3D)->void:
 var start:Vector3=h.walker.global_position
 if not check(h._station()=="rest" and h._rest_place()==seat,"Bench "+str(here())+" got "+h._station()):return
 check(h._station_target("rest").distance_to(seat.global_position)<.04,"Rest hint points to seat")
 use()
 for i in 48:
  if h.leisure:break
  await physics_frame
 if not check(h.leisure==seat and h.walker.stationary,"Sit on the garden bench"):return
 use()
 for i in 14:await physics_frame
 check(not h.leisure and not h.walker.stationary and h.walker.is_on_floor(),"Get up onto solid ground")
 check(flat(h.walker.global_position-start).length()<.25,"Do not strand a walker behind railings")
 if h.leisure:h._end_leisure()

func run()->void:
 h=load("res://main.tscn").instantiate()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host()
 h.store.directory="user://test-pier-walk-"+str(Time.get_ticks_usec())
 profile("gardener")
 ship=h.flight
 centre=ship.BERTHS[1]+ship.ISLAND_CENTER
 var seats:Array[Marker3D]=ship.orchard_park.places
 check(seats.size()==16,"Two places in each gazebo and eight path benches")
 check(ship.climates[1].porches.size()>=30,"Porch lights follow the island clock")
 for j in Map.PAVILIONS.size():
  var v:Vector4=Map.PAVILIONS[j]
  var frame:=Transform3D(Basis(Vector3.UP,deg_to_rad(v.w)),Vector3(v.x,v.y,v.z))
  var from:=frame*Vector3(0,0,2.69)
  await place(from)
  if not await stroll(flat(frame.origin),"Enter garden shelter %d"%j):continue
  var left:Node3D=h._rest_place()
  if check(left!=null,"A seat within reach"):await sit_and_rise(left)
  await stroll(flat(from),"Leave garden shelter %d"%j)
 for seat in seats:
  var goal:Vector3=seat.to_global(seat.get_meta("approach"))
  var camp:Vector3=ship.to_local(goal)-centre
  await place(camp+Vector3.UP*.28)
  for i in 14:await physics_frame
  await sit_and_rise(seat)
 # Both pedestrian routes from the landing circle, then local services.
 await place(Vector3(-30.,0.,52.))
 for p in [Vector2(-30.,57.),Vector2(-30.,63.),Vector2(-30.,72.),Vector2(-30.,76.6),Vector2(-26.23,77.8)]:
  if not await stroll(p,"Boat approach"):break
 check(h.at_quay() and h._station()=="island_depot","Reach the flower counter")
 await place(Vector3(-26.,0.,43.))
 var road:Array=ship.settlement_catalog.orchard.road
 for point:Array in road:
  if not await stroll(Vector2(point[0],point[2]),"Village lane"):break
 # Jog each marked garden path without jumping, climbing props or flight.
 # The survey vehicle and produce are never prerequisites.
 for i in Map.WALKS.size():
  var path:Array=Map.WALKS[i]
  var start:Vector2=path[0]
  var y:float=ship.coast.shore_height(start,94.,0.,"ridge")
  if not check(is_finite(y),"Walk %d starts on dry land"%i):continue
  await place(Vector3(start.x,y+.16,start.y))
  for next in path.slice(1):
   if not await stroll(next,"Walk %d"%i):break
 release()
 print(("PASS" if not errors else "FAIL"),": ",seats.size()," seats, ",approaches," walking legs, ",stride_count," input frames, ",errors," faults")
 h._finish_exit(0 if not errors else 1)
