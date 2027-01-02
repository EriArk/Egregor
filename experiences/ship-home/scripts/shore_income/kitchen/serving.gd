# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Lang = preload("../../game_language.gd")


static func t(source: String) -> String:
	return Lang.t(source, "shore-income")


static func buyer(w, row: Dictionary) -> String:
	var name: String = w.R.CONTACTS[row.payer].name
	match row.kind:
		"seat": return t("Cabin seat %d · %s") % [row.chair, name]
		"crew": return Lang.t(w.districts[row.payer].title, "frontier-signs") + " · " + name
	if w.is_yard(row.payer): return t("Shipyard · %s") % name
	var title: String = w.port_service(row.payer).title
	var unit := t("Materials lab") if title == "Materials lab" else Lang.t(title, "dock")
	return unit + " · " + name


static func request(w, row: Dictionary) -> String:
	if row.fee == 0:
		return t("We can’t pay today.") if row.get("short", false) else t("For yourself")
	return t("One for us? %s · %d cr") % [buyer(w, row), row.fee]


static func receipt(row: Dictionary) -> String:
	match row.kind:
		"seat": return t("Thanks, I was hungry! +%d cr") % row.fee
		"crew": return t("That hit the spot! +%d cr") % row.fee
	return t("Lunch for the shift! +%d cr") % row.fee
