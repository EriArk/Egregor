# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The practical instruments fit the same paper spread as the appointment.
const P = preload("../world_paper.gd")
const Type = preload("../pilot_card/spread.gd")
const Seal = Type.Seal
const Pages = preload("pages.gd")
const Card = Pages.Card
const Career = Pages.Career
const Practical = preload("practical.gd")
const Retest = Pages.Retest
const Instrument = preload("../repair_instrument.gd")
const L := P.CATALOGUE.position.x
const W := P.CATALOGUE.size.x
const R := P.INSPECTOR.position.x
const D := P.INSPECTOR.size.x
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const BOARD := P.CATALOGUE

var _ui := {}
var _c: Control
# The small-client scenario records overflow from the real font runs.
var elided := PackedStringArray()


static func t(key: String) -> String:
	return Pages.t(key)


func _text(box: Rect2, text: String, px: int, ink := P.INK, lines := 1,
		align := HORIZONTAL_ALIGNMENT_LEFT, weight := 900) -> void:
	if text.is_empty():
		return
	var run := Type.compose(text, box, px, weight, lines)
	if run.elided:
		elided.append(text)
	var font := P.face(weight)
	var h := font.get_height(run.px)
	var y: float = box.get_center().y - run.lines.size() * h * 0.5 + font.get_ascent(run.px)
	for line: String in run.lines:
		_c.draw_string(font, Vector2(box.position.x, roundf(y)), line, align, box.size.x, run.px, ink)
		y += h


func _heading(title: String, icon: String, left: bool, medal := -2, earned := true) -> void:
	var x := L if left else R
	var width := W if left else D
	var at := Vector2(x + 23, P.TITLE_Y)
	if medal >= -1:
		Seal.medal(_c, at, 24, medal, earned)
	elif left:
		P.page_heading(_c, P.CATALOGUE, icon, "")
	else:
		Type._stamp(_c, {"icon": icon}, at, 0)
	_text(Rect2(x + 57, P.TITLE_Y - 31, width - 57, 63), title, 28 if left else 24, P.HEAD,
		1 if left else 2, HORIZONTAL_ALIGNMENT_LEFT, 1000)


func _button(key: String, title: String, primary := false, disabled := false) -> void:
	var rect: Rect2 = _ui.targets[key]
	var tint := P.command(_c, rect, primary, key == _ui.focus, key == _ui.hot,
		key == _ui.pressed, false, disabled)
	_text(rect.grow_individual(-13, 0, -13, 0), title, 23, tint, 1, CENTER, 950)


func _line(x: float, y: float, width: float) -> void:
	_c.draw_line(Vector2(x, y), Vector2(x + width, y), P.RULE, 1.4, true)


static func _rig_key(i: int) -> Rect2:
	var r := P.list_area(i >> 1, 3)
	return Rect2(r.end.x - (229 if i % 2 == 0 else 74), r.position.y + 10, 63, r.size.y - 20)


static func _cell(x: int, y: int, columns: int, rows: int) -> Rect2:
	var step := (BOARD.size + Vector2.ONE * 8) / Vector2(columns, rows)
	var at := BOARD.position + (Vector2(x, y) * step).round()
	var end := BOARD.position + (Vector2(x + 1, y + 1) * step).round()
	return Rect2(at, end - at - Vector2.ONE * 8)


static func exam_targets(bench: Practical) -> Dictionary:
	var result := {"action": P.ACTION, "back": P.BACK_HIT}
	if bench.kind == "route":
		for lane: int in Practical.ROWS:
			result["lane/" + str(lane)] = _cell(bench.next_column(), lane, Practical.COLUMNS, Practical.ROWS)
		if bench.trail.size() > 1:
			result.undo = P.DECISION
	else:
		for i: int in 6:
			result["part/" + str(i)] = _rig_key(i) if bench.kind == "rig" else _cell(i % 3, floori(i / 3.0), 3, 2)
	return result


func _draw_exam(bench: Practical) -> void:
	_heading(Career.career_name(bench.id), Card.SYMBOLS[bench.id], true)
	_heading(bench.progress(), "ticket", false)
	_line(R, 194, D)
	_text(Rect2(R, 197, D, 63), Career.trial_name(bench.id), 23, P.INK, 2)
	_text(Rect2(R, 263, D, 60), bench.goal_text(), 21, P.HEAD, 2)
	match bench.kind:
		"route": _route(bench)
		"rig": _rig(bench)
		"samples": _samples(bench)
	var failed := not bench.error.is_empty()
	_text(Rect2(R, 444, D, 83), bench.error if failed else bench.help(), 20,
		P.ROSE if failed else P.MUTED, 3)
	_button("action", t("Advance") if bench.kind == "route" else t("Check"), true)
	if _ui.targets.has("undo"):
		_button("undo", t("Undo step"))
	else:
		_line(L, 506, W)
		_text(Rect2(L, 510, W, 29), t("Chosen result"), 19, P.MUTED)
		_text(Rect2(L, 541, W, 54), Career.event_name(bench.event), 22, P.HEAD, 2)


