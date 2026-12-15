# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Every walking route, resident and bridge samples the same two raised spans.
const Meridian=preload("res://scripts/meridian_plan.gd")
const KEY:="glass-atoll"
const AREA:=Rect2(-84,18,45,37)
const MID:=-63.
const HALF:=4.5
const BRIDGES:=[23.5,41.5]
const RUN:=5.5
const ARCH:=1.28
const SEGMENTS:=16
const EAST:=-56.5
const WEST:=-69.5
const SALE:=Vector3(-53.32,.79,33.)
const BAKERY:=Vector3(-54.32,0,33.)
const CAFE:=Vector3(-71.46,0,33.)
const PLAZA:=Vector3(MID,0,47.5)

static func foundation(p:Vector2,h:float) -> float:
 # Never displace the landing ring or the original viaduct to the south.
 if p.x>=-39. or p.y>=54.:return h
 var mouth:=smoothstep(12.,20.,p.y)*(1.-smoothstep(43.,51.,p.y))
 var canal:=(1.-smoothstep(6.6,11.3,absf(p.x-MID)))*mouth
 var mask:=1.-smoothstep(.0,3.7,p.distance_to(p.clamp(AREA.position,AREA.end)))
 var deck:=lerpf(h,minf(h,-.04),mask)
 return lerpf(deck,-3.25,canal)

static func high(x:float) -> float:
 return ARCH*maxf(0.,1.-pow((x-MID)/RUN,2))

static func foot(x:float,z:float) -> Vector3:
 for center:float in BRIDGES:
  if absf(z-center)<=1.72:return Vector3(x,high(x),z)
 return Vector3(x,0,z)

static func stops(g) -> void:
 g.places.merge({"iris":"Pier 04  ·  Iris return service to Meridian Rift.","bakery":"Collect available bakery freight at the striped counter.",
  "cafe":"Rest at the canal cafe on the west bank.","tide_clock":"Meet the neighbours below the tide clock.",
  "lookout":"Cross the high bridge above the lagoon."})
 g.waters.append(PackedVector3Array([foot(MID-HALF,19.),foot(MID+HALF,19.),
  foot(MID+HALF,44.),foot(MID-HALF,44.)]))
 g.add_node("",foot(Meridian.QUAY.x,47.5),0.,"quay_turn_iris")
 g.add_node("Pier 04",Meridian.QUAY,0.,"iris")
 g.add_node("Bakery",BAKERY,0.,"bakery")
 g.add_node("Cafe",CAFE,0.,"cafe")
 g.add_node("Clock square",PLAZA,0.,"tide_clock")
 g.add_node("Lagoon",foot(MID,BRIDGES[0]),0.,"lookout")
 for i in 2:g.add_node("",foot(EAST if not i else WEST,BRIDGES[1]),0.,"quay_turn_"+str(i))

static func lane(g,a:int,b:int,points:Array) -> void:
 var path:=PackedVector3Array([g.nodes[a].p])
 var prev:Vector3=path[0]
 for end:Vector3 in points+[g.nodes[b].p]:
  var count:=ceili(prev.distance_to(end)*1.6)
  for i in range(1,count+1):
   var p:=prev.lerp(end,float(i)/count)
   path.append(foot(p.x,p.z))
  prev=end
 g.link(a,b,path,"canal")

static func routes(g) -> void:
 var n:Dictionary=g.stops
 lane(g,n.pad,n.quay_turn_iris,[])
 lane(g,n.quay_turn_iris,n.iris,[])
 lane(g,n.quay_turn_iris,n.quay_turn_0,[foot(EAST,47.5)])
 lane(g,n.quay_turn_0,n.quay_turn_1,[])
 for i in 2:
  var turn:int=n.quay_turn_1 if i else n.quay_turn_0
  var stop:int=n.cafe if i else n.bakery
  var x:=WEST if i else EAST
  lane(g,turn,n.tide_clock,[foot(x,47.5)])
  lane(g,turn,stop,[foot(x,33.)])
  lane(g,stop,n.lookout,[foot(x,33.),foot(x,BRIDGES[0])])
