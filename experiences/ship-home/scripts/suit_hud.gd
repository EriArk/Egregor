# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A compact instrument for the character on foot. Ship instruments own the helm.
const INK:=Color("#142d32ed")
const TEXT:=Color("#f6efdd")
const COLORS:=[Color("#ed9383"),Color("#8acadd"),Color("#edc574"),Color("#c4b1e5")]
const STANCES:={"bullet_jump":"Bullet jump","jetpack":"Jetpack","slide":"Slide","roll":"Roll","crouch":"Crouched","sprint":"Sprint"}
const LABELS:=["HP","Shield","Energy","Mana"]
var walker:ShipWalker
var readings:=PackedInt32Array([-1,-1,-1,-1])
var stance:=""
var frame:=StyleBoxFlat.new()

func _ready() -> void:
 mouse_filter=MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
 offset_left=-260;offset_right=-16;offset_top=15;offset_bottom=130
 frame.bg_color=INK;frame.set_corner_radius_all(9)
 frame.border_color=Color("#597a79");frame.set_border_width_all(1)
 hide()

func sync() -> void:
 var v:=walker.vitals
 var hp:=ceili(v.health)
 var shield:=ceili(v.shield)
 var energy:=floori(v.energy)
 var mana:=floori(v.mana)
 var action:String=STANCES.get(walker.motor.gait,"")
 if action=="" and walker.resting_in_bed:action="Resting"
 if readings[0]!=hp or readings[1]!=shield or readings[2]!=energy or readings[3]!=mana or stance!=action:
  readings[0]=hp;readings[1]=shield;readings[2]=energy;readings[3]=mana;stance=action;queue_redraw()

func _draw() -> void:
 if readings[0]<0:return
 var font:=ThemeDB.fallback_font
 var v:=walker.vitals
 var capacity:=[v.max_health,v.max_shield,v.max_energy,v.max_mana]
 draw_style_box(frame,Rect2(Vector2.ZERO,size))
 draw_string(font,Vector2(13,23),stance if stance!="" else "Suit",HORIZONTAL_ALIGNMENT_LEFT,-1,17,TEXT)
 draw_string(font,Vector2(size.x-100,23),"Armor %d"%v.armor,HORIZONTAL_ALIGNMENT_RIGHT,87,15,Color("#c3d7d0"))
 for i in 4:
  var x:=13+(i%2)*114
  var y:=51+floori(i/2.0)*38
  draw_string(font,Vector2(x,y),LABELS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,TEXT)
  draw_string(font,Vector2(x+57,y),str(readings[i]),HORIZONTAL_ALIGNMENT_RIGHT,44,16,TEXT)
  draw_rect(Rect2(x,y+6,101,5),Color("#516469"))
  draw_rect(Rect2(x,y+6,101*readings[i]/float(capacity[i]),5),COLORS[i])
