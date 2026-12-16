# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## On-foot visor. The two clusters leave the reticle, interactions and toolbelt clear.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const HP:=Color("ff777c")
const SHIELD:=Color("78e8ff")
const ENERGY:=Color("ffe197")
const MANA:=Color("c2adff")
const EDGE:=Color("061623e0")
const STANCES:={"bullet_jump":"Bullet jump","jetpack":"Jetpack","slide":"Slide","roll":"Roll","crouch":"Crouched","sprint":"Sprint"}
var walker:ShipWalker
var readings:=PackedInt32Array([-1,-1,-1,-1])
var capacity:=PackedFloat32Array([0,0,0,0])
var armor:=-1
var stance:=""
var trail:=Vector2.ZERO
var delay:=Vector2.ZERO
var impact:=0.0
var hit_tone:=SHIELD
var resources:=true
var figures:=FontVariation.new()

func _ready() -> void:
 mouse_filter=MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 figures.base_font=ThemeDB.fallback_font
 figures.variation_embolden=.6
 figures.variation_transform=Transform2D(Vector2(1,0),Vector2(-.15,1),Vector2.ZERO)
 visibility_changed.connect(_reset)
 hide()

func _reset() -> void:
 # Re-entering a scene or changing pilots must not replay damage.
 readings[0]=-1;impact=0;delay=Vector2.ZERO

func sync(delta:=0.0,show_resources:=true) -> void:
 var v:=walker.vitals
 var next:String=STANCES.get(walker.motor.gait,"")
 if walker.motor.gliding:next="Glide"
 if walker.diving:next="Comet"
 if walker.winded and walker.can_explore() and next=="":next="Recovering"
 if next=="" and walker.resting_in_bed:next="Resting"
 var dirty:=stance!=next or resources!=show_resources or armor!=roundi(v.armor) or impact>0
 stance=next;resources=show_resources;armor=roundi(v.armor)
 impact=maxf(0,impact-delta)
 var fresh:=readings[0]<0
 for i in 4:
  var pool:float
  var limit:float
  match i:
   0:pool=v.health;limit=v.max_health
   1:pool=v.shield;limit=v.max_shield
   2:pool=v.energy;limit=v.max_energy
   _:pool=v.mana;limit=v.max_mana
  var value:=ceili(pool) if i<2 else floori(pool)
  var reset:=fresh or not is_equal_approx(capacity[i],limit)
  if i<2:
   if reset or value>readings[i]:
    trail[i]=value;delay[i]=0
   elif value<readings[i]:
    delay[i]=.19
    if i==0 or impact<=0:hit_tone=HP if i==0 else SHIELD
    impact=.36
   if trail[i]>value:
    delay[i]=maxf(0,delay[i]-delta)
    if delay[i]<=0:
     trail[i]=move_toward(trail[i],value,maxf(1,limit)*delta*1.85);dirty=true
  dirty=dirty or reset or readings[i]!=value
  readings[i]=value;capacity[i]=limit
 if dirty:queue_redraw()

