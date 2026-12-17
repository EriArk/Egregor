# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small shared metalwork primitives. Local canvas coordinates, no textures or Viewports.
const SHADOW=Color("040e16")
const COPPER=Color("ce9058")
const STEEL=Color("6d8a8e")

# Vertical light falloff across a radiused panel. No offscreen render target.
static func plate(c:CanvasItem,r:Rect2,radius:float,top:Color,bottom:Color):
 var points:=PackedVector2Array()
 var colors:=PackedColorArray()
 for corner in 4:
  var center:=Vector2(r.end.x-radius if corner in [0,1] else r.position.x+radius,r.position.y+radius if corner in [0,3] else r.end.y-radius)
  for j in 9:
   var p:=center+Vector2.from_angle((corner-1+j/8.)*PI*.5)*radius
   points.append(p);colors.append(top.lerp(bottom,(p.y-r.position.y)/r.size.y))
 c.draw_polygon(points,colors)

static func screw(c:CanvasItem,p:Vector2,angle:float):
 c.draw_set_transform(p,angle)
 for layer in [[6.8,"102129"],[5.1,"818987"],[4.1,"b6afa0"],[2.7,"343f40"]]:
  c.draw_circle(Vector2.ZERO,layer[0],Color(layer[1]),true,-1,true)
 c.draw_line(Vector2(-3.8,0),Vector2(3.8,0),Color("1e292b"),1.5,true)
 c.draw_set_transform(Vector2.ZERO)

static func bezel(c:CanvasItem,r:Rect2,rounding:=17.,metal:=STEEL):
 plate(c,Rect2(r.position+Vector2(0,4),r.size),rounding,SHADOW,SHADOW)
 plate(c,r,rounding,metal.lightened(.18),metal.darkened(.54))
 plate(c,r.grow(-2),rounding-2,Color("334f58"),Color("142834"))
 plate(c,r.grow(-7),rounding-6,SHADOW,Color("476069"))
 plate(c,r.grow(-9),rounding-8,Color("06131c"),Color("112b35"))

static func lamp(c:CanvasItem,p:Vector2,tint:Color,lit:=true):
 c.draw_circle(p,7,SHADOW,true,-1,true)
 if lit:c.draw_circle(p,11,Color(tint,.11),true,-1,true)
 c.draw_circle(p,5,tint if lit else STEEL.darkened(.62),true,-1,true)
 if lit:c.draw_circle(p-Vector2(1,1),2.4,tint.lightened(.64),true,-1,true)

static func vents(c:CanvasItem,p:Vector2,n:int):
 for i in n:
  var from:=p+Vector2(i*8,0)
  c.draw_line(from+Vector2.DOWN,from+Vector2(0,13),Color("517078"),4,true)
  c.draw_line(from,from+Vector2(0,12),SHADOW,4,true)

static func meter(c:CanvasItem,r:Rect2,amount:float,count:int,ink:Color):
 c.draw_rect(r.grow(3),SHADOW)
 var pitch:=r.size.x/count
 for i in count:
  var slot:=Rect2(r.position+Vector2(i*pitch,0),Vector2(pitch-2,r.size.y))
  c.draw_rect(slot,Color("233b45"))
  slot.size.x*=clampf(amount*count-i,0.,1.)
  if slot.size.x>0.:
   c.draw_rect(slot,ink)
   c.draw_line(slot.position,slot.position+Vector2(slot.size.x,0),ink.lightened(.44),1.)
