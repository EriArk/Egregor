# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same 1280 × 720 geometry handles paint, pointer, touch and scrolling.
## Public counters use the shop spread. In-character replies leave space for
## the speaker and the shared speech bubble.
const Paper = preload("res://scripts/world_paper.gd")
const PIECE_BACK := Rect2(805., 632., 414., 56.)
const UP := -100
const DOWN := -101
const PITCH := 60.
const HEIGHT := 54.
const X := 748.
const WIDTH := 508.
const INSET := 16.
const FOOT := 78.
const HEAD := 62.
const STEP := 54.
var bounds := Rect2()
var note := Rect2()
var up := Rect2()
var down := Rect2()
var first := 0
var capacity := 0
var _rows: Array = []
var _piece := false
var _confirm := false
var _pinned := false
var spread := false
var preview := 0


func clear() -> void:
	_rows = []
	first = 0
	preview = 0
	spread = false


func arrange(rows: Array, cursor: int, talking: bool, confirm: bool, piece: bool, counter := false) -> void:
	var use_spread := counter and not talking and not piece and not rows.is_empty()
	if not is_same(rows, _rows) or _piece != piece or _confirm != confirm or spread != use_spread:
		first = 0
		preview = 0
	spread = use_spread
	_rows = rows
	_piece = piece
	_confirm = confirm
	up = Rect2()
	down = Rect2()
	_pinned = false
	if piece or rows.is_empty():
		bounds = Rect2()
		note = Rect2()
		capacity = 0
		return
	if spread:
		# Always show the terms of the selected row, including while travelling
		# over Back. A hover cannot turn an old offer into a different order.
		bounds = Paper.FRAME.merge(Paper.HEADER)
		note = Rect2(Paper.DESCRIPTION.position.x, 342., Paper.DESCRIPTION.size.x, 146.) if confirm else Paper.DESCRIPTION
		_pinned = not confirm and rows.back()[0] == "close"
		capacity = mini(rows.size() - int(_pinned), 3)
		if confirm:
			preview = rows.size() - 1
			return
		if not _pinned or cursor < rows.size() - 1:
			preview = cursor
			first = clampi(first, maxi(0, cursor - capacity + 1), mini(cursor, limit()))
		if limit() > 0:
			var slot := Paper.list_area(0)
			up = Rect2(slot.end.x - STEP, slot.position.y, STEP, HEIGHT)
			down = Rect2(up.position.x, Paper.CATALOGUE.end.y - HEIGHT, STEP, HEIGHT)
		return
	var bottom := 464. if talking else 696.
	var count := mini(5 if talking else 9, rows.size())
	# On confirmation the positive action occupies the former help strip.
	# No selectable row in the parent menu can issue a second tap there.
	var height := 292. if confirm else HEAD + PITCH * count + FOOT
	bounds = Rect2(X, bottom - height, WIDTH, height)
	note = Rect2(X + INSET, bottom - (210. if confirm else 72.), WIDTH - INSET * 2., 56.)
	_pinned = rows.size() > count and rows.back()[0] == "close"
	capacity = count - int(_pinned)
	first = clampi(first, 0, limit())
	if not _pinned or cursor != rows.size() - 1:
		# Keep hover stable. Move the window only at an edge, not every time
		# the player points at a row or switches between pad and mouse.
		if cursor < first:
			first = maxi(cursor, 0)
		elif cursor >= first + capacity:
			first = mini(limit(), cursor - capacity + 1)
	if limit() > 0:
		up = Rect2(bounds.end.x - INSET - STEP, bounds.position.y + HEAD, STEP, HEIGHT)
		down = Rect2(up.position + Vector2.DOWN * (capacity - 1) * PITCH, up.size)


func limit() -> int:
	return maxi(0, _rows.size() - capacity - int(_pinned)) if not _piece else 0


func area(i: int) -> Rect2:
	if i < 0 or i >= _rows.size():
		return Rect2()
	if _piece:
		return PIECE_BACK if i == 0 else Rect2()
	if spread:
		if _confirm:
			return Paper.BACK_HIT if i == 0 else Paper.DECISION
		if _pinned and i == _rows.size() - 1:
			return Paper.BACK_HIT
		var cell := Paper.list_area(i - first)
		if i - first >= capacity or not cell.has_area():return Rect2()
		if limit() > 0:cell.size.x -= STEP + Paper.TAB_GAP
		return cell
	var slot := i - first
	if _pinned and i == _rows.size() - 1:
		slot = capacity
	elif slot < 0 or slot >= capacity:
		return Rect2()
	var y := bounds.position.y + HEAD + slot * PITCH
	if _confirm:
		y = bounds.end.y - (138. if i == 0 else 72.)
	var w := WIDTH - INSET * 2. - (STEP + 8. if limit() > 0 and slot < capacity else 0.)
	return Rect2(X + INSET, y, w, HEIGHT)


func hit(point: Vector2) -> int:
	if first > 0 and up.has_point(point):
		return UP
	if first < limit() and down.has_point(point):
		return DOWN
	if _piece:
		return 0 if PIECE_BACK.has_point(point) else -1
	for i in range(first, first + capacity):
		if area(i).has_point(point):
			return i
	if _pinned and area(_rows.size() - 1).has_point(point):
		return _rows.size() - 1
	return -1


