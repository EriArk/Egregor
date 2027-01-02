# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display copies for a yard order. Its waypoints are suggestions, not proofs.
const L = preload("../game_language.gd")
const Places = preload("../school_map/words.gd")


static func t(source: String) -> String:
	return L.t(source, "ore-words")


static func mineral(order: Dictionary) -> String:
	return L.t(order.steps[0].label, "goods")


static func title(order: Dictionary) -> String:
	return "%s × %d" % [mineral(order), order.units]


static func progress(order: Dictionary, collected: int) -> String:
	return "%s %d/%d" % [mineral(order), collected, order.units]


static func handover(order: Dictionary) -> String:
	return t("Dock at %s for automatic handover and payment.") % Places.port_name(order.port)


static func goal(order: Dictionary) -> String:
	var where := Places.port_name(order.target)
	var task := t("Mine any matching vein on a spacewalk.")
	return where + " · " + title(order) + "\n" + task + " " + handover(order)


static func module_hint() -> String:
	return L.t("Install the compression module at Cargo Hold on the lower deck.", "bridge-words")


static func tools() -> String:
	return t("1 per vein. A Bison with a working sorter collects 2.")


static func result(order: Dictionary) -> String:
	return t("Delivered to the yard · %s") % title(order)


static func cargo(order: Dictionary) -> String:
	return "%s · %s\n%s" % [Places.port_name(order.target), Places.credits(order.fee),
			t("Sealed for %s. Handed over on docking. Cannot be sold.") % Places.port_name(order.port)]


static func journal(order: Dictionary, collected: int, near: bool, outside: bool) -> Dictionary:
	var belt := Places.port_name(order.target)
	var yard := Places.port_name(order.port)
	var full: bool = collected == order.units
	var tip := L.t("Fly to %s", "signal-tales") % belt
	if full:
		tip = L.t("Reel in and return to %s", "signal-tales") % yard if outside else handover(order)
	elif near:
		tip = t("Mine any matching vein on a spacewalk.") if outside else L.t(
				"Stand and choose Stations → Spacewalk.", "station")
	return {"title": t(order.title), "tip": tip, "locked": "" if full else tools(),
			"steps": [[L.t("Reach %s", "signal-tales") % belt, near or collected > 0],
					[progress(order, collected), full], [L.t("Dock at %s", "signal-tales") % yard, false]]}
