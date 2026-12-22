# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/deck_ui.gd"
const PAPER=BG

static func box(fill:Color,edge:Color,focused:=false) -> StyleBoxFlat:
 return frame(fill,edge,12,4,10,2 if focused else 1)

static func tab(b:Button,index:int,active:bool) -> void:
 var accent:Color=TONES[index%TONES.size()]
 var key:=str(b.get_meta("tab_symbol",""))
 var shape:=frame(SELECTED if active else SURFACE,accent if active else LINE,9,4,10,2 if active else 1)
 if key!="":
  shape.content_margin_left=39
  mark(b,key,accent,23,11)
 shape.border_width_bottom=4 if active else 1
 b.add_theme_stylebox_override("normal",shape)
 b.add_theme_color_override("font_color",INK if active else MUTED)
