# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Printed within the right-hand card. No additional Controls or hit areas.
const P = preload("../world_paper.gd")
const BOX := Rect2(780, 194, 401, 130)
const Calls = preload("../tidelands/phrases.gd")
const BLUE := Color("286487")


static func _ink(c, at: Vector2, words: String, span := 60.0, tone := P.DARK) -> void:
	P.print_at(c, at + Vector2(-span / 2.0, 6), words, span, 18, tone, HORIZONTAL_ALIGNMENT_CENTER)


static func _key(c, at: Vector2, label: String, tone := P.HEAD) -> void:
	c.draw_circle(at, 13, tone, true, -1, true)
	_ink(c, at, label, 24, P.CREAM)


static func _fit(points: PackedVector2Array, frame: Rect2) -> Transform2D:
	var bounds := Rect2(points[0], Vector2.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	var ratio := minf(frame.size.x / maxf(bounds.size.x, 0.1), frame.size.y / maxf(bounds.size.y, 0.1))
	return Transform2D(0, Vector2.ONE * ratio, 0, frame.get_center() - bounds.get_center() * ratio)


static func draw(c, book, art: Dictionary) -> void:
	var center := BOX.get_center()
	P.card(c, BOX, P.FERN, 18, false)
	if art.has("photo"):
		c.draw_set_transform(BOX.position + Vector2(68, -5), 0, Vector2.ONE * 0.60)
		book.Album.postcard(c, art.photo)
		c.draw_set_transform(Vector2.ZERO)
	elif art.has("rim"):
		var xf := _fit(art.rim, BOX.grow(-10))
		var rim: PackedVector2Array = xf * art.rim
		c.draw_colored_polygon(rim, P.BLUE)
		rim.append(rim[0])
		c.draw_polyline(rim, BLUE, 2.0, true)
		c.draw_circle(xf * art.pad, 6, P.ROSE, true, -1, true)
		c.draw_line(xf.origin - Vector2(4, 0), xf.origin + Vector2(4, 0), P.HEAD, 2)
		c.draw_line(xf.origin - Vector2(0, 4), xf.origin + Vector2(0, 4), P.HEAD, 2)
		var p := BOX.position + Vector2(19, 101)
		c.draw_line(p, p + Vector2(100 * xf.x.x, 0), P.DARK, 4)
		_ink(c, p + Vector2(28, -17), "100 m")
		_ink(c, BOX.position + Vector2(340, 29), "−Z ↑   +X →", 110)
	elif art.has("vector"):
		var v := Vector2(art.vector.x, art.vector.z).normalized()
		var d := center - Vector2(88, 0)
		c.draw_circle(d, 53, BLUE, false, 2.0, true)
		for i in 8:
			var u := Vector2.UP.rotated(TAU * i / 8.0)
			c.draw_line(d + u * 46, d + u * 52, BLUE, 2)
		c.draw_line(d - v * 13, d + v * 41, P.ROSE, 4, true)
		for side in [-1, 1]:
			c.draw_line(d + v * 41, d + v * 26 + v.orthogonal() * 9 * side, P.ROSE, 4, true)
		_ink(c, center + Vector2(71, -18), art.heading, 110, P.ROSE)
		_ink(c, center + Vector2(71, 16), "−Z ↑    +X →", 135)
	elif art.has("levels"):
		var step: float = 310.0 / (art.levels.size() - 1)
		var prior := Vector2.ZERO
		for i in art.levels.size():
			var p := BOX.position + Vector2(44 + i * step, 106.0 - art.levels[i] * 70.0 / art.levels[-1])
			if i:
				var bend := Vector2(p.x, prior.y)
				c.draw_line(prior, bend, P.HEAD, 3.0)
				c.draw_line(bend, p, P.ROSE if i == art.floor else BLUE, 4.0)
			c.draw_circle(p, 5, P.HEAD)
			_ink(c, p - Vector2(0, 18), "%d m" % art.levels[i])
			prior = p
	elif art.has("dig"):
		var points: PackedVector2Array = _fit(art.dig, BOX.grow(-23)) * art.dig
		for i in [1, 2]:
			c.draw_line(points[0], points[i], P.HEAD, 3, true)
			c.draw_line(points[i], points[3], BLUE, 3, true)
			_key(c, points[i], "A" if i == 1 else "B")
		_key(c, points[0], "↑", BLUE)
		_key(c, points[3], "◎", P.ROSE)
		_ink(c, BOX.position + Vector2(52, 35), "+Z ↓", 80)
	elif art.has("trail"):
		var points := PackedVector2Array()
		for p: Vector3 in art.trail:
			points.append(Vector2(-p.z, p.x))
		points = _fit(points, BOX.grow(-22)) * points
		c.draw_polyline(points, BLUE, 4, true)
		_key(c, points[0], "A")
		_key(c, points[art.seam], "B", P.GOLD)
		_key(c, points[-1], "C", BLUE)
	elif art.has("route"):
		c.journey(BOX.grow(-12), art.route[0], art.route[1], BLUE)
	elif art.has("notes") or art.has("lamps"):
		var shell := art.has("notes")
		for i in 3:
			var j: int = art.notes[i] if shell else art.lamps[i]
			var p := center + Vector2(122 * (i - 1), -12)
			if shell:
				Calls.glyph(c, p, j, BLUE)
			else:
				for k in 3:
					var lamp := p + Vector2((k - 1) * 24, -14 if k == 1 else 10)
					c.draw_circle(lamp, 9, BLUE, k == j, -1 if k == j else 2, true)
			_key(c, p + Vector2(0, 46), str(i + 1), P.HEAD)
	elif art.has("cup"):
		var tea: Color = [P.GOLD, P.HEAD, P.ROSE][art.cup]
		c.draw_circle(center + Vector2(43, 0), 17, P.GOLD, false, 6, true)
		c.draw_circle(center, 49, P.CREAM, true, -1, true)
		c.draw_circle(center, 40, tea, true, -1, true)
		c.draw_arc(center, 32, PI, TAU - 1, 20, P.CREAM, 3, true)
