# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local coordinates of the held wheel. The tabs are drawn on the wheel
## itself and never register a second pointer or a global input action.
const Ring = preload("../action_ring.gd")
const Paper = Ring.Paper
const Drill = preload("drill.gd")
const L = Ring.L
var _highest := INF


# Match Ring.paint's transform, outer shadow and 94-wide sector arc.
static func zoom(view: Vector2) -> float:
	return clampf(minf(view.x / 900., view.y / 720.), .55, 1.46)


static func sector(view: Vector2, point: Vector2, count: int) -> int:
	var offset := (point - view * .5) / zoom(view)
	if not offset.is_finite() or absf(offset.length() - 151.) > 47.:
		return -1
	var index := Ring.sector(offset, count)
	if index < 0 or absf(angle_difference(index * TAU / count, offset.angle() + PI * .5)) > PI / count - .017:
		return -1
	return index


static func area(view: Vector2, count: int, index: int) -> Rect2:
	var span := minf(view.x - 24., count * (96. + Paper.TAB_GAP) - Paper.TAB_GAP)
	var top := view.y * .5 - 214. * zoom(view) - Paper.TAB_HEIGHT - 2. * Paper.TAB_GAP
	var origin := Vector2((view.x - span) * .5, maxf(4., top)).round()
	return Paper.tab_area(origin, span, count, index)


static func hit(view: Vector2, pages: Array, point: Vector2) -> int:
	for i in pages.size():
		if area(view, pages.size(), i).has_point(point):
			return pages[i]
	return -1


func drag(view: Vector2, pages: Array, point: Vector2) -> int:
	# Slide along the row to browse. On the way down to a sector, keep
	# the chosen tab even if the diagonal clips a neighbour's lower edge.
	var row := area(view, pages.size(), 0)
	if point.y < row.position.y or point.y >= row.end.y:
		_highest = INF
		return -1
	var id := hit(view, pages, point)
	if id < 0 or point.y > _highest + Paper.TAB_GAP:
		return -1
	_highest = minf(_highest, point.y)
	return id


static func paint(c: Control, pages: Array, page: int) -> void:
	for i in pages.size():
		var id: int = pages[i]
		var box := area(c.size, pages.size(), i)
		var ink := Paper.tab_pill(c, box, page == id)
		var label := str(id + 1)
		if id == Drill.RACKS.size():
			label = "B"
		elif id == Drill.PERSONAL:
			label = L.t("My gear", "wheel-tabs")
		Paper.print_at(c, box.position + Vector2(6, 30), label, box.size.x - 12., 19, ink, HORIZONTAL_ALIGNMENT_CENTER)


static func copy_note(c: Control) -> void:
	# Ring.paint ends its changing release/cancel legend at 223 + 36.
	var text := L.t("Your modules · Separate training ammo", "wheel-tabs")
	var width := minf(c.size.x - 24., Paper.face().get_string_size(text,0,-1,16).x + 32.)
	var y := c.size.y * .5 + 259. * zoom(c.size) + Paper.TAB_GAP
	var box := Rect2(roundf((c.size.x - width) * .5), roundf(y), width, 32.)
	Paper.pill(c, box, Paper.CREAM, Paper.LINE, 1)
	Paper.print_at(c, box.position + Vector2(8, 22), text, width - 16., 16, Paper.INK, HORIZONTAL_ALIGNMENT_CENTER)
