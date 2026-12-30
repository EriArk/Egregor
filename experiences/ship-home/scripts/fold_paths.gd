# SPDX-License-Identifier: GPL-3.0-or-later
extends "island_trail.gd"
## The spine is always traversable on its own. Stairwells fold two
## non-adjacent joints together. Thresholds only fire on interaction.
const L=preload("game_language.gd")
const PAD_HALF:=2.9
const MOUTH:=2.78
const SIGN:=["Sun","Moon"]
const HALL:=["Sun dial","Moon dial"]
const EXIT_TINT:=Color("72ffdb")

class Compass extends AStar3D:
 var jumps:Dictionary={}
 func _estimate_cost(_from:int,_to:int) -> float:
  # A fold invalidates the Euclidean lower bound.
  return 0.
 func _compute_cost(a:int,b:int) -> float:
  if jumps.get(a,-1)==b:return .25
  return get_point_position(a).distance_to(get_point_position(b))

var face:=0
var legs:Array[Dictionary]=[]
var wings:Array[Dictionary]=[]
var gates:Dictionary[int,int]={}
var shoulders:Dictionary[int,int]={}
var rooms:Dictionary[int,int]={}
var veils:Dictionary[int,int]={}
var crossings:Dictionary[Vector3,Vector3]={}
var pending:Array[Vector2i]=[]

func pair(a:int,b:int) -> void:
 gates[a]=b;gates[b]=a

func branch(n:int) -> void:
 var signum:=1. if n==0 else -1.
 var a:=1+n
 var b:=a+2+floori(sample("mouth/"+str(n))*(legs.size()-a-2))
 if n==0 and legs.size()>4:b=mini(b,legs.size()-2)
 var ends:Array[int]=[]
 for i:int in [a,b]:
  var id:=add_node(SIGN[n]+" gate",nodes[i].p+Vector3.RIGHT*signum*MOUTH,1.25,"gate"+str(n)+"-"+str(i))
  shoulders[id]=i;ends.append(id)
 var base:=Vector3(68.*signum,0.,-64.)
 var stride:=20.+4.*floori(sample("stride/"+str(n))*2.)
 var flights:=3+int(sample("flight/"+str(n))>.5)
 var rise:=5.+sample("rise/"+str(n))*1.1
 var crease:=1+floori(sample("seal/"+str(n))*(flights-1))
 var run:Array[int]=[]
 var corner:=Vector3(-signum,0.,1.)*stride*.5
 for i in flights+1:
  var p:=base+corner+Vector3.UP*rise*i
  var id:=add_node(SIGN[n]+" stairs",p,1.84,"flight"+str(n)+"-"+str(i))
  rooms[id]=n
  if i>0:pending.append(Vector2i(run.back(),id))
  run.append(id)
  corner=corner.rotated(Vector3.UP,-signum*PI*.5)
 var seal:=run[crease]
 var hall:=add_node(HALL[n],base+Vector3.FORWARD*98.,2.1,"dial"+str(n))
 rooms[hall]=n;veils[hall]=seal
 pair(ends[0],run.front());pair(ends[1],run.back());pair(seal,hall)
 wings.append({"a":a,"b":b,"ends":ends,"run":run,"base":base,"hall":hall,"seal":seal,"open":false,"sign":signum})
 places[nodes[seal].kind]=_stairs_note(a,b)

func _stairs_note(a:int,b:int) -> String:
 return L.t("The gates on axes %d and %d lead to the same stairs. Look for the engraving on the landing.","relic")%[a,b]

func wire() -> void:
 for mouth:int in shoulders:
  var joint:int=shoulders[mouth]
  link(joint,mouth,PackedVector3Array([nodes[joint].p,nodes[mouth].p]),"landing")
 for edge in pending:
  var a:Vector3=nodes[edge.x].p;var b:Vector3=nodes[edge.y].p
  var d:Vector3=Vector3(b.x-a.x,0.,b.z-a.z).normalized()
  var points:=PackedVector3Array([a])
  for j in 13:points.append((a+d*PAD_HALF).lerp(b-d*PAD_HALF,j/12.))
  points.append(b)
  link(edge.x,edge.y,points,"stairs")
 var compass:Compass=guide
 compass.jumps=gates
 for id:int in gates:
  var to:int=gates[id]
  if id<to:guide.connect_points(id,to)
  crossings[nodes[id].p]=nodes[to].p
 for id:int in veils:guide.set_point_disabled(id,true)

