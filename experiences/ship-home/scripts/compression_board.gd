# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Top view of the installed board, using the reader's materials.
const Part=preload("cargo_reader.gd")
func _draw():
 var k:=minf(size.x,size.y)/100.
 draw_set_transform(size*.5,0.,Vector2.ONE*k)
 draw_rect(Rect2(-42,-30,84,65),Part.CHIP)
 draw_rect(Rect2(-42,-31,84,61),Part.PCB)
 for i in 18:
  var x:float=(i-8.5)*4.
  draw_rect(Rect2(x-1.3,-36,2.6,10),Part.GOLD)
  draw_polyline(PackedVector2Array([Vector2(x,-26),Vector2(x,-19),Vector2(x*.72,-10)]),Part.GOLD,.75,true)
 for side in [-1,1]:
  for i in 4:draw_rect(Rect2(side*(13+6*i)-2,10,4,10),Part.CHIP)
  for y in [-22,21]:
   draw_circle(Vector2(side*37,y),2.5,Part.GOLD)
   draw_circle(Vector2(side*37,y),1.45,Part.CHIP)
  var p:=Vector2(side*28,-4)
  draw_circle(p,9,Part.GOLD)
  draw_circle(p,7,Part.CHIP)
  draw_colored_polygon(PackedVector2Array([p+Vector2.UP*7,p+Vector2.RIGHT*5,p+Vector2.DOWN*7,p+Vector2.LEFT*5]),Part.CRYSTAL)
  draw_circle(p-Vector2(1,2),1.7,Color.WHITE)
 draw_rect(Rect2(-13,-13,26,26),Part.CHIP)
 draw_rect(Rect2(-7,-7,14,14),Part.GOLD)
 draw_rect(Rect2(-4,-4,8,8),Part.Art.COPPER)
 draw_rect(Rect2(-45,24,90,8),Part.CHIP)
 draw_rect(Rect2(-18,27,36,1.7),Part.GOLD)
