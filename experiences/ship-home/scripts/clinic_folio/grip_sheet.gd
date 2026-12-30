# SPDX-License-Identifier: GPL-3.0-or-later
extends "desk.gd"
## Top view of the handhold rail. Zero is straight ahead. The two small
## scales use the same interval so the crossover is readable on a handheld.
const Grip = Pages.Grip


static func grip_targets() -> Dictionary:
	var mid := P.DESCRIPTION.get_center().y - 32
	return {"back": P.BACK_HIT, "action": P.ACTION, "left": Rect2(L, mid, 92, 64),
		"right": Rect2(L + W - 92, mid, 92, 64)}


static func _degrees(value: float) -> String:
	return "%.1f°" % value


func _draw_grip(grip: Grip) -> void:
	_heading(t("Training crate"), "cargo", true)
	_heading(t("Grip limit"), "scan", false)
	_c.draw_style_box(P.frame(P.SOFT, P.RULE), BOARD)
	var pivot := Vector2(L + 87, BOARD.end.y - 52)
	var radius := 190.0
	var right := pivot + Vector2.RIGHT * radius
	_c.draw_arc(pivot, radius, -PI * 0.5, 0, 46, P.RULE, 10, true)
	for i: int in range(0, 91, 5):
		var n := Vector2.UP.rotated(deg_to_rad(i))
		var major := i % 15 == 0
		_c.draw_line(pivot + n * (radius - (20 if major else 10)), pivot + n * (radius + 4),
			P.HEAD if major else P.MUTED, 3 if major else 1.5, true)
	_c.draw_dashed_line(pivot, pivot + Vector2.UP * radius, P.HEAD, 2.5, 7.0)
	_c.draw_line(pivot, right, P.RULE, 2.0)
	var crate := pivot + grip.direction() * radius
	var caught := grip.caught(1)
	var tint := P.HEAD if caught else (P.ROSE if grip.measured else P.GOLD)
	_c.draw_arc(pivot, 72.0, -PI * .5, -PI * .5 + deg_to_rad(grip.angle * .1), 40, tint, 4.5, true)
	_c.draw_line(pivot, crate, tint, 5, true)
	_c.draw_circle(pivot, 24.0, P.HEAD, true, -1, true)
	_c.draw_colored_polygon(PackedVector2Array([pivot + Vector2(-10,7), pivot + Vector2(0,-13),
		pivot + Vector2(10,7), pivot + Vector2(0,3)]), P.CREAM)
	_c.draw_style_box(P.frame(P.SELECTED if caught else P.PEACH, tint, 0, 0, 12, 3),
		Rect2(crate - Vector2(30, 28), Vector2(60, 56)))
	P.Icons.draw(_c, "cargo", crate, 39, tint)
	var x := L + 338
	var width := W - 358
	_text(Rect2(x, 216, width, 48), t("Angle"), 23, P.MUTED, 1, CENTER)
	_text(Rect2(x, 258, width, 79), _degrees(grip.angle * 0.1), 48, P.HEAD, 1, CENTER, 1000)
	_line(x, 350, width)
	var tip := t("Move the crate to one side. Can you still get a grip on the handle?")
	if grip.measured:
		tip = t("Try a wider angle.") if caught else t("Bring the handle closer to the centre.")
	_text(Rect2(x, 359, width, 100), tip,
		21, P.INK, 4, CENTER)
	_button("left", "←")
	_button("right", "→")
	_text(Rect2(L + 97, 513, W - 194, 73), t("One metre away"), 22, P.HEAD, 2, CENTER)
	for i: int in 2:
		_grip_row(grip, i)
	_button("action", _ui.verb, true)


func _grip_row(grip: Grip, index: int) -> void:
	var data: Dictionary = grip.readings[index]
	var y := BOARD.position.y + 164.0 * index
	var success := grip.caught(index)
	var ink := P.HEAD if not grip.measured or success else P.ROSE
	var fill := P.SOFT if not grip.measured else (P.SELECTED if success else P.PEACH)
	var box := Rect2(R, y, D, 150)
	_c.draw_style_box(P.frame(fill, P.RULE), box)
	var label := t("Now") if index else (t("Before") if grip.before != grip.now else t("Reference"))
	_text(Rect2(R + 17, y + 6, D - 165, 44), label + "  ·  " + Pages.rank(data.rank), 24, P.HEAD)
	_text(Rect2(R + D - 145, y + 6, 128, 44), _degrees(data.degrees), 29, P.INK, 1, RIGHT)
	var track := Rect2(R + 18, y + 68, D - 36, 10)
	var start := minf(minf(72.0, grip.angle * .1), floorf(grip.readings[0].degrees) - 2.0)
	P.pill(_c, track, P.RULE)
	var width := track.size.x * inverse_lerp(start, 90, data.degrees)
	if width > 0:
		P.pill(_c, Rect2(track.position, Vector2(width, 10)), P.SEA)
	var mark := track.position + Vector2(track.size.x * inverse_lerp(start, 90, grip.angle * .1), 5)
	_c.draw_circle(mark, 11, P.CREAM, true, -1, true)
	_c.draw_circle(mark, 7, ink, true, -1, true)
	var result := t("Carrying capacity") + "  " + String.num(data.carry, 1)
	if grip.measured:
		result = t("Handle caught") if success else t("Missed the handle")
	_text(Rect2(R + 18, y + 90, D - 36, 51), result, 23, ink, 2)
