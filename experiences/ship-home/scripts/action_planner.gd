# SPDX-License-Identifier: MIT
# Port of Kalcode's sim_core/src/ai/planner.rs (see licenses/Regional-simulation.md).
extends RefCounted
## Search over abstract world states. Only the domain executor changes the real world.
## x is a place ID; y is the set of facts currently true for the job.
const ANY := -1

class Operator:
 var origin:int
 var destination:int
 var requires:int
 var adds:int
 var removes:int
 var cost:float
 var action:Array

 func _init(at:int, to:int, needed:int, add:int, remove:int, weight:float, command:Array):
  origin=at
  destination=to
  requires=needed
  adds=add
  removes=remove
  cost=weight
  action=command

 func applies(state:Vector2i) -> bool:
  return (origin==ANY or state.x==origin) and (state.y & requires)==requires

 func effect(state:Vector2i) -> Vector2i:
  return Vector2i(state.x if destination==ANY else destination,(state.y & ~removes) | adds)

static func travel(at:int,to:int,cost:float,verb:String) -> Operator:
 return Operator.new(at,to,0,0,0,cost,[verb,to])

static func work(at:int,requires:int,adds:int,action:Array,removes:=0) -> Operator:
 return Operator.new(at,ANY,requires,adds,removes,1.0,action)

# Keep the cheapest at the back; earlier catalog entries win equal-cost ties.
static func later(a:Array,b:Array) -> bool:
 return a[0]>b[0] or (a[0]==b[0] and a[1]>b[1])

# A successful plan can have zero actions. An empty dictionary means unreachable.
# Limit distinct states instead of depth: a cheaper detour may have more steps.
static func plan(start:Vector2i,destination:int,required:int,operators:Array,state_limit:=512) -> Dictionary:
 var frontier:Array=[[0.0,0,start]]
 var costs:Dictionary={start:0.0}
 var parent:Dictionary={}
 var serial:=0
 while not frontier.is_empty():
  var entry:Array=frontier.pop_back()
  var state:Vector2i=entry[2]
  var cost:float=entry[0]
  if cost>costs[state]:continue
  if (destination==ANY or state.x==destination) and (state.y & required)==required:
   var actions:Array=[]
   var cursor:=state
   while cursor!=start:
    var edge:Array=parent[cursor]
    actions.append(edge[1])
    cursor=edge[0]
   actions.reverse()
   return {"actions":actions,"cost":cost,"state":state}
  for op:Operator in operators:
   if not op.applies(state) or not is_finite(op.cost) or op.cost<0:continue
   var after:=op.effect(state)
   var next_cost:=cost+op.cost
   if next_cost>=costs.get(after,INF):continue
   if not costs.has(after) and costs.size()>=state_limit:return {}
   costs[after]=next_cost
   parent[after]=[state,op.action]
   serial+=1
   var candidate:=[next_cost,serial,after]
   frontier.insert(frontier.bsearch_custom(candidate,later),candidate)
 return {}