func _word(at:Vector2,words:String,px:int,tone:Color,italic:=false) -> void:
 var font:Font=figures if italic else ThemeDB.fallback_font
 if italic and words.is_valid_int() and words.length()>3:px=maxi(12,roundi(px*3.0/words.length()))
 var start:=at-Vector2(ceilf(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x),0)
 draw_string_outline(font,start,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,EDGE)
 draw_string(font,start,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

func _line(path:PackedVector2Array,ink:Color,weight:=2.0) -> void:
 draw_polyline(path,EDGE,weight+3,true)
 draw_polyline(path,ink,weight,true)

func _rail(end:Vector2,span:float,thickness:float,tone:Color,portion:=1.0) -> void:
 if portion<=0:return
 var a:=end-Vector2(span*minf(1,portion),0)
 var tilt:=Vector2(-thickness*.66,thickness)
 draw_colored_polygon(PackedVector2Array([a,end,end+tilt,a+tilt]),tone)

func _meter(i:int,tip:Vector2,span:float,thickness:float,tone:Color) -> void:
 _rail(tip+Vector2(2,-2),span+4,thickness+4,EDGE)
 _rail(tip,span,thickness,Color("40515c"))
 if i<2 and trail[i]>readings[i]:_rail(tip,span,thickness,Color("fff2d6"),trail[i]/capacity[i])
 _rail(tip,span,thickness,tone,readings[i]/capacity[i])
 _rail(tip,span,1,Color(Color.WHITE,.42),readings[i]/capacity[i])
 for step in range(1,4):
  var x:=tip.x-span*step/4
  draw_line(Vector2(x,tip.y),Vector2(x-thickness*.66,tip.y+thickness),EDGE,1.6,true)

func _crest() -> void:
 # A small folded fox mask doubles as the armor insignia.
 var outline:=PackedVector2Array([Vector2(-42,4),Vector2(-30,13),Vector2(-14,13),Vector2(-2,4),Vector2(-6,29),Vector2(-22,43),Vector2(-38,29),Vector2(-42,4)])
 draw_colored_polygon(outline,Color("092235cf"))
 _line(outline,Deck.INK,1.9)
 _line([Vector2(-38,18),Vector2(-26,24),Vector2(-22,35),Vector2(-18,24),Vector2(-6,18)],Deck.AQUA,2.5)
 draw_colored_polygon([Vector2(-27,16),Vector2(-17,16),Vector2(-22,22)],Deck.GOLD)
 _word(Vector2(-11,71),str(armor),16,Deck.INK,true)
 _line([Vector2(-31,46),Vector2(-22,49),Vector2(-13,46)],Deck.GOLD,1.5)

func _draw() -> void:
 if readings[0]<0:return
 var edge:=size.x-24
 draw_set_transform(Vector2(edge,18))
 _crest()
 var health:=HP if readings[0]>capacity[0]*.25 else Color("ff494d")
 if capacity[1]>0:
  _word(Vector2(-170,36),str(readings[1]),29,SHIELD,true)
  _line([Vector2(-154,10),Vector2(-164,35)],Deck.INK,1.6)
  _meter(1,Vector2(-51,44),193,5,SHIELD)
 _word(Vector2(-55,36),str(readings[0]),40,health,true)
 for tone in [EDGE,HP]:
  var weight:=7.0 if tone==EDGE else 3.5
  draw_line(Vector2(-146,25),Vector2(-132,25),tone,weight,true)
  draw_line(Vector2(-139,18),Vector2(-139,32),tone,weight,true)
 if capacity[1]>0:
  var x:float=-179-figures.get_string_size(str(readings[1]),HORIZONTAL_ALIGNMENT_LEFT,-1,29).x
  _line([Vector2(x-14,16),Vector2(x-7,13),Vector2(x,16),Vector2(x-1,25),Vector2(x-7,31),Vector2(x-13,25),Vector2(x-14,16)],SHIELD,2)
 if capacity[0]>0:_meter(0,Vector2(-55,52),193,7,health)
 if impact>0:
  if hit_tone==HP:_rail(Vector2(-55,52),193,7,Color(hit_tone,impact*1.7))
  else:_rail(Vector2(-51,44),193,5,Color(hit_tone,impact*1.7))
 if stance!="":_word(Vector2(-60,81),stance,16,Deck.INK,true)
 if not resources:return
 draw_set_transform(Vector2(edge,size.y-25))
 if capacity[2]>0:
  _meter(2,Vector2(-5,-9),161,5,ENERGY)
  _word(Vector2(-4,-18),str(readings[2]),24,ENERGY,true)
  _line([Vector2(-69,-38),Vector2(-79,-26),Vector2(-69,-26),Vector2(-75,-16),Vector2(-60,-31),Vector2(-70,-31),Vector2(-66,-38)],ENERGY,1.8)
 if capacity[3]>0:
  _meter(3,Vector2(-9,0),161,4,MANA)
  _word(Vector2(-100,-18),str(readings[3]),22,MANA,true)
  _line([Vector2(-143,-37),Vector2(-150,-26),Vector2(-149,-21),Vector2(-143,-18),Vector2(-137,-21),Vector2(-136,-26),Vector2(-143,-37)],MANA,2)
