# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Top view of the installed board, using the reader's materials.
const Part=preload("cargo_reader.gd")
const Paper=preload("res://scripts/world_paper.gd")

func _draw():
 var k:=minf(size.x,size.y)/100.
 if k<=0.:return
 draw_set_transform(size*.5,0.,Vector2.ONE*k)
 # The inventory shows the real board as a cut-out on the notebook page.
 # Keep the reader's substrate, edge contacts and two crystal inlays.
 draw_style_box(Paper.frame(Paper.CREAM,Paper.RULE,0,0,11,1),Rect2(-49,-42,98,84))
 draw_style_box(Paper.frame(Part.CHIP,Color.TRANSPARENT,0,0,7,0),Rect2(-42,-30,84,65))
 draw_style_box(Paper.frame(Part.PCB,Paper.HEAD,0,0,7,1),Rect2(-42,-31,84,61))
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
 draw_style_box(Paper.frame(Part.CHIP,Part.GOLD,0,0,4,1),Rect2(-13,-13,26,26))
 draw_rect(Rect2(-7,-7,14,14),Part.GOLD)
 draw_rect(Rect2(-4,-4,8,8),Part.Art.COPPER)
 Paper.pill(self,Rect2(-45,24,90,8),Part.CHIP)
 draw_rect(Rect2(-18,27,36,1.7),Part.GOLD)
 draw_set_transform(Vector2.ZERO)
