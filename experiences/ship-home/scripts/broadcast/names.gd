# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same names as the map, cargo desk and trades hall. No world generation,
## pilot-supplied strings, ship names or implicit discovery of nearby places.
const Clips = preload("clipping.gd")
const Director = Clips.Director
const Log = preload("../frontier_log.gd")
const Lang = Log.L
const Trial = Log.Shifts.Trial
const R = Director.R


static func t(source: String) -> String:
	return Lang.t(source, "broadcast")


static func region_name(region: int) -> String:
	if region < 0 or region >= Log.Atlas.size() or region == R.Optical.FRAGMENT:
		return ""
	var sector := Log.Atlas.sector_id(region)
	return R.NAMES[sector] if sector >= 0 else "EG–%04d" % (region + 1)


static func place(region: int, site: Variant) -> String:
	if region_name(region).is_empty():
		return ""
	var sector := Log.Atlas.sector_id(region)
	if sector >= 0:
		if not Director.valid_site(site) or R.CONTACTS[int(site)].sector != sector:
			return ""
		return R.CONTACTS[int(site)].name
	var first := Log.site(region, 0)
	if not Director.whole(site, first, first + Log.SLOTS.length() - 1):
		return ""
	return Log.address(int(site))


static func good(index: Variant) -> String:
	if not Director.whole(index, 0, Director.GOODS.size() - 1):
		return ""
	return Lang.t(Director.GOODS[int(index)].capitalize(), "mission")


static func role(slot: int) -> String:
	if slot < 0 or slot >= Trial.Needs.Roles.size():
		return ""
	return Trial.Jobs.title(Trial.Needs.Roles[slot])


static func credits(value: int) -> String:
	return Lang.t("%d cr", "frontier") % value


# Elapsed Director time, not local time of day. Do not wrap at midnight.
static func clock(at: int) -> String:
	return "T+%02d:%02d:%02d" % [floori(at / 3600.0), floori(at / 60.0) % 60, at % 60]


static func spoken_place(label: String) -> String:
	if not label.begins_with("EG–"):
		return label
	# Keep leading zeroes and the site letter in the reading.
	return "E G " + " ".join(label.substr(3, 4).split("")) + " " + label.right(1)


static func reading(parts: Array) -> String:
	var end := "。" if Lang.current() in ["zh_Hans", "ja"] else ". "
	var lines := PackedStringArray()
	for part: String in parts:
		if not part.is_empty():
			lines.append(part.trim_suffix(".").trim_suffix("。"))
	return (end.join(lines) + end).strip_edges()


static func message(reason: Variant) -> String:
	match reason:
		"": return ""
		"quiet": return t("No reports for this region yet.")
		"unavailable": return t("Check your pilot and region, then refresh.")
		"channel": return t("Choose a news or trade channel.")
		"changed": return t("Report out of date. Refresh the feed.")
		_: return t("Report unavailable. Refresh the feed.")


# Labels are hints only. The host must resolve the original card again.
static func actions(card: Dictionary) -> Dictionary:
	var labels := {}
	var allowed: Variant = card.get("actions")
	if not allowed is Array or allowed.size() > 3:
		return labels
	if card.kind == "freight" and card.status == "open" and "order" in allowed:
		labels.order = t("View order")
	if "journal" in allowed and (card.kind in ["mission", "rescue", "project", "harbour", "settlement", "shift"]
			or (card.kind == "freight" and card.status != "open")):
		labels.journal = Lang.t("Open journal", "devices")
	if "map" in allowed:
		labels.map = Lang.t("Show on map", "atlas")
	return labels
