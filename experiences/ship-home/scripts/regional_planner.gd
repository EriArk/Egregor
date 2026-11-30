# SPDX-License-Identifier: MIT
# Adapted from Kalcode's The Space Project. See licenses/The-Space-Project-MIT.txt.
extends RefCounted
const Search:=preload("res://scripts/action_planner.gd")
static func utility(values:Array, weights:Array) -> float:
 var total:=0.0
 for i in values.size():
  total+=clampf(values[i],0,1)*float(weights[i])
 return total

static func itinerary(here:int, source:int, destination:int, loaded:bool, distance:Callable) -> Array:
 # Each state is a port and a manifest stage (waiting, on board, delivered).
 const LOADED:=1
 const DELIVERED:=2
 var ops:Array=[]
 for at:int in [here,source,destination]:
  for to:int in [source,destination]:
   if to!=at:ops.append(Search.travel(at,to,maxf(1,distance.call(at,to)),"fly"))
 # A loaded vessel goes directly to unloading; loading the same lot twice has no effect.
 ops.append(Search.work(source,0,LOADED,["collect",source]))
 ops.append(Search.work(destination,LOADED,DELIVERED,["deliver",destination],LOADED))
 return Search.plan(Vector2i(here,LOADED if loaded else 0),destination,DELIVERED,ops).get("actions",[])