func reveal(n:int) -> void:
 var wing:=wings[n]
 wing.open=true
 guide.set_point_disabled(wing.hall,false)
 places[nodes[wing.hall].kind]=L.t("Scan the dial overhead. The same ring takes you back to the stairs.","relic")

func faces_at(id:int) -> Array:
 if rooms.has(id):return [0]
 var i:int=shoulders.get(id,id)
 var axes:=[]
 if i>0:axes.append(legs[i-1].face)
 if i<legs.size():axes.append(legs[i].face)
 return axes

func arrival(id:int) -> int:
 if not shoulders.has(id):return 0
 var joint:int=shoulders[id]
 return legs[joint-1 if id==wings[rooms[gates[id]]].ends[0] else joint].face

# Enumerate legal states (landing, gravity), not just undirected rooms.
# Only voluntary actions and real walk surfaces count. Neither the far exit,
# fall recovery nor emergency evacuation contributes to this proof.
func all_routes_safe() -> bool:
 # A scan may persist independently of the other wing.
 for flags in (1<<wings.size()):
  if not safe_layout(flags):return false
 return true

func locked(i:int,flags:int) -> bool:
 return veils.has(i) and (flags & (1<<rooms[i]))==0

func safe_layout(flags:int) -> bool:
 for wing in wings:
  for k in 2:
   var mouth:int=wing.ends[k]
   var landing:int=wing.run[0 if k==0 else -1]
   if gates.get(mouth,-1)!=landing or gates.get(landing,-1)!=mouth:return false
  if gates.get(wing.seal,-1)!=wing.hall or gates.get(wing.hall,-1)!=wing.seal:return false
 var incoming:Dictionary={}
 var forward:Dictionary={}
 for i in nodes.size():
  if locked(i,flags):continue
  for axis:int in faces_at(i):
   var state:=Vector2i(i,axis)
   incoming[state]=[];forward[state]=[]
 for span in spans:
  if locked(span.a,flags) or locked(span.b,flags):continue
  if span.kind=="stairs":
   var d:Vector3=span.points[-2]-span.points[1]
   if absf(d.y)>.45*Vector2(d.x,d.z).length():return false
  for axis:int in faces_at(span.a):
   if span.kind=="fold" and axis!=legs[span.a].face:continue
   var a:=Vector2i(span.a,axis);var b:=Vector2i(span.b,axis)
   if not forward.has(b):return false
   forward[a].append(b);forward[b].append(a)
 for state:Vector2i in forward:
  var i:=state.x
  if i>0 and i<legs.size():
   var axes:=faces_at(i)
   if axes[0]==axes[1]:return false
   forward[state].append(Vector2i(i,axes[1] if state.y==axes[0] else axes[0]))
  if gates.has(i):
   var to:int=gates[i]
   if gates.get(to,-1)!=i:return false
   if not locked(to,flags):
    var dest:=Vector2i(to,arrival(to))
    if not incoming.has(dest):return false
    forward[state].append(dest)
  for target in forward[state]:incoming[target].append(state)
 for edges:Dictionary in [incoming,forward]:
  var seen:={Vector2i.ZERO:true}
  var queue:=[Vector2i.ZERO]
  while not queue.is_empty():
   var current:Vector2i=queue.pop_back()
   for next in edges[current]:
    if seen.has(next):continue
    seen[next]=true;queue.append(next)
  if seen.size()!=edges.size():return false
 return true

func walk_distance(p:Vector3,path:PackedVector3Array) -> float:
 var total:=0.
 for point in path:
  if crossings.get(p)!=point:total+=p.distance_to(point)
  p=point
 return total

func update_guide(p:Vector3) -> void:
 next_step=Vector3.INF;remaining=0.
 if destination<0:return
 var path:=route(p,destination)
 if path.is_empty():return
 if p.distance_to(path[-1])<1.6:destination=-1;return
 remaining=walk_distance(p,path)
 var previous:=p
 for point in path:
  # If the next bridge is on the wall, guide to the switch first.
  if previous.x==0. and point.x==0. and previous.z!=point.z:
   for i in range(1,legs.size()):
    if previous==nodes[i].p and face!=legs[i if point.z<previous.z else i-1].face:
     next_step=previous;return
  if crossings.get(previous)==point:
   next_step=previous;return
  next_step=point
  if p.distance_to(point)>=5.:return
  previous=point
