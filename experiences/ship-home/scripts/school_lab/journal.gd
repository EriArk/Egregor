# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One non-tradeable sample sleeve. The two local receipts ARE the inventory
## transitions. A server lesson id alone cannot reconstruct a physical item.
const Language = preload("../game_language.gd")
const Guide = preload("../academy_day/guide.gd")
const SAMPLE := "academy/loose-glass"
const ENTRIES := {
	"scan": "The loose glass has no current.",
	"source": "The second glass feeds the lamp.",
	"mark": "I marked the power feed on the map.",
	"collect": "I put the loose glass in its sleeve.",
	"handoff": "Fenlo accepted the results.",
	"guide": "I took Nevi up on that lesson by the water.",
	"channel": "A drop of mana set the water moving.",
	"release": "I stopped the flow with mana left.",
	"wand": "Nevi fitted my first wand.",
	"effect": "My spell opened the basin.",
	"weave": "My spell discharged the Prism mark."
}


static func t(line: String) -> String:
	return Language.t(line, "school-lab")


static func carried(course) -> bool:
	return course != null and course.completed("collect") and course.witnessed("collect") == "loose_taken" \
			and (not course.completed("handoff") or course.witnessed("handoff") == "data_received")


static func sample(course) -> Dictionary:
	if not carried(course):
		return {}
	var note := "Keep the glass. Fenlo has the reading." if course.completed("handoff") \
			else "Use Fenlo’s tray to send the reading or return the glass."
	return {"id": SAMPLE, "name": t("Glass sample"), "group": "Samples",
		"category": "Materials", "units": 1, "note": t(note), "slot": 0}


static func notes(course) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if course == null:
		return rows
	for id: String in ENTRIES:
		if not course.completed(id):
			continue
		var line: String = ENTRIES[id]
		if id == "handoff":
			match course.witnessed(id):
				"sample_received": line = "I returned the glass to Fenlo."
				"data_received":
					line = "I sent the reading and kept the glass." if carried(course) else "Reading sent to Fenlo."
		var step: Dictionary = course.lesson(id)
		rows.append({"id": id, "place": step.place, "title": step.title, "text": t(line)})
	return rows


# The existing Journal can show a partial record as soon as there is
# something to report. History rows have no job, reward, tracking or replay.
static func append_pages(book, course) -> void:
	if not book.archive or not course:
		return
	var records := notes(course)
	for place: String in ["lab", "magic"]:
		var key := "academy/notes/" + place
		var steps: Array = []
		for record: Dictionary in records:
			if record.place == place:
				steps.append([record.text, true])
		if steps.is_empty() or book.pages.any(func(row): return row.key == key):
			continue
		var chapter: Dictionary = course.lesson("scan" if place == "lab" else "guide")
		# The archive covers both field goals, even after the scan is done.
		var title: String = Guide.text(Guide.CHAPTERS.field) if place == "lab" else chapter.title
		var next: Dictionary = course.magic_step() if place == "magic" else course.current_at("lab")
		# current_at falls back to the itinerary once this room is complete.
		if place == "lab" and next.get("id") not in ["scan", "handoff"]:
			next = {}
		var tip: String = next.get("hint", steps.back()[0])
		var page: Dictionary = book.Entries.entry(key, title, "boarding", -1, 0, tip, steps)
		page.endpoint = chapter.landmark
		book.pages.append(page)


# Same cut and three trapped flecks as Fenlo's unconnected glass. Use a
# scalable inventory drawing so this item needs neither an import nor storage.
class SampleTile extends Control:
	func _draw() -> void:
		var unit := minf(size.x, size.y) / 100.
		if unit <= 0.:
			return
		draw_set_transform(size * .5, -.17, Vector2.ONE * unit)
		var rim := PackedVector2Array([Vector2(-16,-40), Vector2(16,-40), Vector2(27,-24),
			Vector2(27,24), Vector2(16,40), Vector2(-16,40), Vector2(-27,24), Vector2(-27,-24)])
		var ink := Color("193754")
		draw_colored_polygon(rim, Color("75d9cc"))
		for i in 8:
			var a := rim[i]
			var b := rim[(i + 1) % 8]
			draw_colored_polygon(PackedVector2Array([a, b, b * .81, a * .81]),
					Color("c2fff5") if i in [0, 1, 7] else Color("27969c"))
		rim.append(rim[0])
		draw_polyline(rim, ink, 3., true)
		for p: Vector2 in [Vector2(-12,-14), Vector2(12,-4), Vector2(6,17)]:
			draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 7., p + Vector2.RIGHT * 3.,
				p + Vector2.DOWN * 6., p + Vector2.LEFT * 3.]), Color("ffe6a6"))
		draw_line(Vector2(-16,-4), Vector2(-16,12), Color("e3fff9"), 3., true)
		draw_rect(Rect2(-30,24,60,13), Color("ffbd69"))
		draw_rect(Rect2(-30,24,60,13), ink, false, 3.)
		draw_circle(Vector2(19,30), 2.5, ink)


static func sample_art(at: Rect2, parent: Control) -> Control:
	var tile := SampleTile.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tile)
	tile.position = at.position
	tile.size = at.size
	return tile
