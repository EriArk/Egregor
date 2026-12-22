# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local coordinates on the west spur. The land mesh, occupants, walking
## paths and guide all sample the same surface, including the swales.
const KEY:="ember-isle"
const AREA:=Rect2(-73,17,35,33)
const LANE:=-55.
const GATE:=Vector3(-55,0,46)
const TOP:=2.4
const COUNTER:=Vector3(-55,TOP+.788,26.98)
const BELL_Z:=36.8
const FENCE:=3.25
const PEN_TOP:=28.
const PEN_END:=43.
const HERD:=[ "cinderhorn","rillwool" ]
const CALL:=[ "call_dairy","call_fleece" ]

static func grade(x:float,z:float) -> float:
 var side:=absf(x-LANE)
 var h:=clampf((43.-z)*.16,0.,TOP)
 var pasture:=smoothstep(FENCE,11.,side)*smoothstep(27.,32.,z)*(1.-smoothstep(39.,44.,z))
 return h+pasture*(.49+.33*sin(x*.76)*sin(z*.58)+.15*cos(z*1.4+x*.43))

static func foot(x:float,z:float) -> Vector3:return Vector3(x,grade(x,z),z)

static func bell(index:int) -> Vector3:
 return foot(LANE+(-1. if index else 1.)*(FENCE-.14),BELL_Z)+Vector3.UP*1.11

static func foundation(at:Vector2,h:float) -> float:
 var edge:=at.distance_to(at.clamp(AREA.position,AREA.end))
 # Keep the original grade under the paved approach to the old viaduct.
 var shoulder:=1.-smoothstep(42.,49.,at.y)
 var cover:=lerpf(.03,.283,shoulder)
 return lerpf(h,grade(at.x,at.y)-cover,(1.-smoothstep(2.6,11.,edge))*(1.-smoothstep(49.,52.,at.y)))

static func stops(plan) -> void:
 plan.places.merge({"pasture":"Ring either feeding bell to bring the herd close for a scan.",
  "creamery":"Check milk and wool shipments at the hilltop dairy."})
 plan.add_node("Pastures",foot(LANE,BELL_Z),0.,"pasture")
 plan.add_node("Dairy",foot(LANE,27.98),0.,"creamery")

static func routes(plan) -> void:
 var n:Dictionary=plan.stops
 for pair in [[n.pad,n.pasture],[n.pasture,n.creamery]]:
  var start:Vector3=plan.nodes[pair[0]].p
  var pts:=PackedVector3Array([start])
  var via:Array=[plan.nodes[pair[1]].p]
  if pair[0]==n.pad:via.push_front(GATE)
  for end:Vector3 in via:
   var count:=ceili(start.distance_to(end))
   for i in range(1,count+1):
    var p:=start.lerp(end,i/float(count))
    pts.append(foot(p.x,p.z))
   start=end
  plan.link(pair[0],pair[1],pts,"pasture")
