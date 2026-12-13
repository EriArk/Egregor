# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bridge line art on a 24-unit grid. No installed symbol font or texture atlas required.
## Paths are open unless the last point repeats the first point.
const STROKES := {
 "exit":[[12,3,4,3,4,21,12,21],[9,12,22,12],[16,6,22,12,16,18]],
 "plus":[[4,12,20,12],[12,4,12,20]],
 "minus":[[4,12,20,12]],
 "back":[[11,5,4,12,11,19],[4,12,21,12]],
 "next":[[13,5,20,12,13,19],[3,12,20,12]],
 "pin":[[5,10,6,14,12,22,18,14,19,10]],
 "course":[[6,18,6,14,8,12,16,12,18,10,18,6]],
 "auto":[[12,3,19,20,12,16,5,20,12,3]],
 "manual":[[3,10,9,12,12,15,15,12,21,10],[12,15,12,21]],
 "clear":[[5,5,19,19],[19,5,5,19]],
 "charge":[[14,2,4,14,11,14,10,22,20,9,13,9,14,2]],
 "scan":[[3,9,3,4,8,4],[16,4,21,4,21,9],[3,15,3,20,8,20],[16,20,21,20,21,15],[6,12,18,12]],
 "chart":[[2,6,9,3,15,6,22,3,22,18,15,21,9,18,2,21,2,6],[9,3,9,18],[15,6,15,21]],
 "list":[[8,5,21,5],[8,12,21,12],[8,19,21,19],[2,5,5,5],[2,12,5,12],[2,19,5,19]],
 "pad":[[12,2,12,15],[6,9,12,15,18,9],[3,15,3,20,21,20,21,15]],
 "launch":[[12,16,12,3],[6,9,12,3,18,9],[3,20,21,20]],
 "ship":[[2,17,12,3,22,17,13,14,12,20,11,14,2,17]],
 "island":[[2,17,9,5,14,13,17,9,22,17,2,17],[6,20,18,20]],
 "station":[[4,12,4,7,12,2,20,7,20,12,20,17,12,22,4,17,4,12],[1,12,8,12],[16,12,23,12]],
 "sos":[[2,20,12,3,22,20,2,20],[12,9,12,14],[12,16,12,18]],
 "radio":[[12,11,12,21],[8,21,16,21]],
 "radar":[[12,12,20,4]],
 "cargo":[[3,7,12,2,21,7,21,17,12,22,3,17,3,7,12,12,21,7],[12,12,12,22],[7,5,16,10,16,14]],
 "shield":[[4,6,12,3,20,6,20,12,18,17,12,22,6,17,4,12,4,6]],
 "boost":[[4,12,12,5,20,12],[4,19,12,12,20,19]],
 "cruise":[[3,5,10,12,3,19],[12,5,19,12,12,19]],
 "jump":[[2,7,7,7],[1,12,9,12],[2,17,7,17],[10,4,18,12,10,20],[21,3,21,21]],
 "extend":[[8,6,2,12,8,18],[16,6,22,12,16,18],[6,12,18,12]],
 "modules":[[3,3,10,3,10,10,3,10,3,3],[14,3,21,3,21,10,14,10,14,3],[3,14,10,14,10,21,3,21,3,14],[14,14,21,14,21,21,14,21,14,14]],
 "focus":[[12,1,12,8],[12,16,12,23],[1,12,8,12],[16,12,23,12]],
 "fuel":[[5,21,5,3,15,3,15,21],[3,21,17,21],[5,10,15,10],[15,12,17,12,18,14,18,18,21,18,21,8,18,5]],
 "clock":[[12,6,12,12,16,15]],
 "life":[[5,19,10,13,16,9],[6,17,4,13,5,9,8,6,20,3,19,14,16,18,11,19,6,17]],
 "assigned":[[3,5,3,19,10,19],[9,12,13,16,22,6],[3,5,13,5]],
}
# Each arc is centre, radius and start/end in degrees.
const ARCS := {
 "pin":[[12,10,7,180,360],[12,10,2.5,0,360]],
 "course":[[6,19,2.5,0,360],[18,5,2.5,0,360]],
 "auto":[[12,12,10,164,251],[12,12,10,-71,16]],
 "manual":[[12,12,9,0,360]],
 "radar":[[12,12,9,0,360],[12,12,5,0,360]],
 "station":[[12,12,4,0,360]],
 "radio":[[12,10,2,0,360],[12,10,6,-48,48],[12,10,6,132,228],[12,10,10,-46,46],[12,10,10,134,226]],
 "focus":[[12,12,7.5,0,360]],
 "clock":[[12,12,9.5,0,360]],
}

# On unlabelled pads show the actual face cluster, never a D-pad direction.
const FACE_DIRECTIONS:={"↓":Vector2.DOWN,"→":Vector2.RIGHT,"←":Vector2.LEFT,"↑":Vector2.UP}
static func face(canvas:CanvasItem,symbol:String,centre:Vector2,radius:float,ink:Color) -> void:
 for key:String in FACE_DIRECTIONS:
  var selected:=key==symbol
  var at:Vector2=centre+FACE_DIRECTIONS[key]*radius*0.63
  if selected:canvas.draw_circle(at,radius*0.37,ink,true,-1,true)
  else:canvas.draw_circle(at,radius*0.26,Color(ink,0.72),false,maxf(1.2,radius*0.11),true)

static func contact(kind:String) -> String:
 match kind:
  "island","station":return kind
  "fauna":return "life"
  "hostile","capsule":return "sos"
  "salvage":return "cargo"
  "signal":return "radio"
 return "ship"

static func draw(canvas:CanvasItem,key:String,centre:Vector2,size:float,ink:Color) -> void:
 var unit:=size/24.0
 var origin:=centre-Vector2.ONE*size*.5
 var width:=maxf(1.4,unit*1.85)
 for path:Array in STROKES.get(key,[]):
  var points:=PackedVector2Array()
  for i in range(0,path.size(),2):points.append(origin+Vector2(path[i],path[i+1])*unit)
  canvas.draw_polyline(points,ink,width,true)
 for arc:Array in ARCS.get(key,[]):
  canvas.draw_arc(origin+Vector2(arc[0],arc[1])*unit,arc[2]*unit,deg_to_rad(arc[3]),deg_to_rad(arc[4]),24,ink,width,true)
