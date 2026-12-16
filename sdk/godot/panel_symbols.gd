# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bridge line art on a 24-unit grid. No installed symbol font or texture atlas required.
## Paths are open unless the last point repeats the first point.
const STROKES := {
 "market":[[3,10,5,4,19,4,21,10],[4,12,4,21,20,21,20,12],[9,21,9,15,15,15,15,21],[9,4,8,10],[15,4,16,10]],
 "bag":[[5,8,19,8,21,21,3,21,5,8],[9,10,9,6,10,4,14,4,15,6,15,10]],
 "chat":[[4,4,20,4,22,6,22,15,20,17,12,17,6,21,6,17,4,17,2,15,2,6,4,4],[6,9,18,9],[6,13,13,13]],
 "wardrobe":[[8,3,10,6,14,6,16,3,22,6,20,12,17,11,17,21,7,21,7,11,4,12,2,6,8,3]],
 "user":[[4,21,4,19,6,15,10,14,14,14,18,15,20,19,20,21]],
 "tea":[[3,9,17,9,17,15,15,19,6,19,3,15,3,9],[17,10,21,10,22,13,20,15,17,15],[3,22,19,22],[8,6,7,4,8,2],[13,6,12,4,13,2]],
 "fish":[[2,12,6,8,10,7,14,8,17,11,22,7,21,12,22,17,17,13,14,16,10,17,6,16,2,12],[10,7,13,4,15,8],[8,9,9,12,8,15]],
 "ore":[[2,9,7,4,17,4,22,9,12,21,2,9,22,9],[12,21,8,9,12,4,16,9,12,21]],
 "paint":[[12,2,19,13,19,17,16,21,12,22,8,21,5,17,5,13,12,2],[9,15,10,17,12,18]],
 "cup":[[6,3,18,3,17,11,15,14,12,16,9,14,7,11,6,3],[6,6,2,6,3,10,7,12],[18,6,22,6,21,10,17,12],[12,16,12,20],[7,21,17,21]],
 "tune":[[3,7,8,7],[13,7,21,7],[3,17,12,17],[17,17,21,17]],
 "camera":[[2,7,7,7,9,4,15,4,17,7,22,7,22,20,2,20,2,7]],
 "play":[[7,4,20,12,7,20,7,4]],
 "pause":[[8,5,8,19],[16,5,16,19]],
 "controller":[[3,9,5,6,19,6,21,9,23,17,21,19,16,15,8,15,3,19,1,17,3,9],[5,11,10,11],[7.5,8.5,7.5,13.5],[16,12,16.5,12],[18,10,18.5,10]],
 "work":[[3,7,12,2,21,7,12,12,3,7],[3,12,12,17,21,12],[3,17,12,22,21,17]],
 "ticket":[[3,5,21,5,21,10,19,11,19,13,21,14,21,19,3,19,3,14,5,13,5,11,3,10,3,5],[15,6,15,9],[15,11,15,13],[15,15,15,18]],
 "refresh":[[4,3,4,9,10,9],[20,21,20,15,14,15]],
 "terminal":[[3,4,21,4,21,17,3,17,3,4],[12,17,12,21],[7,21,17,21],[7,8,10,10.5,7,13],[12,13,17,13]],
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
 "speaking":[[3,10,3,14],[7,6,7,18],[12,3,12,21],[17,8,17,16],[21,10,21,14]],
 "mic":[[9,6,10,4,12,3,14,4,15,6,15,12,14,14,12,15,10,14,9,12,9,6],[5,11,6,15,9,18,15,18,18,15,19,11],[12,18,12,22],[8,22,16,22]],
 "mic_off":[[9,6,10,4,12,3,14,4,15,6,15,12,14,14,12,15,10,14,9,12,9,6],[5,11,6,15,9,18,15,18,18,15,19,11],[12,18,12,22],[8,22,16,22],[3,3,21,21]],
 "radio":[[12,11,12,21],[8,21,16,21]],
 "search":[[15,15,21,21]],
 "radar":[[12,12,20,4]],
 "cargo":[[3,7,12,2,21,7,21,17,12,22,3,17,3,7,12,12,21,7],[12,12,12,22],[7,5,16,10,16,14]],
 "shield":[[4,6,12,3,20,6,20,12,18,17,12,22,6,17,4,12,4,6]],
 "boost":[[4,12,12,5,20,12],[4,19,12,12,20,19]],
 "cruise":[[3,5,10,12,3,19],[12,5,19,12,12,19]],
 "jump":[[2,7,7,7],[1,12,9,12],[2,17,7,17],[10,4,18,12,10,20],[21,3,21,21]],
 "extend":[[8,6,2,12,8,18],[16,6,22,12,16,18],[6,12,18,12]],
 "wand":[[3,21,13,11],[9,12,12,15],[17,3,13,4,11,8,12,11,16,13,20,12,21,9],[18,2,19,5,22,6,19,7,18,10,17,7,14,6,17,5,18,2]],
 "modules":[[3,3,10,3,10,10,3,10,3,3],[14,3,21,3,21,10,14,10,14,3],[3,14,10,14,10,21,3,21,3,14],[14,14,21,14,21,21,14,21,14,14]],
 "focus":[[12,1,12,8],[12,16,12,23],[1,12,8,12],[16,12,23,12]],
 "fuel":[[5,21,5,3,15,3,15,21],[3,21,17,21],[5,10,15,10],[15,12,17,12,18,14,18,18,21,18,21,8,18,5]],
 "clock":[[12,6,12,12,16,15]],
 "life":[[5,19,10,13,16,9],[6,17,4,13,5,9,8,6,20,3,19,14,16,18,11,19,6,17]],
 "assigned":[[3,5,3,19,10,19],[9,12,13,16,22,6],[3,5,13,5]],
}
# Each arc is centre, radius and start/end in degrees.
const ARCS := {
 "market":[[5.5,10,2.5,0,180],[12,10,4,0,180],[18.5,10,2.5,0,180]],
 "user":[[12,7,4,0,360]],
 "tune":[[10.5,7,2.5,0,360],[14.5,17,2.5,0,360]],
 "camera":[[12,13,4.5,0,360]],
 "refresh":[[12,12,8.6,200,355],[12,12,8.6,20,175]],
 "pin":[[12,10,7,180,360],[12,10,2.5,0,360]],
 "course":[[6,19,2.5,0,360],[18,5,2.5,0,360]],
 "auto":[[12,12,10,164,251],[12,12,10,-71,16]],
 "manual":[[12,12,9,0,360]],
 "search":[[10,10,7,0,360]],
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

## Face buttons for custom-drawn instruments and native Control badges alike.
static func pad_button(canvas:Control,symbol:String,at:Vector2,fill:Color,ink:Color) -> void:
 canvas.draw_circle(at,13,fill,true,-1,true)
 match symbol:
  "○":canvas.draw_arc(at,7,0,TAU,32,ink,2.3,true)
  "□":canvas.draw_rect(Rect2(at-Vector2(6,6),Vector2(12,12)),ink,false,2.3,true)
  "△":canvas.draw_polyline(PackedVector2Array([at+Vector2(0,-8),at+Vector2(8,6),at+Vector2(-8,6),at+Vector2(0,-8)]),ink,2.2,true)
  "×":
   canvas.draw_line(at-Vector2(6,6),at+Vector2(6,6),ink,2.5,true)
   canvas.draw_line(at-Vector2(6,-6),at+Vector2(6,-6),ink,2.5,true)
  _:
   if symbol in FACE_DIRECTIONS:face(canvas,symbol,at,11,ink);return
   var font:=canvas.get_theme_default_font()
   var points:=13 if symbol.length()>1 else 17
   var baseline:=roundf((font.get_ascent(points)-font.get_descent(points))*.5)
   canvas.draw_string(font,at+Vector2(-13,baseline),symbol,HORIZONTAL_ALIGNMENT_CENTER,26,points,ink)

static func contact(kind:String) -> String:
 match kind:
  "island","station":return kind
  "fauna":return "life"
  "hostile","capsule":return "sos"
  "belt":return "ore"
  "salvage","wreck":return "cargo"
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