func scroll(direction: int) -> int:
	first = clampi(first + direction, 0, limit())
	return first if direction < 0 else first + capacity - 1


func paint_scroll(c: Control, hover: int) -> void:
	if limit() <= 0:
		return
	for key: int in [UP, DOWN]:
		var r := up if key == UP else down
		var enabled := first > 0 if key == UP else first < limit()
		Paper.row(c, r, enabled and hover == key, not enabled)
		var at := r.get_center()
		var offset := Vector2.DOWN * (-5. if key == UP else 5.)
		c.draw_polyline(PackedVector2Array([at + Vector2.LEFT * 10. - offset, at + offset,
				at + Vector2.RIGHT * 10. - offset]), Paper.HEAD if enabled else Paper.MUTED, 3., true)
	var track := Rect2(up.get_center().x - 4., up.end.y + 10., 8., down.position.y - up.end.y - 20.)
	Paper.pill(c, track, Paper.PAPER)
	var h := track.size.y * capacity / float(limit() + capacity)
	var y := track.position.y + (track.size.y - h) * first / limit()
	Paper.pill(c, Rect2(track.position.x, y, track.size.x, h), Paper.SEA)


# Prefer two readable lines to a single line of tiny type. Measure the same
# face and weight used for drawing, including the locale's CJK fallback.
static func words(c: Control, box: Rect2, text: String, px: int, ink: Color,
		weight := 900, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := Paper.face(weight)
	if font.get_string_size(text, align, -1, px).x <= box.size.x:
		var baseline := box.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * .5
		Paper.print_at(c, Vector2(box.position.x, roundf(baseline)), text, box.size.x, px, ink, align, weight)
		return
	while px > 14 and font.get_multiline_string_size(text, align, box.size.x, px).y > box.size.y:
		px -= 1
	var height := font.get_multiline_string_size(text, align, box.size.x, px).y
	box.position.y += maxf(0., floorf((box.size.y - height) * .5))
	Paper.lines(c, box, text, px, ink, weight, align)


static func symbol(action: String) -> String:
	match action:
		"close", "water_back", "shift_counter", "sky_back", "tide_rethink", "meal_return":
			return "back"
		"escort", "land", "guest_go", "request", "guest_meet", "guest_invite":
			return "friends"
		"charter", "ride", "tram", "load", "kit_pay", "sky_call":
			return "ticket"
		"collect", "unload", "consign", "kit_load", "kit_deliver":
			return "cargo"
		"trade", "workshop_trade", "guest_trade", "quay_trade":
			return "market"
		"wait", "kit_wait", "quay_wait":
			return "clock"
		"recover", "guide_ship", "return_pad":
			return "ship"
		"leave", "exit_sign", "street", "garden_exit":
			return "exit"
		"survey", "choose_site", "explore", "next":
			return "chart"
	if action.begins_with("guide_") or action.ends_with("_find") or action.ends_with("_show"):
		return "pin"
	if action.begins_with("meal_"):
		return "tea"
	if action == "loader_call" or action.begins_with("shift_"):
		return "work"
	return "next"


static func key(c: Control, prompts, cancel: bool, r: Rect2) -> float:
	if prompts.touch:
		return 0.
	var glyph: String = prompts.glyph("ui_cancel" if cancel else "ui_accept")
	if glyph.is_empty():
		return 0.
	var at := Vector2(r.end.x - 28., r.get_center().y)
	if prompts.gamepad:
		Paper.Icons.pad_button(c, glyph, at, Paper.HEAD, Paper.CREAM)
		return 46.
	var w := clampf(Paper.face().get_string_size(glyph, 0, -1, 16).x + 18., 42., 94.)
	var badge := Rect2(r.end.x - w - 12., at.y - 15., w, 30.)
	Paper.pill(c, badge, Paper.HEAD)
	words(c, badge.grow_individual(-4., 0., -4., 0.), glyph, 16, Paper.CREAM, 900, HORIZONTAL_ALIGNMENT_CENTER)
	return w + 20.


static func choice(c: Control, row: Array, r: Rect2, focused: bool, blocked: bool, caution: bool,
		hover: bool, pressed: bool, prompts) -> void:
	var op: String = row[0]
	var back := op in ["close", "tide_rethink"]
	Paper.row(c, r, focused, blocked, caution)
	if pressed or (hover and not focused):
		var rim := Paper.ROSE if caution else Paper.SEA
		c.draw_style_box(Paper.frame(Color(rim, .12 if pressed else .04), rim, 0, 0, 12, 2), r.grow(-4.))
	var mark := "sos" if blocked else "clear" if caution else symbol(op)
	var tone := Paper.ROSE if blocked or caution else Paper.HEAD
	var at := Vector2(r.position.x + 27., r.get_center().y)
	if focused:
		c.draw_circle(at, 17., tone, true, -1., true)
	Paper.Icons.draw(c, mark, at, 22., Paper.CREAM if focused else tone)
	var gutter := key(c, prompts, back, r) if focused or back else 0.
	var box := Rect2(r.position + Vector2(51., 2.), Vector2(r.size.x - 65. - gutter, r.size.y - 4.))
	words(c, box, row[1], 21, Paper.DARK)
