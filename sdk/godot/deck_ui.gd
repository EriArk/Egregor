# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Compact game panels. Native controls keep their original input and focus order.
const Icons=preload("panel_symbols.gd")
const BG:=Color("0e202b")
const SURFACE:=Color("142e3a")
const INK:=Color("f4eedd")
const MUTED:=Color("acc9ca")
const LINE:=Color("31525b")
const GOLD:=Color("f4cc87")
const AQUA:=Color("7ce2ce")
const ROSE:=Color("ff998d")
const LILAC:=Color("bebdf6")
const SELECTED:=Color("224750")
const TONES:=[AQUA,GOLD,LILAC,Color("9bcff3")]

static func frame(fill:Color,edge:Color,h:=12,v:=4,radius:=10,width:=1) -> StyleBoxFlat:
 var box:=StyleBoxFlat.new()
 box.bg_color=fill;box.border_color=edge;box.set_border_width_all(width)
 box.set_corner_radius_all(radius)
 box.content_margin_left=h;box.content_margin_right=h;box.content_margin_top=v;box.content_margin_bottom=v
 return box

static func panel(node:Control,h:=18,v:=14) -> void:
 var box:=frame(Color(BG,.977),LINE,h,v,15,2)
 box.shadow_size=6;box.shadow_offset=Vector2(0,3);box.shadow_color=Color(0,0,0,.24)
 node.add_theme_stylebox_override("panel",box)

static func mark(node:Control,key:String,tone:=AQUA,px:=24.0,left:=12.0) -> void:
 # Draw in the existing margin. Nothing is inserted into the focus chain or hit boxes.
 if not node.has_meta("deck_mark"):
  node.draw.connect(_mark.bind(node))
 node.set_meta("deck_mark",[key,tone,px,left])
 node.queue_redraw()

static func _mark(node:Control) -> void:
 var spec:Array=node.get_meta("deck_mark")
 var tone:Color=spec[1]
 if node is BaseButton and node.disabled:tone=MUTED
 Icons.draw(node,spec[0],Vector2(spec[3]+spec[2]*.5,node.size.y*.5),spec[2],tone)

static func heading(label:Label,key:String,tone:=AQUA,px:=28) -> void:
 var box:=StyleBoxEmpty.new();box.content_margin_left=px+12
 label.add_theme_stylebox_override("normal",box)
 label.add_theme_color_override("font_color",INK)
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 mark(label,key,tone,px,0)

static func button(b:Button,key:="",tone:=AQUA,padding:=11) -> void:
 for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
  var selected:bool=state in ["pressed","hover_pressed"]
  var edge:=tone if selected or state=="hover" else LINE
  var fill:=SELECTED if selected or state=="hover" else SURFACE
  if state=="disabled":fill=Color("132833");edge=Color("27414c")
  if state=="focus":edge=GOLD;fill=Color.TRANSPARENT
  var box:=frame(fill,edge,padding,3,9,2 if selected or state=="focus" else 1)
  if key!="":box.content_margin_left=padding+30
  b.add_theme_stylebox_override(state,box)
  b.add_theme_color_override("font_"+state+"_color",MUTED if state=="disabled" else INK)
 b.add_theme_color_override("font_color",INK)
 b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 if key!="":mark(b,key,tone,21,padding)

static func selection(b:Button,active:bool,tone:=GOLD) -> void:
 if b.get_meta("deck_active",-1)==int(active):return
 b.set_meta("deck_active",int(active))
 var box:StyleBoxFlat=b.get_theme_stylebox("normal").duplicate()
 box.bg_color=SELECTED if active else SURFACE
 box.border_color=tone if active else LINE
 box.set_border_width_all(2 if active else 1)
 b.add_theme_stylebox_override("normal",box)

static func meter(bar:ProgressBar,tone:=AQUA) -> void:
 bar.add_theme_stylebox_override("background",frame(Color("233e49"),LINE,0,0,5,0))
 bar.add_theme_stylebox_override("fill",frame(tone,tone,0,0,5,0))
