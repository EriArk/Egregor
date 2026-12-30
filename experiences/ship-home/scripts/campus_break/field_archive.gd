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
		return _t("One blank in my records — %s. The lab starts a new pair with the sample type turned in least often.") % name
	if counts[first] == counts[order.back()]:
		return _t("I count the same number of each. Shifts and production batches break the tie. Right now %s tops the list.") % name
	return _t("I look for gaps in the records. The lab starts each pair with what it’s received least often. Right now %s comes first.") % name


static func _trip(need: int, samples: int) -> String:
	if samples == 0:
		return _t("Both samples are still to come. Once you file the pair, I’ll check the records to see what’s scarce.")
	if samples == need:
		return _t("You’ve got both samples. Once the lab accepts the pair, we’ll see where the gaps are in my records.")
	return _t("You’ve got %s. That leaves %s. I’ll enter both together once the lab accepts the pair.") % [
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
	var note := _t("Lantern · Filed pairs")
	if active:
		var pair := Copy.pair(e) if e.has("duty") else Copy.samples(need)
		note = _t("Current trip · %s") % pair
	return {
		"counts": counts, "priority": priority, "active": active, "need": need, "samples": samples,
		"title": Copy.t("Echo Orchard · Field survey"),
		"line": _trip(need, samples) if active else _archive(counts, priority),
		"note": note, "labels": labels, "choice": _t("Field records")
	}
