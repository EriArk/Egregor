# SPDX-License-Identifier: GPL-3.0-or-later
extends "island_trail.gd"
## Negative waypoints share the Crown chart with positive, host-issued bloom IDs.
const GATE:=Vector3(-40.75,0.,48.)
const HALL:=Vector3(-57.,4.68,48.)
const STORES:=Vector3(-54.,6.54,22.)
const WATCH:=Vector3(-76.,8.96,32.)
const RADIUS:=6.18
const CLEARING:=Rect2(-85.,13.,43.,44.)
const WatchWords=preload("res://scripts/game_language.gd")
const STOPS:={
 -2:["Hunters’ guild",HALL+Vector3(0,0,2.44),"Amber lamps lead up from the pad to Raven lodge. Pick up local contracts under the carved raven’s beak."],
 -3:["Watch tree",WATCH+Vector3(-2.44,0,0),"The lamps tally the moths brought down on the island. The Bloom finder marks the nearest closed bud, or the start of the Fen trail if there are none."],
 -4:["Supply roost",STORES+Vector3(0,0,-2.44),"Ask the quartermaster on the high bridge about provisions. She draws from the same stock as the wharf below."],
 -5:["Fen trail",Vector3(-27.,0.,8.),"Hunt moths beyond the harbour. The whole island shares one tally. A closed bud grows for every five moths brought down."]
}
const LANES:=[[HALL,STORES],[STORES,WATCH],[WATCH,HALL]]
const BRIDGE_WIDTH:=2.64
var guide_from:=Vector3.INF
var guide_code:=0
var guide_point:=Vector3.INF

static func watch_text(source:String) -> String:
 return WatchWords.t(source,"crown-watch")

static func reserved(point:Vector2) -> bool:
 return CLEARING.has_point(point) and (point.x>=-69. or point.y<43.)

static func end_at(a:Vector3,b:Vector3) -> Vector3:
 return a+(b-a).slide(Vector3.UP).normalized()*(RADIUS-.09)

static func span_points(a:Vector3,b:Vector3,ramp:=false) -> PackedVector3Array:
 var steps:=ceili(a.distance_to(b)/.62)
 var path:=PackedVector3Array()
 for i in steps+1:
  var t:=float(i)/steps
  var p:=a.lerp(b,t)
  # Finish on a flat board before reaching a deck's vertical lip.
  var rise:=clampf((i-(0. if ramp else 1.))/(steps-(1. if ramp else 2.)),0.,1.)
  p.y=lerpf(a.y,b.y,rise)
  if not ramp:p.y-=2.64*rise*(1.-rise)
  path.append(p)
 return path

func build(area:Node3D) -> void:
 frame=area;key="crown-isle"
 add_node("Pad",PAD,0.,"-1")
 for code in STOPS:add_node(STOPS[code][0],STOPS[code][1],0.,str(code))
 var gate:=add_node("",GATE,0.,"gate")
 var ramp:=add_node("",end_at(HALL,GATE),0.,"ramp")
 var hubs:={}
 for c:Vector3 in [HALL,STORES,WATCH]:
  hubs[c]=add_node("",c,0.,"hub"+str(hubs.size()))
 var edges:=[]
 for lane in LANES:
  var a:Vector3=lane[0];var b:Vector3=lane[1]
  var i:=add_node("",end_at(a,b),0.,"end"+str(nodes.size()))
  var j:=add_node("",end_at(b,a),0.,"end"+str(nodes.size()))
  edges.append([hubs[a],i,j,hubs[b]])
 walk(stops["-1"],stops["-5"])
 walk(stops["-1"],gate)
 walk(gate,ramp,"ramp")
 walk(ramp,hubs[HALL])
 walk(hubs[HALL],stops["-2"])
 walk(hubs[WATCH],stops["-3"])
 walk(hubs[STORES],stops["-4"])
 for edge in edges:
  walk(edge[0],edge[1]);walk(edge[1],edge[2],"bridge");walk(edge[2],edge[3])

func walk(a:int,b:int,kind:="deck") -> void:
 link(a,b,span_points(nodes[a].p,nodes[b].p,kind!="bridge"),kind)

func guide_to(p:Vector3,code:int) -> Vector3:
 var goal:Vector3=PAD if code==-1 else STOPS[code][1]
 if code==-5 and p.x>GATE.x and p.z<32.:return goal
 # Someone walking under a span must be directed back to the approach.
 if p.y<2. and (p.z<46. or p.z>50. or p.x<GATE.x-4.5):
  return PAD if code in [-1,-5] else GATE
 if code==guide_code and guide_from.distance_squared_to(p)<.25:return guide_point
 guide_code=code;guide_from=p;guide_point=goal
 for step in route(p,stops[str(code)]):
  if step.distance_to(p)>4.1:
   guide_point=step;break
 return guide_point
