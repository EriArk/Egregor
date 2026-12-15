# SPDX-License-Identifier: GPL-3.0-or-later
extends Control

func _draw() -> void:
 var tide:=Color("84ebdd")
 var sand:=Color("ffcf82")
 var origin:=Vector2(102,79)
 draw_arc(origin,17,0,TAU,64,tide,1.6,true)
 draw_arc(origin,13,.2,2.7,32,Color(tide,.55),1.3,true)
 draw_set_transform(origin,-.42,Vector2(1,.24))
 draw_arc(Vector2.ZERO,29,0,TAU,64,sand,2.6,true)
 draw_set_transform(Vector2.ZERO)
 draw_circle(origin+Vector2(23,-12),2.7,sand,true,-1,true)
 draw_colored_polygon(PackedVector2Array([origin+Vector2(0,-12),origin+Vector2(3,0),origin+Vector2(0,12),origin+Vector2(-3,0)]),tide)
 draw_line(Vector2(84,222),Vector2(473,222),Color(tide,.21),1,true)
 draw_line(Vector2(84,222),Vector2(155,222),sand,2,true)
 draw_circle(Vector2(161,222),2,sand,true,-1,true)
 draw_line(Vector2(82,652),Vector2(556,652),Color(tide,.19),1,true)
