# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The portal over twin wakes is also struck into the small held document.
const Paper = preload("../world_paper.gd")
const Career = preload("../registry/career.gd")
const BRASS := Color("b78042")
const LIGHT := Color("fff1b2")
const BINDING := Color("27554f")
const COPPER := Color("a75535")
const ENAMEL := [
	Color("276756"), Color("296f79"), Color("345e90"), Color("605497"),
	Color("914370"), Color("9d4834"), Color("714926")
]


static func tone(rank: int) -> Color:
	return ENAMEL[rank] if rank >= 0 and rank < ENAMEL.size() else COPPER


static func gate(c: Control, at: Vector2, radius: float, tint: Color) -> void:
	var width := maxf(1.3, radius * 0.105)
	c.draw_arc(at, radius * 0.82, PI * 0.85, PI * 2.15, 25, tint, width, true)
	for i: int in 2:
		var y := (0.08 + i * 0.26) * radius
		var wave := PackedVector2Array()
		for j: int in 23:
			var x := (float(j) / 11.0 - 1.0)
			wave.append(at + Vector2(x * radius, y + sin(PI * x) * 0.10 * radius))
		c.draw_polyline(wave, tint, width, true)
	c.draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -0.56) * radius, at + Vector2(0.31, -0.10) * radius,
		at + Vector2(0, -0.21) * radius, at + Vector2(-0.31, -0.10) * radius
	]), tint)


static func medal(c: Control, at: Vector2, radius: float, rank: int, earned := true) -> void:
	var enamel := tone(rank) if earned else Paper.FOG
	var trim := BRASS if earned else Paper.LINE
	var tint := LIGHT if earned else Paper.MUTED
	c.draw_circle(at + Vector2.DOWN * 2.0, radius, Color("4d331e42"), true, -1, true)
	c.draw_circle(at, radius, trim, true, -1, true)
	c.draw_arc(at, radius - 1.0, PI, TAU, 24, tint, 1.7, true)
	c.draw_circle(at, radius * 0.87, enamel, true, -1, true)
	c.draw_arc(at, radius * 0.76, -PI * 0.88, -PI * 0.12, 20, Color(tint, 0.7), 1.2, true)
	if rank < 0:
		gate(c, at, radius * 0.62, tint)
		return
	var px := roundi(radius * 1.07)
	var font := Paper.face(1000)
	var where := at + Vector2(-radius, (font.get_ascent(px) - font.get_descent(px)) * 0.5 - 1.0)
	c.draw_string(font, where, Career.rank_letter(rank), HORIZONTAL_ALIGNMENT_CENTER, radius * 2, px, tint)
	for n: int in rank + 1:
		var angle := PI * 0.5 + (float(n) - rank * 0.5) * 0.31
		c.draw_circle(at + Vector2.from_angle(angle) * radius * 0.7, maxf(1.0, radius * 0.047), tint, true, -1, true)


static func fold(c: Control) -> void:
	var x := (Paper.SHELF.end.x + Paper.DETAILS.position.x) * 0.5
	var top := Paper.FRAME.position.y + 3.0
	var bottom := Paper.FRAME.end.y - 3.0
	for side: int in [-1, 1]:
		var d := Vector2(side * 22.0, 0)
		var a := Vector2(x, top)
		var b := Vector2(x, bottom)
		var shadow := Color("77532a26" if side < 0 else "77532a15")
		var edge := Color(shadow, 0)
		c.draw_polygon(PackedVector2Array([a, a + d, b + d, b]), PackedColorArray([shadow, edge, edge, shadow]))
	c.draw_line(Vector2(x + 1, top), Vector2(x + 1, bottom), Color("fffff8"), 1.8)
	for y: float in [160.0, 340.0, 520.0]:
		for end: float in [y, y + 50.0]:
			c.draw_circle(Vector2(x, end), 2.6, Color("906e44"), true, -1, true)
		c.draw_line(Vector2(x, y), Vector2(x, y + 50), BINDING, 2.0, true)


static func photo(c: Control, r: Rect2, texture: Texture2D, permanent: bool) -> void:
	var tone := BINDING if permanent else COPPER
	c.draw_style_box(Paper.frame(Color("f9edd2"), Paper.RULE, 0, 0, 7, 2), r)
	var area := r.grow(-8.0)
	c.draw_rect(area, Color("e1eee0") if permanent else Color("f3dfc4"))
	if texture != null and texture.get_width() > 0 and texture.get_height() > 0:
		var extent := texture.get_size()
		var factor := maxf(area.size.x / extent.x, area.size.y / extent.y)
		var crop := area.size / factor
		var excess := extent - crop
		# Bias a tall portrait toward the eyes. Preserve the source aspect.
		c.draw_texture_rect_region(texture, area, Rect2(excess * Vector2(0.5, 0.18), crop))
	else:
		gate(c, r.get_center(), 57.0, Color(tone, 0.40))
	for side: int in [-1, 1]:
		for vertical: int in [-1, 1]:
			var corner := r.get_center() + (r.size * 0.5 - Vector2.ONE * 3.0) * Vector2(side, vertical)
			var points := PackedVector2Array([corner, corner - Vector2(side * 22, 0), corner - Vector2(0, vertical * 22)])
			c.draw_colored_polygon(points, tone)
			c.draw_line(points[1], points[2], BRASS, 2.0, true)


static func plate(c: Control, r: Rect2, permanent: bool) -> void:
	var tone := BINDING if permanent else COPPER
	c.draw_style_box(Paper.frame(tone, tone.darkened(0.2), 0, 0, 15, 2), r)
	for side: int in [-1, 1]:
		var stud := r.get_center() + Vector2(side * (r.size.x * 0.5 - 12.0), 0)
		c.draw_circle(stud, 3.5, BRASS, true, -1, true)
		c.draw_circle(stud + Vector2(-0.8, -0.8), 1.6, LIGHT, true, -1, true)
	var centre := r.position + Vector2(53, r.size.y * 0.5)
	gate(c, centre, 27.0, LIGHT)
	for j: int in 5:
		var line := PackedVector2Array()
		for i: int in 51:
			var phase := i * PI / 25.0
			line.append(r.position + Vector2(r.size.x - 139 + 2.35 * i,
				r.size.y * 0.5 + (j - 2) * 6 + 9 * sin(phase + j * 0.6)))
		c.draw_polyline(line, Color(LIGHT, 0.28), 1.4, true)
