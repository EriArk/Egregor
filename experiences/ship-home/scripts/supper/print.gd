# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A print held above the speaker's plaque. Navigation and focus remain
## with the existing conversation, including when a gamepad is unplugged.
const Words = preload("words.gd")
const Page = preload("../conversations/page.gd")
var image: Texture2D


func _ready() -> void:
	name = "ConcoursePrint"
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	image = Words.photo()
	resized.connect(queue_redraw)


func _draw() -> void:
	if not image: return
	var factor := minf(size.x/1280.,size.y/720.)
	var center := Vector2(size.x*.5,size.y*.5+(.5*Page.PLAQUE.position.y-360.)*factor)
	var area := Rect2(-371.,-208.6875,742.,417.375)
	var paper := area.grow_individual(13.,13.,13.,23.)
	draw_set_transform(center,-.021,Vector2.ONE*factor)
	draw_rect(Rect2(paper.position+Vector2(2.,7.),paper.size).grow(3.),Color("23101761"))
	draw_rect(paper,Color("fff2ce"))
	draw_rect(area.grow(2.),Color("855d44"))
	draw_texture_rect(image,area,false)
