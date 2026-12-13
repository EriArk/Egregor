# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Root archipelago v1. Local metres in the parent island frame. Shape,
## connectivity and named stops are shared by physics, chart and walking guide.
const Seed=preload("res://scripts/region_generator.gd")
const REV:=1
const PAD:=Vector3(-30.,0.,48.)
const PORTS:={"twin-spurs":1,"reedwater-delta":1,"raincatch-basin":1}
const VAULT:="Echo grotto"
const SUMMIT:="Heart tree"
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

static func enabled(place:String,form:String,frontier:bool) -> bool:
 return PORTS.get(place,0)==REV or (frontier and form=="delta")

func sample(stream:String) -> float:return Seed.sample(seed_key+"/"+stream)

func add_node(title:String,p:Vector3,radius:float,kind:String) -> int:
 var n:=nodes.size()
 stops[kind]=n
 nodes.append({"name":title,"p":p.snapped(Vector3.ONE*.01),"r":radius,"kind":kind})
 guide.add_point(n,nodes[n].p)
 return n

func connect_nodes(i:int,j:int,kind:String) -> void:
 var start:Vector3=nodes[i].p
 var end:Vector3=nodes[j].p
 var d:=end-start;d.y=0
 var across:=d.normalized().cross(Vector3.UP)
 var run:=d.length()
 var bend:=0. if kind=="path" or kind=="trunk" else (sample("spans/%d-%d"%[i,j])-.5)*6.
 # Reach full height before touching the highest shelf, even when the
 # outside path descends towards the summit from a taller satellite.
 var lo:float=nodes[i].r*(1.10 if start.y>end.y else .82)
 var hi:float=run-nodes[j].r*(1.10 if end.y>start.y else .82)
 var steps:=ceili(run/1.65)
 var points:=PackedVector3Array()
 var last:=i
 for k in steps+1:
  var t:=float(k)/steps
  var w:=clampf((t*run-lo)/(hi-lo),0.,1.)
  # Keep the ends horizontal over both lips. A mostly linear ramp limits grade.
  var eased:=w-.27*sin(TAU*w)/TAU
  var p:=start+d*t+across*(bend*sin(w*PI))
  p.y=lerpf(start.y,end.y,eased)
  points.append(p)
  if k==0:continue
  var idx:=j
  if k<steps:
   idx=guide.get_available_point_id()
   guide.add_point(idx,p)
  guide.connect_points(last,idx)
  last=idx
 spans.append({"a":i,"b":j,"points":points,"kind":kind,"side":across})

func build(place:String,coast,terrain:Array) -> void:
 key=place;seed_key=place+"/root-archipelago/v"+str(REV)
 var apron:=add_node("Landing pad",PAD,0.,"pad")
 # Use the unbuilt side of the existing harbour. Keep the approach and depot clear.
 var start:=Vector3(-39,.04,59.)
 var shore:=start.z
 for z in range(int(start.z),ceili(terrain[0]*1.41)):
  if is_finite(coast.shore_height(Vector2(start.x,z),terrain[0],terrain[1],terrain[2])):shore=z
 var scale:=clampf(terrain[0]/125.,.86,1.18)
 var fork:=Vector3(start.x,0.,maxf(shore+22.*scale,113.))
 fork.y=minf(24.,(fork.z-start.z-12.)*.31)
 var spacing:float=(53.+sample("width")*8.)*scale
 var height:float=spacing*(.212+.046*sample("rise"))
 var west:=Vector3.LEFT*spacing
 var bend:float=(sample("turn")-.5)*.33
 var reach:=west+Vector3.BACK*spacing*bend
 var middle:=fork+reach+Vector3.UP*height
 var landing:=fork+reach*2.+Vector3.UP*height*2.
 var bypass:=fork+west*(.85+sample("branch")*.3)+Vector3.BACK*spacing*(1.02+sample("lagoon")*.24)+Vector3.UP*height*(.68+.47*sample("depth"))
 var origin:=add_node("Root trail",start,0.,"entry")
 # The wider the reservoir, the more room for the outer spur. Keep the
 # central passage short and let the open route turn around new outcrops.
 if terrain[0]>115.:
  var lookout:=fork+Vector3(.26*spacing,height*.41,.84*spacing)
  add_node("Wind perch",lookout,10.4*scale,"perch")
 if terrain[0]>167.:
  var high:=Vector3(landing.x-.34*spacing,landing.y+height*.39,bypass.z)
  add_node("High grove",high,11.7*scale,"grove")
 if fork.z-start.z>96.:
  add_node("Hanging garden",start.lerp(fork,.5),10.,"garden")
 var junction:=add_node("Forked bough",fork,14.*scale,"fork")
 var cave:=add_node(VAULT,middle,15.5*scale,"cave")
 var tree:=add_node(SUMMIT,landing,16.*scale,"heart")
 var spring:=add_node("Sky well",bypass,13.5*scale,"spring")
 # Allocate all permanent stop IDs before adding intermediate path samples.
 connect_nodes(apron,origin,"path")
 if stops.has("garden"):
  connect_nodes(origin,stops.garden,"trunk");connect_nodes(stops.garden,junction,"trunk")
 else:connect_nodes(origin,junction,"trunk")
 connect_nodes(junction,cave,"root");connect_nodes(cave,tree,"root")
 var outer:Array[int]=[junction]
 if stops.has("perch"):outer.append(stops.perch)
 outer.append(spring)
 if stops.has("grove"):outer.append(stops.grove)
 outer.append(tree)
 for i in outer.size()-1:connect_nodes(outer[i],outer[i+1],"root")

func route(p:Vector3,stop:int) -> PackedVector3Array:
 if stop<0 or stop>=nodes.size():return PackedVector3Array()
 return guide.get_point_path(guide.get_closest_point(p),stop)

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
