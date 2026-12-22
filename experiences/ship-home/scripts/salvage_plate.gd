# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## One vector illustration for cargo cards, item detail and work orders.
const Parts=preload("yard_catalog.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
var sku:=""
var recipe:Dictionary={}
var stock:Dictionary={}

func _init(item:String="",requirements:Dictionary={},aboard:Dictionary={}) -> void:
 sku=item;recipe=requirements;stock=aboard
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 size_flags_horizontal=Control.SIZE_EXPAND_FILL
 if not recipe.is_empty():custom_minimum_size=Vector2(595,168)

func polygon(points:Array,tint:Color) -> void:
 var coords:=PackedVector2Array()
 for point in points:coords.append(Vector2(point[0],point[1]))
 draw_colored_polygon(coords,tint)

func gem(p:Vector2,s:float,c:Color) -> void:
 var points:=[Vector2(-12,10),Vector2(-15,-8),Vector2(-3,-22),Vector2(12,-9),Vector2(10,12),Vector2(0,19)]
 for i in points.size():
  var shade:float=[.72,1.,.92,.62,.48,.36][i]
  draw_colored_polygon(PackedVector2Array([p+s*points[i],p+s*points[(i+1)%6],p+s*Vector2(-3,-3)]),c*Color(shade,shade,shade))
 draw_line(p+s*points[2],p+s*Vector2(-3,-3),c.lightened(.65),1.3,true)

func icon(key:String,p:Vector2,r:float) -> void:
 var c:Color=Parts.COLORS[key]
 draw_circle(p,r*.96,Color(c,.07))
 draw_set_transform(p,0.,Vector2.ONE*r/32.)
 match key:
  "hull_scrap":
   for i in 3:
    var y:=i*9
    polygon([[-22,y-13],[-9,y-25],[21,y-18],[8,y-5]],c.darkened(.14*i))
    polygon([[-22,y-13],[8,y-5],[21,y-18],[21,y-12],[8,y+1],[-22,y-7]],c.darkened(.60))
    draw_line(Vector2(-16,y-11),Vector2(3,y-6),c.lightened(.28),1.9,true)
   for x in [-10,0,10]:draw_circle(Vector2(x,-17+x*.24),1.9,Deck.BG)
  "relay","spares":
   for side in [-1,1]:
    for j in 4:draw_rect(Rect2(side*19-4,j*9-15,8,4),Deck.GOLD)
   draw_rect(Rect2(-18,-19,36,38),c.darkened(.45))
   draw_rect(Rect2(-14,-15,28,30),c)
   draw_rect(Rect2(-11,-12,22,24),Deck.BG)
   Deck.Icons.draw(self,"scan" if key=="relay" else "tune",Vector2.ZERO,19,c)
  "coolant":
   draw_rect(Rect2(-13,-16,26,33),c.darkened(.45))
   draw_rect(Rect2(-9,-16,12,33),c)
   draw_rect(Rect2(-6,-14,3,28),c.lightened(.6))
   for y in [-21,15]:draw_rect(Rect2(-16,y,32,6),Deck.GOLD)
   draw_rect(Rect2(-8,-25,16,4),c.darkened(.35))
  "weave":
   for i in 3:
    var y:=i*8
    polygon([[-23,y-11],[-1,y-22],[23,y-11],[1,y]],c.darkened(.16*i))
    polygon([[-23,y-11],[1,y],[23,y-11],[23,y-7],[1,y+5],[-23,y-7]],c.darkened(.68))
   for i in 4:draw_line(Vector2(-20+i*5,-12-i*2.4),Vector2(1+i*5,-2-i*2.4),c.lightened(.35),1.4,true)
  "ice","quartz":
   gem(Vector2(8,0),.96,c)
   gem(Vector2(-12,8),.65,c.lightened(.32))
  _:
   polygon([[-25,8],[-16,-14],[3,-21],[20,-11],[26,6],[10,18],[-10,21]],c.darkened(.32))
   polygon([[-25,8],[-16,-14],[4,-7],[-7,8]],c)
   polygon([[-16,-14],[3,-21],[20,-11],[4,-7]],c.lightened(.32))
   polygon([[-7,8],[4,-7],[20,-11],[10,13]],c.darkened(.13))
   polygon([[-25,8],[-7,8],[10,13],[26,6],[10,18],[-10,21]],c.darkened(.54))
   for i in 3:draw_line(Vector2(-15+i*6,2-i*3),Vector2(-9+i*6,5-i*3),c.lightened(.45),2.1,true)
 draw_set_transform(Vector2.ZERO)

func _draw() -> void:
 if recipe.is_empty():
  icon(sku,size*.5,minf(size.x,size.y)*.49)
  return
 var span:=size.x/recipe.size()
 var i:=0
 for key in recipe:
  var have:=int(stock.get(key,0))
  var need:=int(recipe[key])
  var x:=i*span
  icon(key,Vector2(x+span*.5,39),37.)
  var font:=get_theme_default_font()
  draw_string(font,Vector2(x,97),Parts.NAMES[key],HORIZONTAL_ALIGNMENT_CENTER,span,20,Deck.INK)
  draw_string(font,Vector2(x,123),"%d / %d"%[have,need],HORIZONTAL_ALIGNMENT_CENTER,span,20,Deck.AQUA if have>=need else Deck.GOLD)
  draw_string(font,Vector2(x,149),Parts.source(key),HORIZONTAL_ALIGNMENT_CENTER,span,17,Deck.MUTED)
  i+=1
