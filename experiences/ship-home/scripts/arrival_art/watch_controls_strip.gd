# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Keep the middle of the frame clear. Touch and mouse use the same fixed
## targets even when the legend changes family in the middle of a shot.
const P = preload("../world_paper.gd")
const L = preload("../game_language.gd")
enum { QUIETER, LOUDER, TEXT, SKIP }
const LEFT := P.FOOTER.position.x
const TOP := P.FOOTER.end.y - 72.
const TARGETS := [
	Rect2(LEFT, TOP, 74, 72), Rect2(LEFT + 200, TOP, 74, 72),
	Rect2(LEFT + 288, TOP, 310, 72), Rect2(P.FOOTER.end.x - 239, TOP, 239, 72)
]

static func hit(point: Vector2, arrival: bool) -> int:
	for i in range(SKIP if arrival else QUIETER, TARGETS.size()):
		if TARGETS[i].has_point(point):
			return i
	return -1

static func _chip(c: Control, r: Rect2, hot: bool, down: bool) -> void:
	P.pill(c, r.grow_individual(0, -9, 0, -9), P.HEAD if down else P.KEY_SHADE,
			P.HONEY if down else P.CREAM, 3 if hot or down else 0)

static func _action(c: Control, index: int, key: String, pad: bool, words: String,
		hot: int, down: int, ink: Color, locked := false) -> void:
	var r: Rect2 = TARGETS[index]
	_chip(c, r, hot == index and not locked, down == index and not locked)
	var y := r.get_center().y
	var width := 40. if pad or key.length() <= 1 else 76.
	var left := r.position.x + 14.
	if locked or key.is_empty():
		var icon := "next" if index == SKIP else "chat"
		P.Icons.draw(c, "listen_off" if locked else icon, Vector2(left + 20, y), 30, ink)
	elif pad:
		P.Icons.pad_button(c, key, Vector2(left + 20, y), P.CREAM, P.INK)
	else:
		P.pill(c, Rect2(left, y - 17, width, 34), P.CREAM)
		P.print_at(c, Vector2(left, y + 7), key, width, 20, P.HEAD, HORIZONTAL_ALIGNMENT_CENTER)
	left += width + 8.
	P.print_at(c, Vector2(left, y + 8), words, r.end.x - left - 18., 23, ink, HORIZONTAL_ALIGNMENT_CENTER)

static func _volume(c: Control, gain: int, touch: bool, hot: int, down: int) -> void:
	var group: Rect2 = TARGETS[QUIETER].merge(TARGETS[LOUDER])
	var mid := group.get_center()
	_chip(c, group, false, false)
	P.Icons.draw(c, "listen" if gain > 0 else "listen_off", mid + Vector2(-40, 0), 31, P.CREAM)
	P.print_at(c, mid + Vector2(-19, 8), "%d%%" % gain, 78, 23, P.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	for i: int in [QUIETER, LOUDER]:
		var r: Rect2 = TARGETS[i]
		var enabled := gain > 0 if i == QUIETER else gain < 100
		if enabled and (hot == i or down == i):
			_chip(c, r, hot == i, down == i)
		var icon := "back" if i == QUIETER else "next"
		if touch:
			icon = "minus" if i == QUIETER else "plus"
		P.Icons.draw(c, icon, r.get_center(), 30, P.CREAM if enabled else Color(P.CREAM, .45))

static func _caption(c: Control, line: Dictionary) -> void:
	var name_width := ceilf(P.face().get_string_size(line.speaker, 0, -1, 25).x) + 34.
	var width := minf(P.HEADER.size.x, name_width + 42. + ceilf(P.face(800).get_string_size(line.text, 0, -1, 31).x))
	var r := Rect2((P.CANVAS.x - width) * .5, TOP - 78, width, 68)
	P.pill(c, r, P.KEY_SHADE)
	P.print_at(c, r.position + Vector2(10, 43), line.speaker, name_width, 25, P.SUN, HORIZONTAL_ALIGNMENT_CENTER)
	P.print_at(c, r.position + Vector2(name_width + 16, 45), line.text, width - name_width - 42.,
			31, P.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 800)

static func paint(c: Control, prompts, arrival: bool, gain: int, subtitles: bool, forced: bool,
		line: Dictionary, hot: int, down: int, failed: bool) -> void:
	var pad: bool = is_instance_valid(prompts) and prompts.legend_pad()
	var touch: bool = is_instance_valid(prompts) and prompts.touch and not pad
	var accept: String = prompts.menu_key(true) if pad else ("" if touch else "Enter")
	_action(c, SKIP, accept, pad, L.t("Skip", "passage"), hot, down, P.CREAM)
	if arrival:
		return
	_volume(c, gain, touch, hot, down)
	var key: String = prompts.button_name(JOY_BUTTON_X) if pad else ("" if touch else "C")
	var state := L.t("On" if subtitles else "Off", "settings")
	var label := L.t("Subtitles", "watch-controls") + " · " + state
	_action(c, TEXT, key, pad, label, hot, down, P.SOFT if subtitles else P.CREAM, forced)
	if subtitles and not line.is_empty():
		_caption(c, line)
	if failed:
		var message := L.t("Could not save this setting. Check available storage.", "settings")
		P.pill(c, P.HEADER, P.KEY_SHADE)
		P.print_at(c, P.HEADER.position + Vector2(16, 32), message, P.HEADER.size.x - 32, 23,
				P.PEACH, HORIZONTAL_ALIGNMENT_CENTER)
