# SPDX-License-Identifier: GPL-3.0-or-later
extends Button
## The product plate is a single native focus stop for keyboard, pad and touch.
const Deck=preload("res://addons/avatar/deck_ui.gd")
var face:Texture2D
var item_title:=""
var game:=""
var price:=""
var condition:=""
var inspected:=false:
	set(value):
		inspected=value
		queue_redraw()

func _ready()->void:
	flat=true;focus_mode=FOCUS_ALL
	custom_minimum_size=Vector2(0,167)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","hover_pressed"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for signal_source in [focus_entered,focus_exited,mouse_entered,mouse_exited]:signal_source.connect(queue_redraw)

func caption(title:String,y:float,px:int,ink:Color):
	var font:=get_theme_default_font()
	while px>13 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>size.x-16:px-=1
	draw_string(font,Vector2(8,y),title,HORIZONTAL_ALIGNMENT_CENTER,size.x-16,px,ink)

func _draw():
	var active:=has_focus() or inspected
	var tone:Color=Deck.GOLD if active else Deck.AQUA if is_hovered() else Deck.LINE
	var panel:=Rect2(Vector2.ZERO,size)
	draw_style_box(Deck.frame(Deck.SELECTED if active else Deck.SURFACE,tone,0,0,15,2),panel)
	var art:=Rect2(7,7,size.x-14,77)
	draw_style_box(Deck.frame(Deck.BG,Color.TRANSPARENT,0,0,11,0),art)
	var c:=art.get_center()
	draw_circle(c,34,Color(tone,.09))
	for i in [-1,1]:
		draw_line(c+Vector2(39*i,0),c+Vector2((art.size.x*.5-8)*i,0),Color(tone,.5),1.5)
	if face:draw_texture_rect(face,Rect2(c-Vector2.ONE*32,Vector2.ONE*64),false)
	caption(item_title,106,18,Deck.INK)
	caption(game,126,14,Deck.MUTED)
	caption(condition if condition!="" else price+" Sparks",153,17,Deck.GOLD if condition=="" else Deck.AQUA)
