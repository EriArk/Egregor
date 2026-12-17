# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Same component silhouette on the service socket and on the hand tool.
## Coordinates are in screen units. Wear and weld progress are separate signals.
const H=preload("instrument_hardware.gd")
const Symbols=preload("bridge_symbols.gd")
const BRIGHT=Color("e9faf1")

static func rotor(c:CanvasItem,p:Vector2,r:float,ink:Color,angle:float):
 c.draw_circle(p,r,H.SHADOW,true,-1,true)
 c.draw_circle(p,r,ink,false,2,true)
 c.draw_circle(p,r*.86,Color(ink,.22),true,-1,true)
 for i in 9:
  var d:=Vector2.from_angle(angle+i*TAU/9.)
  var far:=d.rotated(.52)
  var blade:=PackedVector2Array([p+d*r*.19,p+d.rotated(.27)*r*.28,p+far*r*.84,p+d.rotated(.17)*r*.83])
  c.draw_colored_polygon(blade,ink)
  c.draw_line(blade[2],blade[1],ink.lightened(.52),1.5,true)
 c.draw_circle(p,r*.26,H.SHADOW,true,-1,true)
 c.draw_circle(p,r*.16,H.COPPER,true,-1,true)

static func component(c:CanvasItem,key:String,p:Vector2,r:float,ink:Color):
 if key.ends_with("-drive"):
  rotor(c,p,r,ink,0.)
  return
 c.draw_circle(p,r,H.SHADOW,true,-1,true)
 var glyph:String={"switchboard":"charge","shield-core":"shield","shift-core":"jump"}.get(key,"ship")
 if key=="shield-core":
  for i in 3:
   var start:=i*TAU/3.
   c.draw_arc(p,r,start+.09,start+TAU/3.-.09,32,ink,4,true)
   c.draw_arc(p,r*.84,start+.2,start+TAU/3.-.2,28,Color(ink,.4),2,true)
 elif key=="shift-core":
  for i in 2:
   var x:=p.x+r*(1. if i else -1.)*.88
   for k in 6:
    c.draw_line(Vector2(x-r*.14,p.y+r*(.75-k*.3)),Vector2(x+r*.14,p.y+r*(.75-k*.3)),ink,3,true)
 elif key=="switchboard":
  for i in 12:
   var d:=Vector2.from_angle(i*TAU/12.)
   c.draw_line(p+d*r*.78,p+d*r,ink,3,true)
 Symbols.draw(c,glyph,p,r*1.37,ink)

static func dial(c:CanvasItem,key:String,p:Vector2,value:float,limit:float,ink:Color,goal:Color):
 for layer in [[93,H.SHADOW],[90,H.STEEL],[87,Color("243f4c")],[78,H.SHADOW]]:
  c.draw_circle(p,layer[0],layer[1],true,-1,true)
 for i in 48:
  var d:=Vector2.UP.rotated(i*TAU/48.)
  c.draw_line(p+d*80,p+d*86,Color("507078"),1.8,true)
 for i in 40:
  var start:=PI*.75+TAU*.75*i/40.
  var color:=ink if i<value*.4 else (Color(goal,.32) if i<limit*.4 else Color("2b3a41"))
  c.draw_arc(p,67.,start,start+.089,4,color,9,true)
 component(c,key,p,49.,ink)
 c.draw_line(p+Vector2(-26,66),p+Vector2(26,66),H.COPPER,4,true)
