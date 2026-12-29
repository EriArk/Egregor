# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A crop of the civil field, then a close view of its selected port system.
## The plot never changes the helm camera, current contact or destination.
const Reading = preload("reading.gd")
const R = Reading.R
const Atlas = Reading.Atlas
const W = Reading.W
const Card = W.Card
const P = Card.Paper
const SKY := Rect2(99, 187, 587, 235)
const PORT := Rect2(99, 437, 587, 157)
const LOCAL := Rect2(112, 449, 235, 133)
const BADGE := Vector2(141, 50)
var targets := {}
var lights := {}
var berths := {}
var stars := PackedVector2Array()
var borders: Array[PackedVector2Array] = []
var path := PackedInt32Array()
var rows := []
var pick := 0
var charts := {}


static func _plane(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func _fit(bounds: Rect2, canvas: Rect2) -> Transform2D:
	var zoom := minf(canvas.size.x / maxf(0.001, bounds.size.x), canvas.size.y / maxf(0.001, bounds.size.y))
	return Transform2D(Vector2.RIGHT * zoom, Vector2.DOWN * zoom, canvas.get_center() - zoom * bounds.get_center())


func clear() -> void:
	targets.clear()
	lights.clear()
	charts.clear()
	berths.clear()
	borders.clear()
	stars.clear()
	rows = []


func prepare(entries: Array, atlas: Atlas) -> void:
	clear()
	rows = entries
	var bounds := Rect2()
	for i: int in rows.size():
		var data: Dictionary = rows[i].packet
		if charts.has(data.sector):
			continue
		var at := _plane(atlas.positions[data.chart])
		bounds = bounds.expand(at) if not charts.is_empty() else Rect2(at, Vector2.ZERO)
		charts[data.sector] = i
	var projection := _fit(bounds, SKY.grow_individual(-167, -32, -167, -32))
	var window := PackedVector2Array([SKY.position, Vector2(SKY.end.x, SKY.position.y),
		SKY.end, Vector2(SKY.position.x, SKY.end.y)])
	for border: PackedVector2Array in atlas.sectors:
		if not border.is_empty():
			borders.append_array(Geometry2D.intersect_polygons(projection * border, window))
	for i: int in atlas.positions.size():
		if atlas.ports.has(i):
			continue
		var point := projection * _plane(atlas.positions[i])
		if SKY.grow(-5).has_point(point):
			stars.append(point)
	var sides := [[], []]
	for sector: int in charts:
		var at := projection * _plane(atlas.positions[Atlas.chart_id(sector)])
		lights[sector] = at
		sides[int(at.x >= SKY.get_center().x)].append(sector)
	for side: int in 2:
		var ids: Array = sides[side]
		ids.sort_custom(func(a: int, b: int): return lights[a].y < lights[b].y)
		var x := SKY.end.x - BADGE.x - 9.0 if side else SKY.position.x + 9.0
		var prev := SKY.position.y + 9.0
		for j: int in ids.size():
			var at: Vector2 = lights[ids[j]]
			var end := SKY.end.y - 9.0 - BADGE.y - (ids.size() - j - 1) * (BADGE.y + 9.0)
			var y := clampf(at.y - BADGE.y * 0.5, prev, end)
			targets["region/" + str(ids[j])] = Rect2(Vector2(x, y), BADGE)
			targets["star/" + str(ids[j])] = Rect2(at - Vector2.ONE * 16, Vector2.ONE * 32)
			prev = y + BADGE.y + 9.0


func select(index: int) -> void:
	pick = index
	for i: int in berths:
		targets.erase("port/" + str(i))
	berths.clear()
	var dest: Dictionary = rows[pick].packet
	path = PackedInt32Array([Reading.Channel.SECTOR])
	path.append_array(PackedInt32Array(dest.path))
	var bounds := Rect2()
	for i: int in rows.size():
		var entry: Dictionary = rows[i].packet
		if entry.sector != dest.sector:
			continue
		var point := _plane(R.atlas_position(entry.sector, R.contact_position(entry.contact, 0.0)))
		bounds = bounds.expand(point) if not berths.is_empty() else Rect2(point, Vector2.ZERO)
		berths[i] = point
	var projection := _fit(bounds, LOCAL.grow(-14))
	for i: int in berths:
		berths[i] = projection * Vector2(berths[i])
	for i: int in berths:
		var p: Vector2 = berths[i]
		var radius := 14.0
		for j: int in berths:
			if i != j:
				var d := (p - Vector2(berths[j])).abs()
				radius = minf(radius, maxf(d.x, d.y) * 0.46)
		targets["port/" + str(i)] = Rect2(p - Vector2.ONE * radius, Vector2.ONE * 2.0 * radius)


func draw(c: Control, state: Dictionary) -> void:
	var row: Dictionary = rows[pick]
	P.page_heading(c, P.CATALOGUE, "chart", W.t("Jump network"))
	c.draw_style_box(P.frame(Color("deefe4"), Color("bcd5ca"), 0, 0, 18), SKY)
	for i: int in borders.size():
		if borders[i].size() < 3:
			continue
		var ink: Color = P.LIGHTS[i % P.LIGHTS.size()]
		c.draw_colored_polygon(borders[i], Color(ink, 0.47))
		c.draw_polyline(borders[i], Color(P.HEAD, 0.15), 1.1, true)
	for star: Vector2 in stars:
		c.draw_circle(star, 2.0, Color("78a395"), true, -1, true)
	for sector: int in lights:
		for other: int in lights:
			if sector < other and R.linked(sector, other):
				c.draw_dashed_line(lights[sector], lights[other], Color("77a392"), 2.8, 6.0)
	for i: int in range(1, path.size()):
		c.draw_line(lights[path[i-1]], lights[path[i]], P.GOLD, 6.0, true)
		c.draw_line(lights[path[i-1]], lights[path[i]], P.SUN, 3.0, true)
	for sector: int in lights:
		var key := "region/" + str(sector)
		var star := "star/" + str(sector)
		var box: Rect2 = targets[key]
		var active: bool = sector == row.packet.sector
		var at: Vector2 = lights[sector]
		var rim := Card.dye(R.TINTS[sector])
		c.draw_line(box.get_center(), at, Color(rim, 0.64), 1.5, true)
		var focused: bool = state.focus == key
		var fill := P.tab_pill(c, box, active, state.hot == key, focused)
		Card.caption(c, box.grow(-7), W.name_of(R.NAMES[sector]), fill, 19)
		c.draw_circle(at, 13 if active else 10, rim, true, -1, true)
		c.draw_circle(at, 8 if active else 6, P.SUN if active else R.TINTS[sector], true, -1, true)
		if sector == Reading.Channel.SECTOR:
			c.draw_circle(at, 3, P.CREAM, true, -1, true)
		if state.focus == star or state.hot == star:
			c.draw_arc(at, 16, 0, TAU, 28, P.HONEY if state.focus == star else rim, 3.0, true)
	c.draw_style_box(P.frame(P.PAPER, P.RULE, 0, 0, 17), PORT)
	var ink := Card.dye(R.TINTS[row.packet.sector])
	for i: int in berths:
		var at: Vector2 = berths[i]
		var key := "port/" + str(i)
		c.draw_circle(at, 6.8, P.CREAM, true, -1, true)
		c.draw_circle(at, 5.0, ink, true, -1, true)
		if state.focus == key or state.hot == key:
			c.draw_arc(at, 12, 0, TAU, 24, P.HONEY if state.focus == key else ink, 3.0, true)
	var p: Vector2 = berths[pick]
	c.draw_circle(p, 7.5, P.SUN, true, -1, true)
	c.draw_arc(p, 8.0, 0, TAU, 22, P.GOLD, 2.5, true)
	c.draw_line(Vector2(358, 456), Vector2(358, 574), P.RULE, 2.0)
	Card.caption(c, Rect2(375, 448, 295, 30), row.measure, ink, 20, HORIZONTAL_ALIGNMENT_LEFT)
	Card.caption(c, Rect2(375, 481, 295, 39), row.title, P.INK, 25, HORIZONTAL_ALIGNMENT_LEFT)
	P.lines(c, Rect2(375, 526, 294, 58), row.route, 18, P.HEAD)
