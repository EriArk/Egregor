# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The origin is the clear holding point. Keep fixtures mounted by EVA and
## plume sockets independent of the replaceable geometry.
const G=preload("../drift_generator.gd")
const Hull=preload("bulkheads.gd")
const Airframe=preload("airframe.gd")
const SHELL=AABB(Vector3(-22,-9,-70),Vector3(44,29,46))
var plan:Dictionary=layout()
var lamps:Dictionary={}
var art
var model:Hull
var stage:=0
var broken:=false

static func layout() -> Dictionary:
 var rooms:={
  Vector3i.ZERO:"Airlock",Vector3i(0,0,-1):"Shaft",Vector3i(0,0,-2):"Engine room",
  Vector3i.UP:"Bridge",Vector3i(0,1,-1):"Shaft",Vector3i(0,1,-2):"Recorder",
  Vector3i(-1,0,-1):"Switchboard",Vector3i(1,0,-1):"Battery",Vector3i(1,1,-2):"Medbay"}
 var route:={Vector3i.ZERO:Vector3i.ZERO}
 var queue:=[Vector3i.ZERO]
 for cell:Vector3i in queue:
  for d:Vector3i in G.DIRECTIONS:
   if G.linked(rooms,cell,d) and not route.has(cell+d):
    route[cell+d]=cell;queue.append(cell+d)
 return {"key":"siskin","decks":2,"rooms":rooms,"route":route,"nodes":[],"rocks":[],"tint":Hull.HONEY}

func room_name(cell:Vector3i) -> String:
 return Hull.Lang.t(plan.rooms.get(cell,""),"siskin-hull")

func setup(painter) -> void:
 art=painter
 if has_node("ExhaustPort"):return
 for side:int in [-1,1]:
  var socket:=Marker3D.new()
  socket.name="ExhaustPort" if side<0 else "ExhaustStarboard"
  socket.position=Airframe.nozzle(side)+Vector3.FORWARD*.69
  socket.rotation.y=PI
  socket.scale=Vector3(4.,4.,1.75)
  add_child(socket)

func make_hull() -> Hull:
 return Hull.new()

func track(distance:float,damaged:bool,step:int) -> void:
 var level:=2 if distance<(500. if stage==2 else 420.) else (1 if distance<(3600. if stage>0 else 3200.) else 0)
 if level!=stage or damaged!=broken:
  if model:
   if model.solid:model.solid.collision_layer=0
   remove_child(model);model.queue_free();model=null
  stage=level;broken=damaged
  if stage==0:return
  model=make_hull()
  model.art=art;model.plan=plan;model.stage=level
  add_child(model)
  if damaged and level==2:
   model.solid=StaticBody3D.new()
   model.solid.collision_layer=Hull.MASK;model.solid.collision_mask=0
   model.add_child(model.solid)
  Airframe.new().build(model,damaged)
  if level==2:model.decks(damaged)
  model.finish()
 if model and stage==2:model.power(not damaged or step>=3)
