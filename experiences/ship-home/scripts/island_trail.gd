# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One graph for terrain, map and visor. Coordinates are local to a landing site.
const Seed=preload("res://scripts/region_generator.gd")
const PAD:=Vector3(-30.,0.,48.)
var key:String
var seed_key:String
var nodes:Array[Dictionary]=[]
var spans:Array[Dictionary]=[]
var stops:Dictionary[String,int]={}
var guide:=AStar3D.new()
var destination:=-1
var next_step:=Vector3.INF
var remaining:=0.
var frame:Node3D
var title:String
var places:Dictionary={}
var waters:Array[PackedVector3Array]=[]
var cut:=Rect2()

func below_shore(_at:Vector3) -> bool:return false

func project(p:Vector3) -> Vector2:
 var d:=p-PAD
 return Vector2(d.z-d.x,-.78*(d.z+d.x)-d.y*.39)

func sample(stream:String) -> float:return Seed.sample(seed_key+"/"+stream)

func add_node(title:String,p:Vector3,radius:float,kind:String) -> int:
 var n:=nodes.size()
 stops[kind]=n
 nodes.append({"name":title,"p":p.snapped(Vector3.ONE*.01),"r":radius,"kind":kind})
 guide.add_point(n,nodes[n].p)
 return n

func link(i:int,j:int,points:PackedVector3Array,kind:String,side:=Vector3.ZERO) -> void:
 var last:=i
 for k in range(1,points.size()):
  var idx:=j
  if k<points.size()-1:
   idx=guide.get_available_point_id()
   guide.add_point(idx,points[k])
  guide.connect_points(last,idx)
  last=idx
 spans.append({"a":i,"b":j,"points":points,"kind":kind,"side":side})

func nearest(p:Vector3) -> int:return guide.get_closest_point(p)

func route(p:Vector3,stop:int) -> PackedVector3Array:
 if stop<0 or stop>=nodes.size():return PackedVector3Array()
 return guide.get_point_path(nearest(p),stop)

func update_guide(p:Vector3) -> void:
 var path:=route(p,destination)
 next_step=Vector3.INF;remaining=0.
 if path.is_empty():return
 var previous:=p
 for at in path:
  remaining+=previous.distance_to(at)
  if remaining>=7. and not next_step.is_finite():next_step=at
  previous=at
 if not next_step.is_finite():next_step=path[-1]
 if p.distance_to(path[-1])<2.35:destination=-1;next_step=Vector3.INF

func track(stop:int,at:Vector3) -> void:
 destination=-1 if stop==destination else stop
 update_guide(at)

func walk_distance(p:Vector3,path:PackedVector3Array) -> float:
 var total:=0.
 for point in path:
  total+=p.distance_to(point)
  p=point
 return total
