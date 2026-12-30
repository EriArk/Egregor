# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same three objects on both leaves. The key and pass follow the
## brass bow, portrait panel and gold strip on Orri's physical counter.
const P = preload("../world_paper.gd")
const Look = preload("../look_parts.gd")
const Seal = preload("../pilot_card/insignia.gd")


static func draw(c: Control, id: String, outfit: String, at: Vector2, span: float) -> void:
	if id == "uniform":
		var image := Look.icon_for(outfit)
		var extent := image.get_size()
		extent *= span / maxf(extent.x, extent.y)
		var box := Rect2(at - extent * 0.5, extent)
		c.draw_texture_rect(image, Rect2(box.position + Vector2(1, 2), extent), false, Color(P.INK, 0.16))
		c.draw_texture_rect(image, box, false)
		return
	c.draw_set_transform(at, -0.53 if id == "key" else 0.10, Vector2.ONE * (span / 100.0))
	if id == "key":
		_key(c)
	else:
		_pass(c)
	c.draw_set_transform(Vector2.ZERO)


static func _key(c: Control) -> void:
	var bow := Vector2(0, -24)
	for y: int in [21, 35]:
		c.draw_style_box(P.frame(P.SUN, P.GOLD, 0, 0, 3, 2), Rect2(-20, y, 21, 10))
	c.draw_style_box(P.frame(P.SUN, P.GOLD, 0, 0, 4, 3), Rect2(-7, -9, 14, 57))
	c.draw_line(Vector2(2, -3), Vector2(2, 42), Seal.LIGHT, 3, true)
	c.draw_circle(bow, 18, P.GOLD, false, 13, true)
	c.draw_circle(bow, 18, P.SUN, false, 8, true)
	c.draw_arc(bow, 19, PI, TAU, 28, Seal.LIGHT, 3, true)
	c.draw_style_box(P.frame(P.HEAD, Seal.BINDING, 0, 0, 3, 2), Rect2(-10, -6, 20, 9))


static func _pass(c: Control) -> void:
	var card := Rect2(-35, -46, 70, 92)
	c.draw_style_box(P.frame(P.CREAM, Seal.BINDING, 0, 0, 9, 3), card)
	c.draw_rect(Rect2(-33, -37, 66, 14), Seal.COPPER)
	P.pill(c, Rect2(-10, -33, 20, 5), Seal.LIGHT)
	c.draw_style_box(P.frame(P.HEAD, Seal.BINDING, 0, 0, 4, 1), Rect2(-27, -15, 28, 36))
	c.draw_circle(Vector2(-13, -4), 7, P.CREAM, true, -1, true)
	P.pill(c, Rect2(-23, 5, 20, 12), P.CREAM)
	for i: int in 3:
		P.pill(c, Rect2(6, -12 + i * 8, 21 if i != 2 else 14, 4), P.HEAD)
	P.pill(c, Rect2(-27, 28, 54, 8), P.SUN)
	Seal.medal(c, Vector2(19, 23), 13, -1)