func _draw_retest(test: Retest) -> void:
	_heading(t("Rotor stand"), Card.SYMBOLS.engineering, true)
	_heading(t("Detection threshold"), "scan", false)
	var pair := test.speeds()
	for i: int in 2:
		var row := P.list_area(i, 2)
		var marked := test.marked() == i
		var tint := P.GOLD if marked else P.HEAD
		_c.draw_style_box(P.frame(P.PEACH if marked else P.SOFT, P.RULE), row)
		var hub := Vector2(L + 72, row.get_center().y)
		var angle := test.angle(i)
		Instrument.rotor(_c, hub, 46, P.HONEY if marked else Color("86e4cf"), angle)
		# A single index on each rim stays readable between identical blades.
		_c.draw_circle(hub + Vector2.UP.rotated(angle) * 53, 5, tint, true, -1, true)
		var y := row.position.y
		_text(Rect2(L + 144, y + 14, W - 170, 37), t("Port rotor") if i == 0 else t("Starboard rotor"), 23)
		_text(Rect2(L + 144, y + 51, W - 170, 50), t("%d rpm") % roundi(pair[i]), 32, tint)
		var track := Rect2(L + 144, y + 110, W - 170, 10)
		P.pill(_c, track, P.LINE)
		if pair[i] > 0:
			track.size.x *= pair[i] / Retest.RPM.x
			P.pill(_c, track, P.GOLD if marked else P.SEA)
		if marked:
			var tip := Vector2(row.end.x - 51, row.get_center().y + 9)
			_c.draw_polyline(PackedVector2Array([tip + Vector2(-15, -15), tip, tip + Vector2(15, -15)]), tint, 5, true)
		_reading(test, i, Rect2(R, y, D, row.size.y))
	_line(L, P.DESCRIPTION.position.y, W)
	var difference := t("Spinning up…")
	if test.phase() >= 0:
		difference = t("Speed difference · %s") % Pages.percentage((pair.x - pair.y) / pair.x)
	_text(Rect2(L, 510, W, 43), difference, 25, P.HEAD, 1, CENTER)
	_text(Rect2(L, 553, W, 39), t("Each rotor keeps its speed in both runs."), 21, P.MUTED, 1, CENTER)
	if not test.reduced and not test.done():
		Type._meter(_c, Rect2(R, 508, D, 8), test.elapsed / Retest.END)
	_button("action", _ui.verb, true)


func _reading(test: Retest, i: int, box: Rect2) -> void:
	var data: Dictionary = test.readings[i]
	var active := test.phase() == i
	var tone := P.PEACH if data.marked >= 0 else P.FERN
	_c.draw_style_box(P.frame(tone if active else P.PAPER, P.RULE), box)
	var y := box.position.y
	_text(Rect2(R + 17, y + 12, 185, 48), t("Before") if i == 0 else t("Now"), 23, P.HEAD)
	var threshold := String.num(data.threshold, 2)
	if Pages.Visit.Language.current() in ["ru", "es", "pt_BR"]:
		threshold = threshold.replace(".", ",")
	_text(Rect2(R + 205, y + 12, D - 222, 48), threshold + "%", 30, P.INK, 1, RIGHT)
	var cue := t("No slower rotor detected.")
	if data.marked >= 0:
		cue = t("Left rotor · lower tone") if data.marked == 0 else t("Right rotor · lower tone")
	_text(Rect2(R + 17, y + 62, D - 34, 65), cue if test.phase() >= i else "…", 23,
		P.GOLD if data.marked >= 0 and active else P.INK, 2)


func _rig(bench: Practical) -> void:
	var readings := bench.readings(bench.knobs)
	for i: int in 3:
		var r := P.list_area(i, 3)
		_c.draw_style_box(P.row_skin(false, false), r)
		var at := r.position + Vector2(35, r.size.y * 0.5)
		_c.draw_circle(at, 22, P.TONES[i], true, -1, true)
		_text(Rect2(at - Vector2(21, 20), Vector2(42, 40)), "ABC"[i], 24, P.CREAM, 1, CENTER)
		_text(Rect2(r.position + Vector2(70, 7), Vector2(270, 39)), t(Practical.RIGS[bench.id][0][i]), 24)
		for tick: int in 10:
			var filled: bool = tick <= bench.knobs[i]
			var h := 18 if tick == bench.knobs[i] else 10
			P.pill(_c, Rect2(r.position.x + 70 + tick * 26, r.end.y - 27 - h * 0.5, 22, h),
				P.TONES[i] if filled else P.LINE)
		_button("part/" + str(i * 2), "−")
		_button("part/" + str(i * 2 + 1), "+")
		_text(Rect2(r.end.x - 156, r.position.y, 73, r.size.y), str(bench.knobs[i]), 32, P.HEAD, 1, CENTER)
		var y := 324 + i * 39
		_line(R, y, D)
		_text(Rect2(R, y, 143, 38), t(Practical.GAUGES[bench.id][i]), 19, P.TONES[i])
		_text(Rect2(R + 146, y, 112, 38), bench.formula(i), 20, P.INK, 1, CENTER)
		var match_tint := P.HEAD if readings[i] == bench.goal[i] else P.GOLD
		_text(Rect2(R + 260, y, D - 264, 38), "%d  →  %d" % [readings[i], bench.goal[i]],
			24, match_tint, 1, RIGHT, 1000)


