# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The promenade and receipt sheet use the same palette as the fitting stand.
const INK=Color("193c36")
const MUTED=Color("4c6b61")
const PAPER=Color("fffae9")
const TEAL=Color("167967")
const GOLD=Color("ffc45d")
const MINT=Color("e2f1e6")
const RED=Color("ffe1d4")
const Goods=preload("res://market/plaza/scripts/market_goods.gd")

static func paint(fill:Color,radius:=17,pad:=10,edge:=Color.TRANSPARENT,width:=0)->StyleBoxFlat:
 var box:=StyleBoxFlat.new()
 box.bg_color=fill;box.set_corner_radius_all(radius)
 box.set_content_margin_all(pad);box.set_border_width_all(width);box.border_color=edge
 return box

static func sheet(panel:PanelContainer,pad:=22):
 var box:=paint(PAPER,28,pad)
 box.shadow_color=Color("0017134d");box.shadow_size=8;box.shadow_offset=Vector2(0,4)
 panel.add_theme_stylebox_override("panel",box)

static func typeface(node:Control,size:int,color:=INK):
 node.add_theme_font_size_override("font_size",size)
 node.add_theme_color_override("font_color",color)

static func style(b:Button,fill:=MINT,size:=19):
 var dark:=fill==TEAL
 b.custom_minimum_size.y=46
 b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 typeface(b,size,Color.WHITE if dark else INK)
 for state in ["hover","pressed","hover_pressed","hover_focus","focus"]:
  b.add_theme_color_override("font_"+state+"_color",Color.WHITE if dark else INK)
 b.add_theme_color_override("font_disabled_color",Color("657870"))
 b.add_theme_stylebox_override("normal",paint(fill,21,10))
 b.add_theme_stylebox_override("hover",paint(fill.darkened(.08),21,10))
 b.add_theme_stylebox_override("pressed",paint(fill.darkened(.14) if dark else GOLD,21,10))
 b.add_theme_stylebox_override("hover_pressed",b.get_theme_stylebox("pressed"))
 b.add_theme_stylebox_override("disabled",paint(Color("e0e5db"),21,10))
 b.add_theme_stylebox_override("focus",paint(Color.TRANSPARENT,21,0,Color("e69524"),3))

static func label(parent:Node,value:String,size:=19,color:=INK,align:=HORIZONTAL_ALIGNMENT_CENTER)->Label:
 var l:=Label.new();l.text=value
 l.horizontal_alignment=align;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 typeface(l,size,color);parent.add_child(l)
 return l

static func button(parent:Node,value:String,act:Callable,fill:=MINT)->Button:
 var b:=Button.new();b.text=value;b.pressed.connect(act)
 b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 style(b,fill);parent.add_child(b)
 return b

static func art(parent:Node,info:Dictionary,height:int):
 var face:=TextureRect.new()
 face.texture=Goods.illustration(info)
 face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 face.custom_minimum_size=Vector2(height,height)
 face.mouse_filter=Control.MOUSE_FILTER_IGNORE
 parent.add_child(face)
