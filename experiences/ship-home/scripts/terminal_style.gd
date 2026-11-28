# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
# Shared surfaces for cabin workstations. Flight instruments keep their physical displays.
const PAPER=Color("#f7f4e9")
const SURFACE=Color("#fffdf5")
const INK=Color("#193f40")
const MUTED=Color("#4c6862")
const LINE=Color("#c9d5c9")
const GOLD=Color("#dc9b27")
const SELECTED=Color("#e0eee2")
const TABS=[Color("#efce78"),Color("#b6d5b1"),Color("#c6dfe0"),Color("#dbcce5")]

static func box(fill:Color,edge:Color,focused:=false) -> StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=fill;s.border_color=edge;s.set_border_width_all(3 if focused else 1)
 s.set_corner_radius_all(10)
 s.content_margin_left=12;s.content_margin_right=12;s.content_margin_top=4;s.content_margin_bottom=4
 return s

static func tab(b:Button,index:int,active:bool) -> void:
 var s:=box(TABS[index%TABS.size()],GOLD if active else LINE)
 s.border_width_bottom=5 if active else 1
 b.add_theme_stylebox_override("normal",s)
 b.add_theme_color_override("font_color",INK)
