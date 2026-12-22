# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The slide, swivel and hinges share the same transforms for motion and clearance.
## All dimensions are relative to the fixed helm, including the seat's rest offset.
const AXLE:=Vector3(0,0,.38)
const HIP:=Vector3(0,.615,0)
const TRAVEL:=.40
const TURN:=1.19
var rail:Node3D
var pivot:Node3D
var shell:Node3D
var handle:Marker3D
var hinges:Dictionary[int,Node3D]={}
var bodies:Array[RID]=[]
var pods:Array[RID]=[]
var volumes:Array[Dictionary]=[]

func mount(frame:Node3D)->void:
 rail=Node3D.new();rail.name="HelmCarriage";frame.add_child(rail)
 pivot=Node3D.new();rail.add_child(pivot);pivot.position=AXLE
 shell=Node3D.new();pivot.add_child(shell);shell.position=-AXLE
 handle=Marker3D.new()

func arm(side:int)->Node3D:
 var hinge:=Node3D.new();pivot.add_child(hinge)
 hinge.position=Vector3(side*.32,.42,.57)-AXLE
 hinges[side]=hinge
 var rest:=Node3D.new();hinge.add_child(rest);rest.position=-AXLE-hinge.position
 return rest

func cache_bounds()->void:
 for body:StaticBody3D in pivot.find_children("*","StaticBody3D",true,false):
  bodies.append(body.get_rid())
  var side:=0
  for key in hinges:
   if hinges[key].is_ancestor_of(body):side=key
  var part:=pivot if side==0 else hinges[side]
  var collider:=body.get_child(0) as CollisionShape3D
  volumes.append({"side":side,"shape":collider.shape,"offset":part.global_transform.affine_inverse()*collider.global_transform})

func slide(t:float)->Vector3:
 return Vector3.BACK*TRAVEL*smoothstep(.16,.43,t)*(1.-smoothstep(.81,.96,t))

func swing(side:int,t:float)->Transform3D:
 var angle:float=-side*TURN*smoothstep(.28,.52,t)*(1.-smoothstep(.68,.89,t))
 # Brief compression under load, followed by a damped return to ride height.
 var spring:=.019*smoothstep(.59,.65,t)*(1.-smoothstep(.65,.74,t))
 return Transform3D(Basis(Vector3.UP,angle),AXLE-Vector3.UP*spring)

func lift(t:float)->float:
 return 1.37*smoothstep(.26,.44,t)*(1.-smoothstep(.68,.81,t))

func move(side:int,t:float)->void:
 rail.position=slide(t)
 pivot.transform=swing(side,t)
 for key in hinges:hinges[key].rotation.x=lift(t) if key==side else 0.

func clearance(space:PhysicsDirectSpaceState3D,query:PhysicsShapeQueryParameters3D,side:int)->bool:
 # Sample the same shapes as in the live scene, including the raised armrest.
 # Outgoing and returning sweeps differ because the stops overlap the swivel.
 var frame:=rail.get_parent_node_3d().global_transform
 # The two fixed console boxes meet the seat in its working position.
 # Keep them solid for walking and only omit them from the mechanism sweep.
 query.exclude=query.exclude+pods
 for i in range(3,20):
  var t:=float(i)/20.
  var base:=frame*swing(side,t).translated(slide(t))
  for part in volumes:
   var joint:=base
   if part.side!=0:
    joint=joint.translated_local(hinges[part.side].position)
    if part.side==side:joint=joint.rotated_local(Vector3.RIGHT,lift(t))
   query.shape=part.shape
   query.transform=joint*part.offset
   if not space.intersect_shape(query,1).is_empty():return false
 return true
