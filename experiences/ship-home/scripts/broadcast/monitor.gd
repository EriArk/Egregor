# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Passive glass for a dedicated instrument surface. The host owns the
## clock, remote, safety gate and profile. There is no input or idle loop.
const Programme = preload("programme.gd")
const Chart = Programme.Chart
const Lang = Programme.Lang
const PAPER := Color("f2f0df")
const MINT := Color("94e5d5")
const BLUE := Color("94d6ff")
const BRASS := Color("ffd389")
const DIM := Color("afc4c4")
const DARK := Color("06151e")
const WIDTH := 600.

signal story_changed(ticket: int)

var _show := Programme.new()
var _painted := 0
var _ticket := 0
var _large := false
var _contrast := false
var _captions := true
var _font: Font
var _bold := FontVariation.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	clip_contents = true
	size = Vector2(WIDTH, 360.)
	resized.connect(_refresh)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if not is_visible_in_tree():
		clear()


func _exit_tree() -> void:
	clear()


func _refresh() -> void:
	queue_redraw()
	# A direct parent is the instrument's own 2D texture. Clear it once on
	# shutdown as well, so a re-used glass cannot show the previous owner.
	var surface := get_parent() as SubViewport
	if surface and surface.render_target_update_mode in [SubViewport.UPDATE_DISABLED, SubViewport.UPDATE_ONCE]:
		surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func _publish() -> void:
	if _painted != _show.frame:
		_painted = _show.frame
		_refresh()
	if _ticket != _show.ticket:
		_ticket = _show.ticket
		story_changed.emit(_ticket)


func clear() -> void:
	_show.clear()
	_publish()


func tune(pilot: String, channel: String) -> bool:
	var ok := _show.tune(pilot, channel)
	_publish()
	return ok


func present(pilot: String, world: Variant, region: int, access: Dictionary,
		expanded := false, step := 0) -> bool:
	if not is_visible_in_tree():
		clear()
		return false
	var ok := _show.present(pilot, world, region, access, expanded, step)
	_publish()
	return ok


func info() -> Dictionary:
	return _show.info()


func reading(pilot: String) -> Dictionary:
	return _show.reading(pilot) if is_visible_in_tree() else {}


func resolve(pilot: String, world: Variant, region: int, access: Dictionary,
		action: String, pressed: int) -> Dictionary:
	if not is_visible_in_tree():
		clear()
		return {"ok": false, "reason": "unavailable"}
	var link := _show.resolve(pilot, world, region, access, action, pressed)
	_publish()
	return link


func accessibility(large_text: bool, high_contrast: bool, captions: bool) -> void:
	if _large == large_text and _contrast == high_contrast and _captions == captions:
		return
	_large = large_text
	_contrast = high_contrast
	_captions = captions
	if not _show.row.is_empty():
		_refresh()


# Each run is measured with the same local face, wrapping and advance it
# will be drawn with. No shared theme or automatic translation of titles.
func _put(runs: Array, text: String, area: Rect2, points: int, ink: Color,
		heavy := false, right := false, wrap := false) -> void:
	var face: Font = _bold if heavy else _font
	var px := points + (4 if _large else 0)
	var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var measured := Vector2.ZERO
	while true:
		if wrap:
			measured = face.get_multiline_string_size(text, align, area.size.x, px)
		else:
			measured = face.get_string_size(text, align, -1, px)
		if px <= 12 or (measured.x <= area.size.x and measured.y <= area.size.y):
			break
		px -= 1
	runs.append({"text": text, "box": area, "face": face, "px": px, "ink": ink,
			"align": align, "wrap": wrap, "measured": measured})


