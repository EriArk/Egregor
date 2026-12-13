# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/interaction_cue.gd"
var strip:=PanelContainer.new()
var commands:=HBoxContainer.new()
var last_actions:Array=[]
var strip_pad:=false

func _ready() -> void:
 super()
 strip.mouse_filter=MOUSE_FILTER_IGNORE;strip.add_theme_stylebox_override("panel",skin(Color("#14292eec"),5,12,6))
 add_child(strip);strip.hide()
 commands.mouse_filter=MOUSE_FILTER_IGNORE;commands.add_theme_constant_override("separation",18);strip.add_child(commands)

func glyph(action:String) -> String:
 match action:
  "field_aim":return ({"xbox":"LT","steam":"LT","nintendo":"ZL"}.get(family,"L2")) if gamepad else "RMB"
  "field_use":return ({"xbox":"RT","steam":"RT","nintendo":"ZR"}.get(family,"R2")) if gamepad else "G / LMB"
  "vertical":return "↕"
  "ui_up":return "↑"
  "horizontal":return "↔"
  "turn":return "RS"
  "throttle":return "L2 R1" if gamepad else "[ ]"
  "tab_pair":return ("LB RB" if family in ["xbox","steam"] else ("L R" if family=="nintendo" else "L1 R1")) if gamepad else "[ ]"
  "decor_offset":return glyph("category_pair") if gamepad else "R / C"
  "category_pair":return ("LT RT" if family in ["xbox","steam"] else ("ZL ZR" if family=="nintendo" else "L2 R2")) if gamepad else ", ."
  "rotation":return "← →" if gamepad else "Q E"
 for event in InputMap.action_get_events(action):
  if gamepad and event is InputEventJoypadButton:
   return button_name(event.button_index)
  if not gamepad and event is InputEventKey:
   return OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode).replace("Escape","Esc")
 return ""

func badge(label:Label,action:String) -> void:
 var symbol:=glyph(action)
 label.text=symbol;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.custom_minimum_size=Vector2(26,26)
 label.add_theme_font_size_override("font_size",16);label.add_theme_color_override("font_color",INK)
 var round_button:=gamepad and symbol in ["A","B","X","Y"]
 label.add_theme_stylebox_override("normal",skin(GOLD,14 if round_button else 4,4,1))
 label.reset_size()

func show_world(id:String,caption:String,camera:Camera3D,at:Vector3,character:Vector3,action:="interact") -> void:
 present(id,caption,camera,at,character,glyph(action))

func actions(rows:Array) -> void:
 strip.visible=not rows.is_empty()
 if rows.is_empty():return
 if rows!=last_actions or strip_pad!=gamepad:
  last_actions=rows.duplicate();strip_pad=gamepad
  for node in commands.get_children():commands.remove_child(node);node.queue_free()
  for row in rows:
   var pair:=HBoxContainer.new();pair.mouse_filter=MOUSE_FILTER_IGNORE;pair.add_theme_constant_override("separation",6)
   var key:=Label.new();badge(key,row[0]);pair.add_child(key)
   var caption:=Label.new();caption.text=row[1];caption.add_theme_font_size_override("font_size",17);caption.add_theme_color_override("font_color",PAPER);pair.add_child(caption)
   commands.add_child(pair)
  strip.reset_size()
 var factor:=minf(1.0,maxf(1.0,size.x-24)/strip.size.x)
 strip.scale=Vector2.ONE*factor
 strip.position=(size-strip.size*factor-Vector2(18,12)).round()
