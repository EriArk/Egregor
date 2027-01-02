# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display only. The chart name, contract keys, rooms, cockpit identifiers
## and the English inventory catalogue remain stable across languages.
const L = preload("game_language.gd")


static func t(source: String) -> String:
	return L.t(source, "suit-field")


static func part(source: String) -> String:
	return L.t(source, "devices")


static func item(source: String) -> String:
	return L.t(source, "goods")


static func bay(source: String) -> String:
	if source == "Airlock":
		return L.t(source, "siskin-hull")
	if source in ["Shaft", "Gallery"]:
		return t(source)
	return L.t(source, "captain-notes")


static func seams(plan: Dictionary) -> String:
	var labels := PackedStringArray()
	for sku: String in plan.get("resources", []):
		labels.append(t(sku.capitalize()))
	return " / ".join(labels) if labels.size() else str(plan.get("seams", ""))


static func action(source: String) -> String:
	if source in ["Open splitter", "Send sample"]:
		return part(source)
	return t(source)


static func goal(source: String) -> String:
	if source in ["Iridium", "Osmium", "Palladium"]:
		return L.t(source, "station")
	if source in ["Flight recorder", "Restore power", "Rare minerals", "Missing crew"]:
		return L.t(source, "dock")
	return t(source)