func layout() -> Dictionary:
	var row := _show.row
	if row.is_empty() or _show.language != Lang.current() or size.x <= 0. or size.y <= 0.:
		return {}
	var face := Lang.font_for(_show.language)
	if _font != face:
		_font = face
		_bold.base_font = face
		_bold.fallbacks = face.fallbacks
		_bold.variation_embolden = .6
	var detail := _show.expanded
	var height := 360. if detail else clampf(WIDTH * size.y / size.x, 240., 360.)
	var top := 46. if detail else clampf(height * .16, 44., 56.)
	# At the pilot's viewing distance a fourth band would turn into fine
	# print. The region, full timestamp and position remain in the reader.
	var small := not detail and (height < 280. or size.x < 500.)
	var foot := height if small else height - (42. if detail else 48.)
	var tint := MINT if _show.channel == "news" else BRASS
	var paper := Color.WHITE if _contrast else PAPER
	var soft := Color.WHITE if _contrast else DIM
	var runs := []
	var plate := {"extent": Vector2(WIDTH, height), "runs": runs, "top": top, "foot": foot,
			"paper": paper, "tint": tint, "icon": Rect2(), "strip": Rect2()}
	_put(runs, row.channel, Rect2(63, 3, 280, top - 6), 29 if small else 26, tint, true)
	_put(runs, row.scope, Rect2(350, 3, 228, top - 6), 24 if small else 21, soft, false, true)
	if _show.index < 0:
		_put(runs, row.title, Rect2(26, top + 10, 548, height - top - 22), 36, paper, true, false, true)
		return plate
	var params: Array = row.params
	var caption := _captions and not detail and not params.is_empty()
	var title_bottom := 127. if detail else foot - 49. - (height * .145 if caption else 0.)
	var middle := (top + title_bottom) * .5
	var radius := minf(65., (title_bottom - top - 14.) * .5)
	plate.icon = Rect2(578. - radius * 2, middle - radius, radius * 2, radius * 2)
	_put(runs, row.title, Rect2(22, top + 4, plate.icon.position.x - 38., title_bottom - top - 8.),
			35 if detail else 51, paper, true, false, true)
	_put(runs, row.subtitle, Rect2(22, title_bottom, 556, 40 if detail else 45),
			26 if detail else 31, tint, true)
	if detail:
		var pitch := minf(48., 138. / maxi(1, params.size()))
		var start := 171. + (138. - pitch * params.size()) * .5
		plate.strip = Rect2(0, 170, WIDTH, 141)
		for i in params.size():
			_put(runs, params[i], Rect2(22, start + pitch * i, 556, pitch - 1.),
					25 if i == 0 else 22, paper if i == 0 else soft, i == 0)
	elif caption:
		var start := title_bottom + 45.
		plate.strip = Rect2(0, start, WIDTH, foot - start)
		_put(runs, _show.caption(), Rect2(22, start + 1, 556, foot - start - 2), 29 if small else 26, paper, true)
	if small:
		return plate
	var line := foot + 2.
	_put(runs, row.stamp, Rect2(22, line, 332, height - line - 4), 18, soft)
	_put(runs, row.region, Rect2(362, line, 150, height - line - 4), 18, soft, false, true)
	_put(runs, "%d/%d" % [_show.index + 1, _show.count], Rect2(519, line, 59, height - line - 4), 19, tint, true, true)
	return plate


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK if _contrast else DARK)
	var plate := layout()
	if plate.is_empty():
		return
	var extent: Vector2 = plate.extent
	var zoom := minf(size.x / extent.x, size.y / extent.y)
	draw_set_transform((size - extent * zoom) * .5, 0., Vector2.ONE * zoom)
	var tint: Color = plate.tint
	var top: float = plate.top
	if not _contrast:
		var wash := Color(tint, .105)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(WIDTH, 0), extent, Vector2(0, extent.y)]),
				PackedColorArray([wash, Color.TRANSPARENT, Color.TRANSPARENT, Color.TRANSPARENT]))
	draw_line(Vector2(22, top), Vector2(578, top), Color(tint, .5), 1.5)
	# The two desks are identifiable by silhouette as well as colour.
	if _show.channel == "trade":
		var bar := Vector2(37, top * .5 - 9)
		draw_line(bar - Vector2(15, 0), bar + Vector2(15, 0), tint, 5., true)
		draw_line(bar, bar + Vector2(-4, 21), tint, 6., true)
	else:
		for i in 3:
			var pen := Vector2(23 + (2 - i) * 2, top * .5 + (i - 1) * 8)
			draw_line(pen, pen + Vector2(18 if i == 1 else 27, 0), BLUE if i == 1 else tint, 5., true)
	var icon: Rect2 = plate.icon
	if icon.has_area():
		Chart.paint(self, icon.get_center(), icon.size.x * .5, _show.kind, _show.bearing, tint, plate.paper)
		if plate.foot < extent.y:
			draw_line(Vector2(22, plate.foot), Vector2(578, plate.foot), Color(tint, .38), 1.)
	var strip: Rect2 = plate.strip
	if strip.has_area():
		draw_rect(strip, Color(tint, .035 if _contrast else .09))
		draw_rect(Rect2(0, strip.position.y, 5, strip.size.y), tint)
	for run: Dictionary in plate.runs:
		var box: Rect2 = run.box
		var font: Font = run.face
		var at := box.position + Vector2(0, (box.size.y - run.measured.y) * .5 + font.get_ascent(run.px))
		if run.wrap:
			draw_multiline_string(font, at, run.text, run.align, box.size.x, run.px, -1, run.ink)
		else:
			draw_string(font, at, run.text, run.align, box.size.x, run.px, run.ink)
