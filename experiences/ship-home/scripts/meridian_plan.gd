# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The surface court is west of the cavern's cut. One profile is shared by
## the guide, the brass inlay and the walkable ramp.
const KEY:="meridian-rift"
const AREA:=Rect2(-96.,19.,54.,51.)
const LAND:=Vector3(-53.,0.,46.)
const LO:=54.
const HI:=62.
const TOP:=2.4
const ENTRY:=Vector3(-63.,TOP,46.)
const HALL:=Vector3(-82.,TOP,46.)
const DESK:=Vector3(-81.3,TOP,46.)
const RECORDS:=Vector3(-68.,TOP,31.)
const FORUM:=Vector3(-68.,TOP,60.)
const ORBIT:=Vector3(-69.,TOP,46.)
const PIER:=Vector3(-49.,0.,61.)
const QUAY:=Vector3(-41.65,0.,52.45)
const MISSIONS:=[0,1,2]

static func foundation(p:Vector2,h:float) -> float:
 var distance:=p.distance_to(p.clamp(AREA.position,AREA.end))
 if p.x>=-36.:return h
 # Give the radial mesh room to blend beyond the retaining wall.
 var grade:=minf(.0,h)
 return lerpf(grade,h,smoothstep(5.8,21.,distance))

static func height(x:float) -> float:
 return TOP*clampf((-x-LO)/(HI-LO),0.,1.)

static func stops(g) -> void:
 g.title="Meridian Rift  ·  Council & caverns"
 g.places.merge({"council":"Take local assignments in the domed assembly hall.",
  "records":"Collect survey archives from the records desk.",
  "envoys":"Meet the three delegations and plot a course to a founding island.",
  "iris":"Pier 04  ·  Iris return service to Glass Atoll."})
 g.add_node("Council",DESK,0.,"council")
 g.add_node("Archives",RECORDS,0.,"records")
 g.add_node("Embassies",FORUM,0.,"envoys")
 g.add_node("Pier 04",PIER,0.,"iris")
 g.add_node("",LAND,0.,"civic_lower")
 g.add_node("",ENTRY,0.,"civic_upper")
 g.add_node("",Vector3(-72.925,TOP,46),0.,"civic_portico")

 g.add_node("",Vector3(-69.,TOP,41.54),0.,"civic_north")
 g.add_node("",Vector3(-69.,TOP,50.46),0.,"civic_south")

static func path(g,a:int,b:int,bends:Array=[]) -> void:
 var pts:=PackedVector3Array([g.nodes[a].p])
 var start:Vector3=pts[0]
 for end:Vector3 in bends+[g.nodes[b].p]:
  var steps:=ceili(start.distance_to(end)*1.5)
  for i in range(1,steps+1):
   var p:=start.lerp(end,float(i)/steps)
   p.y=height(p.x)
   pts.append(p)
  start=end
 g.link(a,b,pts,"promenade")

static func routes(g) -> void:
 var n:Dictionary=g.stops
 path(g,n.pad,n.civic_lower)
 path(g,n.west,n.civic_lower,[Vector3(-49.,0.,39.)])
 path(g,n.civic_lower,n.iris,[Vector3(PIER.x,0.,51.25)])
 path(g,n.civic_lower,n.civic_upper)
 for side:int in [-1,1]:
  var apex:int=n.civic_north if side<0 else n.civic_south
  var z:=46.+side*4.46
  path(g,n.civic_upper,apex,[Vector3(-65.,TOP,z)])
  path(g,apex,n.civic_portico,[Vector3(-72.48,TOP,z)])
  path(g,apex,n.records if side<0 else n.envoys)
 path(g,n.civic_portico,n.council)
