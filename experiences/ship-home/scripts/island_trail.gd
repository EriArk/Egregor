# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One graph for terrain, map and visor. Coordinates are local to a landing site.
const Seed=preload("res://scripts/region_generator.gd")
const CourseSite=preload("res://scripts/nearshore/site.gd")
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
var _course_path
var frame:Node3D:
 set(value):
  if value!=frame:clear_course()
  frame=value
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
 if guiding_course():
  _advance_course(p)
  return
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
 # A manual request for the same building still starts a manual route.
 clear_course()
 destination=-1 if stop==destination else stop
 update_guide(at)

# The owner supplies today's actionable side and availability in island space.
# Never queue a suggestion behind a pin or change the shared graph/map route.
func guide_course(stop:String,target:Vector3,landmark:Vector3,local_feet:Vector3,available:bool) -> bool:
 if destination>=0 and not guiding_course():return false
 if available or key!=CourseSite.KEY or not stops.has(stop) or not local_feet.is_finite() \
    or not target.is_finite() or not landmark.is_finite():
  clear_course()
  return false
 if _course_path==null:
  _course_path=load("res://scripts/nearshore/approach.gd").new()
 _course_path.aim(self,stop,target,landmark,local_feet)
 destination=stops[stop]
 _advance_course(local_feet)
 return guiding_course()

func guiding_course() -> bool:
 return _course_path!=null and destination>=0 and destination==_course_path.index

func clear_course() -> void:
 if guiding_course():
  destination=-1
  next_step=Vector3.INF
  remaining=0.
 _course_path=null

# Walking points only. The visor can turn towards a raised object while
# the last ground point remains on the visitor's side of the counter.
func course_path() -> PackedVector3Array:
 if not guiding_course():return PackedVector3Array()
 return _course_path.ahead()

func _advance_course(feet:Vector3) -> void:
 if not feet.is_finite():
  clear_course()
  return
 next_step=_course_path.advance(self,feet)
 remaining=_course_path.remaining
 if not next_step.is_finite():destination=-1

func walk_distance(p:Vector3,path:PackedVector3Array) -> float:
 var total:=0.
 for point in path:
  total+=p.distance_to(point)
  p=point
 return total
