# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bounded, current-campaign representation only. Reconstruct in isolation.
## No read error, foreign owner or incomplete record is interpreted as a new kit.
const Catalog = preload("catalog.gd")
const Bench = preload("bench.gd")
const VERSION := 2
const MAX_ITEMS := 96
const MAX_PARTS := 64
const MAX_ORDER := 2147483646
const FIELDS := [
	"id", "sku", "source", "grip", "sheath", "color", "finish", "engraving",
	"ammo", "reserve", "heat", "hot", "condition"
]
const PART_FIELDS := ["id", "sku", "source", "mounted"]


static func valid_owner(owner: String) -> bool:
	if owner.is_empty() or owner.length() > 128 or owner.to_lower() in ["guest", "player-"]:
		return false
	for i in owner.length():
		var code := owner.unicode_at(i)
		if code <= 32 or code == 127: return false
	return owner.strip_edges() == owner


# Keep the wand and field equipment deliverable even with a full rack.
static func reserved(items: Dictionary) -> int:
	var count := 0 if items.has("ship-field-wand") else 1
	for sku: String in Catalog.STARTERS:
		if not items.has("ship-field-" + sku):
			count += 1
	return count


static func pack(owner: String, order: int, items: Dictionary, parts: Dictionary,
		plans: Array, wall: Array, personal: Dictionary) -> Dictionary:
	var data := {
		"v":VERSION, "owner":owner, "order":order, "items":[], "parts":[],
		"plans":plans.duplicate(), "wall":wall.duplicate(), "reserved":reserved(items),
		"slots":personal.slots.duplicate(), "pair":personal.pair.duplicate()
	}
	for entry: Dictionary in items.values():
		var row: Array = []
		for field: String in FIELDS: row.append(entry[field])
		data.items.append(row)
	for part: Dictionary in parts.values():
		data.parts.append([part.id, part.sku, part.source, part.mounted])
	return data


static func _number(value: Variant, limit: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 and value <= limit


static func _count(value: Variant, limit: int) -> bool:
	return _number(value, limit) and int(value) == value


static func _row(values: Variant, keys: Array, strings: int) -> Dictionary:
	if not values is Array or values.size() != keys.size(): return {}
	var row: Dictionary = {}
	for i in keys.size():
		var field: Variant = values[i]
		if i < strings and (not field is String or field.length() > 48): return {}
		row[keys[i]] = field
	return row


static func _serial(entry: Dictionary, prefix: String, order: int, used: Dictionary) -> bool:
	var id: String = entry.id
	if not id.begins_with(prefix): return false
	var digits := id.trim_prefix(prefix)
	if digits.length() > 10 or not digits.is_valid_int(): return false
	var index := digits.to_int()
	if index <= 0 or index > order or str(index) != digits or used.has(index): return false
	used[index] = true
	return true


static func _valid_item(entry: Dictionary, order: int, used: Dictionary, plans: Array) -> bool:
	var sku: String = entry.sku
	match entry.source:
		"starter":
			if sku not in Catalog.STARTERS or entry.id != "ship-field-" + sku: return false
		"course":
			if sku != "wand" or entry.id != "ship-field-wand": return false
		"buy", "craft", "order":
			if sku not in Catalog.IDS or sku == "hands": return false
			if entry.source == "craft" and sku not in plans: return false
			if not _serial(entry, "arm-", order, used): return false
		_: return false
	var style: Dictionary = {}
	for key: String in Bench.STYLE: style[key] = entry[key]
	if not Bench.valid_style(sku, style): return false
	var p := Catalog.profile(sku)
	if not _count(entry.ammo, p.capacity) or not _count(entry.reserve, Bench.reserve_limit(sku)):
		return false
	if not _number(entry.heat, 100) or not entry.hot is bool: return false
	if (p.heat == 0.0 and entry.heat != 0.0) or (entry.hot and entry.heat <= 35.0): return false
	if not entry.hot and entry.heat >= 100.0: return false
	if not _count(entry.condition, Bench.MAX_CONDITION): return false
	entry.ammo = int(entry.ammo)
	entry.reserve = int(entry.reserve)
	entry.heat = float(entry.heat)
	entry.condition = int(entry.condition)
	return true


static func unpack(data: Variant, owner: String) -> Dictionary:
	if not valid_owner(owner) or not data is Dictionary: return {}
	if not data.get("owner") is String or data.owner != owner: return {}
	if not _count(data.get("v"), VERSION) or int(data.v) not in [1,VERSION]: return {}
	if data.size() != (9 if int(data.v) == 1 else 10): return {}
	if not _count(data.get("order"), MAX_ORDER): return {}
	for key: String in ["items", "parts", "plans", "slots", "pair", "wall"]:
		if not data.get(key) is Array: return {}
	if data.items.size() > MAX_ITEMS or data.parts.size() > MAX_PARTS or data.wall.size() > MAX_ITEMS:
		return {}
	if data.slots.size() != 8 or data.pair.size() != 2 or data.plans.size() > Catalog.IDS.size() + Catalog.MODS.size():
		return {}
	var order := int(data.order)
	var plans: Array = []
	for sku in data.plans:
		if not sku is String or sku in plans or Bench.product(sku).is_empty(): return {}
		plans.append(sku)
	var used: Dictionary = {}
	var items: Dictionary = {}
	for row in data.items:
		var entry := _row(row, FIELDS, 8)
		if entry.is_empty() or items.has(entry.id) or not _valid_item(entry, order, used, plans): return {}
		items[entry.id] = entry
	if int(data.v) == 1:
		for sku: String in Catalog.STARTERS:
			if not items.has("ship-field-" + sku): return {}
	elif not _count(data.get("reserved"), 1 + Catalog.STARTERS.size()) or int(data.reserved) != reserved(items):
		return {}
	if items.size() + reserved(items) > MAX_ITEMS: return {}
	var parts: Dictionary = {}
	var by_target: Dictionary = {}
	for row in data.parts:
		var part := _row(row, PART_FIELDS, 4)
		if part.is_empty() or part.sku not in Catalog.MODS or not _serial(part, "part-", order, used):
			return {}
		if part.source not in ["buy", "craft", "order", "mod"]: return {}
		if part.source == "craft" and part.sku not in plans: return {}
		var id: String = part.mounted
		if not id.is_empty():
			if not items.has(id): return {}
			var mounted: Array = by_target.get(id, [])
			mounted.append(part.sku)
			if Catalog.profile(items[id].sku, mounted) == null: return {}
			by_target[id] = mounted
		parts[part.id] = part
	if order < used.size() + plans.size(): return {}
	var wall: Array = []
	for id in data.wall:
		if not id is String or not items.has(id) or id in wall: return {}
		wall.append(id)
	var slots: Array = []
	for id in data.slots:
		if not id is String: return {}
		if id != "" and (not items.has(id) or id in wall or id in slots): return {}
		slots.append(id)
	var pair: Array = []
	for id in data.pair:
		if not id is String or id in pair or id in wall: return {}
		if id != "hands" and not items.has(id) and not (id == "" and pair.size() == 1):
			return {}
		pair.append(id)
	return {
		"items":items, "parts":parts, "plans":plans, "order":order,
		"wall":wall, "personal":{"slots":slots, "pair":pair}
	}
