# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The cut, its walking line and the ore haul road use the same bench levels.
## The mine has two independent ramp exits even with the cage at the wrong end.
const PARCEL:=Rect2(-92.,2.,48.,45.)
const PIT:=Vector3(-68,0,27)
const FIRST:=-.32
const LAST:=3.78
const STEPS:=60
const RISE:=3.6
const LOW:=-10.6
const SHAFT:=Vector3(-35,0,18)
const SKY:=Vector3(-83.12,0,41.72)
const VEIN:=Vector3(-70,LOW,26.74)
const DESK:=Vector3(-56.17,.89,34.57)
const FLOOR:=Rect2(-79.,25.8,46.,6.4)
const SPINE:=Rect2(-37.,16.,4.,16.2)
const WEST:=Rect2(-79.,12.,6.,14.)
const EAST:=Rect2(-62.,12.,6.,14.)
const NORTH:=Rect2(-73.,12.,11.,6.)
const DRIFTS:=[FLOOR,WEST,EAST,NORTH]
const TAG:="kiln-caldera"

static func angle(i:int) -> float:
 return lerpf(FIRST,LAST,float(i)/STEPS)

static func bench(row:int,r:float,i:int) -> Vector3:
 var a:=angle(i)
 var h:=RISE*clampf((i-2.)/18.,0.,row)
 return PIT+Vector3(r*cos(a),h,-r*sin(a))

static func below(p:Vector3) -> bool:
 if p.y<LOW-1.42:return false
 var u:=Vector2(p.x,p.z)
 if p.y<.41 and SPINE.grow(.06).has_point(u) and p.z<=20.05:return true
 if p.y>LOW+4.42:return false
 if SPINE.grow(.06).has_point(u):return true
 for rect:Rect2 in DRIFTS:
  if rect.grow(.06).has_point(u):return true
 return false

static func foundation(at:Vector2,h:float) -> float:
 var edge:=at.distance_to(at.clamp(PARCEL.position,PARCEL.end))
 return h*smoothstep(5.,18.,edge)

static func place_stops(g) -> void:
 g.title="Kiln Caldera"
 g.places.merge({"smelter":"Check the refinery's stock and dispatch metal cargo.",
  "rim":"Follow the rising benches or take the west hoist.",
  "cage":"Ride down to the magnetite drift. The two side ramps stay open.",
  "seam":"Mine magnetite in the lower haulage gallery."})
 g.add_node("Ore refinery",Vector3(-56.17,0,35.51),0.,"smelter")
 g.add_node("Quarry rim",bench(3,19.,STEPS),0.,"rim")
 g.add_node("Mine lift",Vector3(-35,0,21.13),0.,"cage")
 g.add_node("Magnetite face",VEIN+Vector3.BACK*1.12,0.,"seam")
 g.add_node("",Vector3(-35,LOW,23.),0.,"junction")
 g.add_node("",Vector3(-59,LOW,29.),0.,"loop")

static func road(g,a:int,b:int,via:Array) -> void:
 var points:=PackedVector3Array([g.nodes[a].p])
 var last:Vector3=points[0]
 for dest:Vector3 in via+[g.nodes[b].p]:
  var n:=maxi(1,ceili(last.distance_to(dest)))
  for i in range(1,n+1):points.append(last.lerp(dest,float(i)/n))
  last=dest
 g.link(a,b,points,"haul")

static func paths(g) -> void:
 var n:Dictionary=g.stops
 road(g,n.pad,n.cage,[Vector3(-35,0,37.7)])
 road(g,n.west,n.smelter,[Vector3(-44.,0,40.),Vector3(-53.,0.,40.),Vector3(-56.17,0,38.27)])
 var bend:Array=[Vector3(-56.17,0,38.27),Vector3(-59,0,34.7),Vector3(-59,0,32.5)]
 # Cross over to the next bench only where the two surfaces are flush.
 for row in range(1,4):
  var r:=7.+row*4.
  var first:=(row-1)*18+2
  var last:=row*18+2 if row<3 else STEPS
  for i in range(first,last+1):bend.append(bench(row,r,i))
 road(g,n.smelter,n.rim,bend.slice(0,-1))
 # Use a real, bidirectional foot route in the guide. A lift is optional.
 for side in [-1.,1.]:
  var gate:int=n.west if side<0 else n.east
  var line:Array=[]
  for i in range(-19,3):line.append(g.point(side*.6,i))
  line.append(g.point(0.,2.));line.append(g.point(0.,0.))
  road(g,gate,n.junction,line)
 road(g,n.junction,n.loop,[Vector3(-35,LOW,29.)])
 road(g,n.loop,n.seam,[Vector3(-70,LOW,29.)])
 road(g,n.loop,n.seam,[Vector3(-59,LOW,15.),Vector3(-76,LOW,15.),Vector3(-76,LOW,29.),Vector3(-70,LOW,29.)])