func _samples(bench: Practical) -> void:
	for i: int in 6:
		var key := "part/" + str(i)
		var r: Rect2 = _ui.targets[key]
		var mark: bool = bench.chosen[i]
		_c.draw_style_box(P.row_skin(mark or _ui.hot == key, key == _ui.focus), r)
		var at := r.position + Vector2(28, 28)
		_c.draw_circle(at, 16, P.SEA if mark else P.LINE, true, -1, true)
		if mark:
			_c.draw_polyline(PackedVector2Array([at + Vector2(-8, 0), at + Vector2(-2, 7),
				at + Vector2(9, -6)]), P.CREAM, 3, true)
		_text(Rect2(r.end.x - 92, r.position.y + 6, 73, 41), "№ %d" % (i + 1), 23, P.MUTED, 1, RIGHT)
		for axis: int in 2:
			var y := r.position.y + 52 + axis * 39
			_text(Rect2(r.position.x + 18, y, 45, 37), "AB"[axis], 22, P.TONES[axis])
			_text(Rect2(r.end.x - 116, y, 97, 37), str(bench.samples[i][axis]), 26, P.INK, 1, RIGHT)
	for axis: int in 2:
		var y := 327 + axis * 55
		_line(R, y, D)
		var key: String = Practical.SAMPLES[bench.id][axis]
		_text(Rect2(R, y, 247, 52), "AB"[axis] + "  ·  " + t(key), 21, P.TONES[axis])
		var band: Vector2i = bench.limits[axis]
		_text(Rect2(R + 247, y, D - 253, 52), "%d – %d" % [band.x, band.y], 24, P.INK, 1, RIGHT)


func _route(bench: Practical) -> void:
	for x: int in Practical.COLUMNS:
		for lane: int in Practical.ROWS:
			var key := "lane/" + str(lane) if x == bench.next_column() else ""
			var rect := _cell(x, lane, Practical.COLUMNS, Practical.ROWS)
			var blocked: bool = lane in bench.obstacles[x]
			var style := P.row_skin(false, key != "" and key == _ui.focus, blocked)
			if key != "" and not blocked:
				style.bg_color = P.SELECTED if key == _ui.hot else P.FERN
			_c.draw_style_box(style, rect)
			var at := rect.get_center()
			if blocked:
				for d: int in [-1, 1]:
					var leg := Vector2(d * 10, 10)
					_c.draw_line(at - leg, at + leg, Color(P.ROSE, 0.75), 3.0, true)
			elif x == Practical.RELAY:
				Seal.gate(_c, at, 21, P.GOLD)
			elif x in [0, Practical.COLUMNS - 1]:
				P.Icons.draw(_c, "pin", at, 34, P.HEAD)
			else:
				_c.draw_circle(at, 4, P.LINE, true, -1, true)
	var path := PackedVector2Array()
	for i: int in bench.trail.size():
		var x := Practical.COLUMNS - 1 - i if bench.returning() else i
		path.append(_cell(x, bench.trail[i], Practical.COLUMNS, Practical.ROWS).get_center())
	if path.size() > 1:
		_c.draw_polyline(path, Color(Seal.BINDING, 0.85), 5, true)
	var point := path[-1]
	_c.draw_circle(point, 24, P.HEAD, true, -1, true)
	P.Icons.draw(_c, Card.SYMBOLS[bench.id], point, 29, P.CREAM)
	var direction := -1.0 if bench.returning() else 1.0
	_c.draw_colored_polygon(PackedVector2Array([point + Vector2(33 * direction, 0),
		point + Vector2(20 * direction, -9), point + Vector2(20 * direction, 9)]), P.HEAD)
	_line(R, 330, D)
	Seal.gate(_c, Vector2(R + 22, 365), 15, P.GOLD)
	_text(Rect2(R + 52, 341, D - 56, 48), t("Beacon"), 23)
	P.Icons.draw(_c, "pin", Vector2(R + 22, 412), 28, P.HEAD)
	_text(Rect2(R + 52, 389, D - 56, 46), t("Destination"), 23)
