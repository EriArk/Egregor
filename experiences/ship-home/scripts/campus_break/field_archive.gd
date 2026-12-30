# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Olin reads the lab's filed pairs. Only field_expedition.file updates the archive.
const Copy = preload("../expedition_duty/text.gd")
const Plan = Copy.Plan


static func _t(source: String) -> String:
	return Copy.Lang.t(source, "field-archive")


static func _archive(counts: Array[int], order: Array) -> String:
	var first: int = order[0]
	var name := Copy.site(first).to_lower()
	if counts[first] == 0:
		return _t("See that empty circle? Not one sample yet. That’s our first pick for the next pair, %s. The lab always asks for the rarest one first.") % name
	if counts[first] == counts[order.back()]:
		return _t("Would you look at those numbers. A three-way tie! Now it comes down to the shift and how many batches we’ve run. First up is %s.") % name
	return _t("I run a finger along the figures to see what comes in least often. That’s where the lab starts a pair. At the moment it’s %s.") % name


static func _trip(need: int, samples: int) -> String:
	if samples == 0:
		return _t("I’ve saved a line in my notebook for your pair. Both samples are still out there. Once you file them I’ll count up and see what’s scarce.")
	if samples == need:
		return _t("There’s the pair! I’ll wait till the lab accepts it before I put pen to paper. Then we’ll see what’s still scarce.")
	return _t("Let’s see what you’ve got. %s, good. Still to come — %s. I’ll put both on the same line when the lab takes the pair.") % [
		Copy.samples(samples).to_lower(), Copy.samples(need ^ samples).to_lower()]


static func record(w: Variant) -> Dictionary:
	if w == null:
		return {}
	var e: Dictionary = w.expedition
	var counts: Array[int] = []
	counts.assign(e.get("archive", []))
	if counts.size() != Plan.KEYS.size() or counts.size() - counts.count(0) < 2:
		return {}
	var labels: Array[String] = []
	for i in Plan.KEYS.size():
		labels.append(Copy.sample(i))
	# A change of shift can reorder the list, never the pair already taken.
	var priority := Plan.priority(w)
	var active: bool = e.get("phase", "done") != "done"
	var need := int(e.need) if active else 0
	var samples := int(e.samples) if active else 0
	var note := _t("Lantern · Sample pairs on file")
	if active:
		var pair := Copy.pair(e) if e.has("duty") else Copy.samples(need)
		note = _t("This trip’s pair · %s") % pair
	return {
		"counts": counts, "priority": priority, "active": active, "need": need, "samples": samples,
		"title": Copy.t("Echo Orchard · Field survey"),
		"line": _trip(need, samples) if active else _archive(counts, priority),
		"note": note, "labels": labels, "choice": _t("Field records")
	}
