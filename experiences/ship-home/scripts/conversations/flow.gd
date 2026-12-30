# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Measure translated speech after interpolation. Keep an authored beat
## together when it fits. If it runs over, prefer a complete thought over
## a hard cut at the right edge. Nothing here advances a scene or an answer.
const FLOOR_PX := 23
const BREAKS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
const CLOSERS := "”»’」』】）)\""
const END := ".?!…！？。"
const PAUSE := ",:、，：；;—"


static func shape(line: String, font: Font, px: int, locale: String, width: float) -> TextParagraph:
	var text := TextParagraph.new()
	text.break_flags = BREAKS
	text.width = width
	text.add_string(line, font, px, locale)
	return text


static func _full_stop(source: String, end: int) -> bool:
	if end < source.length() and source[end] not in " \n\t" + CLOSERS: return false
	for prefix in ["Dr.", "Mr.", "Mrs.", "Ms.", "Sr.", "Sr.ª", "Sra.", "Dra.", "Prof.", "т. е.", "напр."]:
		if source.left(end).ends_with(prefix): return false
	return true


static func _break_at(line: String, limit: int, aimed: float) -> int:
	var best := limit
	var score := -INF
	for i in range(limit):
		var mark := line[i]
		var end := i + 1
		var weight := 0.
		if mark == "\n":
			weight = 2.
		elif mark in END:
			if mark == "." and not _full_stop(line, end): continue
			# Keep a punctuation run and its closing quotation mark together.
			if end < line.length() and line[end] in END: continue
			while end < line.length() and line[end] in CLOSERS: end += 1
			if end > limit: continue
			weight = 1.6
		elif mark in PAUSE:
			if mark in ",:" and end < line.length() and line[end].is_valid_int(): continue
			weight = .65
		else:
			continue
		var value := weight - absf(end - aimed) / maxf(aimed, 1.)
		if end < aimed * .48 or line.length() - end < aimed * .32: value -= 2.
		if value > score and value > 0.:
			best = end
			score = value
	return best


static func turns(source: String, font: Font, locale: String, area: Vector2) -> PackedStringArray:
	var result := PackedStringArray()
	var rest := source.strip_edges()
	var capacity := maxi(1, floori(area.y / font.get_height(FLOOR_PX)))
	while not rest.is_empty():
		var text := shape(rest, font, FLOOR_PX, locale, area.x)
		var count := text.get_line_count()
		if count <= capacity:
			result.append(rest)
			break
		# Godot supplies grapheme-safe line ends even for an unspaced name.
		var limit := text.get_line_range(capacity - 1).y
		if limit <= 0 or limit >= rest.length():
			result.append(rest)
			break
		var leaves := ceili(float(count) / capacity)
		var cut := _break_at(rest, limit, float(rest.length()) / leaves)
		result.append(rest.left(cut).strip_edges())
		rest = rest.substr(cut).strip_edges()
	return result
