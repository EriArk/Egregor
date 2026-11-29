# SPDX-License-Identifier: MIT
# Adapted from Kalcode's The Space Project. See licenses/The-Space-Project-MIT.txt.
extends RefCounted
## Signed utility considerations and bounded forward cost search, specialised for cargo.
static func utility(values:Array, weights:Array) -> float:
 var total:=0.0
 for i in values.size():
  total+=clampf(values[i],0,1)*float(weights[i])
 return total

static func itinerary(here:int, source:int, destination:int, loaded:bool, distance:Callable) -> Array:
 # Each state is a port and a manifest stage (waiting, on board, delivered).
 var initial:=Vector2i(here,1 if loaded else 0)
 var frontier:Array=[initial]
 var costs:Dictionary={initial:0.0}
 var previous:Dictionary={}
 while not frontier.is_empty():
  var best:=0
  for i in range(1,frontier.size()):
   if costs[frontier[i]]<costs[frontier[best]]:best=i
  var state:Vector2i=frontier.pop_at(best)
  if state.y==2:
   var plan:Array=[]
   while state!=initial:
    var edge:Array=previous[state]
    plan.push_front(edge[1]);state=edge[0]
   return plan
  var options:Array=[]
  for site:int in [source,destination]:
   if site!=state.x:
    options.append([Vector2i(site,state.y),["fly",site],maxf(1,distance.call(state.x,site))])
  if state.x==source and state.y==0:options.append([Vector2i(source,1),["collect",source],1.0])
  if state.x==destination and state.y==1:options.append([Vector2i(destination,2),["deliver",destination],1.0])
  for edge:Array in options:
   var next:Vector2i=edge[0]
   var cost:float=costs[state]+edge[2]
   if cost>=costs.get(next,INF):continue
   previous[next]=[state,edge[1]];costs[next]=cost
   if next not in frontier:frontier.append(next)
 return []
