# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Passive feelers only. Never makes the companion a collision object or
## turns touching a wall into a player interaction. One ray is refreshed
## per tick, the four recent planes stay fixed in the physics world.
var probe:PhysicsRayQueryParameters3D
var around:Array[Plane]=[Plane(),Plane(),Plane(),Plane()]
var slot:=0
var frame:=Transform3D.IDENTITY
var nest:Node3D
var shield:=Plane()
var reach:=0.
var world:PhysicsDirectSpaceState3D

func bind(mask:int,pilot:RID,pad:Node3D=null):
 var skip:Array[RID]=[pilot]
 nest=pad
 # The coarse guard around the charging port is for the pilot. The arm
 # actually touches the inside of the open cradle.
 if nest:skip.append(nest.guard.get_rid())
 probe=PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,mask,skip)
 probe.collide_with_areas=false
 clear()

func clear():
 around.fill(Plane())
 shield=Plane()

func begin(rig:Node3D):
 slot=(slot+1)%4
 frame=rig.global_transform
 reach=frame.basis.x.length()
 world=rig.get_world_3d().direct_space_state
 shield=Plane()
 if nest and frame.origin.distance_squared_to(nest.global_position)<.344:
  var relative:=frame.affine_inverse()*nest.global_transform
  var normal:=relative.basis.z.normalized()
  var centre:=relative*Vector3(0.,.18,-.166)
  if absf(centre.x)<3.3 and absf(centre.y-1.65)<3.45:
   shield=Plane(normal,centre)

func barrier(index:int,root:Vector3,tip:Vector3,bend:Vector3,urgent:bool)->Plane:
 if index==slot or urgent:
  var path:=tip-root
  # Probe toward the elbow when it is the outermost part of the curve.
  var mid:=path*.5+bend
  if mid.length_squared()>path.length_squared():path=mid
  probe.from=frame*root
  probe.to=frame*(root+path+path.normalized()*.31)
  var hit:=world.intersect_ray(probe)
  around[index]=Plane() if hit.is_empty() else Plane(hit.normal,hit.position)
 var wall:=around[index]
 var buffer:=shield
 if buffer.normal!=Vector3.ZERO and buffer.distance_to(root)<.04:buffer=Plane()
 if wall.normal!=Vector3.ZERO:
  var projected:=Plane((frame.basis.transposed()*wall.normal).normalized(),-wall.distance_to(frame.origin)/reach)
  var initial:=projected.distance_to(root)
  if initial>.035 and initial<3. and (buffer.normal==Vector3.ZERO or projected.distance_to(tip)<buffer.distance_to(tip)):
   buffer=projected
 return buffer
