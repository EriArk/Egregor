# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Pure local Rusk counter rules. Material names match yard_catalog.gd (ship
## salvage, never the workshop account stock). No credits or stock live here.
const Catalog = preload("catalog.gd")
const STYLE := ["grip", "sheath", "color", "finish", "engraving"]
const FINISHES := ["brushed", "matte", "lacquer"]
const PARTS := {
	"balance":[32, {"copper":1, "weave":1}],
	"guard":[38, {"titanium":1, "magnetite":1}],
	"sight":[44, {"quartz":1, "relay":1}],
	"sink":[40, {"coolant":1, "copper":2}],
	"lens":[46, {"quartz":2, "relay":1}],
	"line":[24, {"weave":1, "spares":1}]
}
const MATERIALS := {
	"forge":{"magnetite":2, "copper":1},
	"loom":{"weave":2, "quartz":1},
	"yard":{"titanium":1, "spares":2},
	"light":{"quartz":2, "relay":1, "copper":1}
}
const MAX_CONDITION := 1000


static func grips(sku: String) -> Array:
	if sku in ["bracers", "gauntlets"]:
		return ["cuff", "wrap"]
	return ["plain", "wrap", "inlay"]


static func sheaths(sku: String) -> Array:
	if sku in ["sword", "sabre", "rapier", "katana", "greatsword", "twins", "daggers"]:
		return ["scabbard", "sling"]
	if sku in ["bracers", "gauntlets", "shield"]:
		return ["strap"]
	return ["clip", "sling"]


static func defaults(sku: String) -> Dictionary:
	return {
		"grip":grips(sku)[0], "sheath":sheaths(sku)[0], "color":"9eb6bf",
		"finish":"brushed", "engraving":""
	}


static func valid_engraving(value: String) -> bool:
	if value.length() > 24 or value != value.strip_edges():
		return false
	for i in value.length():
		var c := value.unicode_at(i)
		if c < 32 or (c >= 127 and c <= 159) or (c >= 0x2028 and c <= 0x202e):
			return false
		if (c >= 0x2066 and c <= 0x2069) or c in [60, 62, 91, 93]:
			return false
	return true


static func valid_style(sku: String, options: Dictionary) -> bool:
	if options.size() > STYLE.size():
		return false
	for key in options:
		if not key is String or key not in STYLE or not options[key] is String:
			return false
		var v: String = options[key]
		match key:
			"grip":
				if v not in grips(sku): return false
			"sheath":
				if v not in sheaths(sku): return false
			"finish":
				if v not in FINISHES: return false
			"color":
				if v.length() != 6 or not v.is_valid_hex_number(false): return false
				for ch in v:
					if ch not in "0123456789abcdefABCDEF": return false
			"engraving":
				if not valid_engraving(v): return false
	return true


static func restriction(sku: String) -> String:
	if sku == "pulse": return "cell"
	if sku == "prism": return "suit"
	var p := Catalog.profile(sku)
	return "reserve" if p != null and p.capacity > 0 else "none"


static func reserve_limit(sku: String) -> int:
	if restriction(sku) != "reserve": return 0
	var p := Catalog.profile(sku)
	return maxi(12, 4 * p.capacity)


static func product(sku: String) -> Dictionary:
	if sku in PARTS:
		return {"price":PARTS[sku][0], "materials":PARTS[sku][1].duplicate()}
	if sku not in Catalog.IDS or sku == "hands": return {}
	var p := Catalog.profile(sku)
	var materials: Dictionary = MATERIALS[p.maker].duplicate()
	if p.price >= 150: materials["titanium"] = int(materials.get("titanium", 0)) + 1
	if p.price >= 240: materials["coolant"] = 1
	return {"price":p.price, "materials":materials}


static func offer(kind: String, sku: String, target: Dictionary, options: Dictionary,
		known: bool) -> Dictionary:
	var entry := product(sku)
	var part := sku in Catalog.MODS
	var price := 0
	var materials: Dictionary = {}
	var amount := 0
	match kind:
		"buy", "order", "craft", "blueprint":
			if entry.is_empty() or not target.is_empty(): return {}
			if kind == "blueprint":
				if known or not options.is_empty(): return {}
				price = ceili(entry.price * 0.29)
			else:
				if not options.is_empty() and (part or kind == "buy" or not valid_style(sku, options)):
					return {}
				if kind == "craft" and not known: return {}
				if kind != "buy": materials = entry.materials
				if kind == "buy": price = entry.price
				elif kind == "order": price = ceili(entry.price * 0.32)
		"customize", "mod", "service", "ammo":
			if target.is_empty() or target.sku != sku or target.source == "loan" or part:
				return {}
			if kind == "customize":
				if options.is_empty() or not valid_style(sku, options): return {}
				for key in options:
					if options[key] != target[key]:
						price += 7 if key == "engraving" else 4
				if price == 0: return {}
			elif kind == "mod":
				if options.size() != 1 or not options.get("part") is String: return {}
				var mod_id: String = options.part
				if mod_id not in PARTS or mod_id in target.mods: return {}
				if Catalog.profile(sku, target.mods + [mod_id]) == null: return {}
				price = PARTS[mod_id][0]
			else:
				if not options.is_empty(): return {}
				if kind == "service":
					amount = MAX_CONDITION - int(target.condition)
					if amount <= 0: return {}
					price = maxi(1, ceili(amount * 0.022))
				else:
					amount = reserve_limit(sku) - int(target.reserve)
					if amount <= 0: return {}
					amount = mini(amount, maxi(4, Catalog.profile(sku).capacity))
					price = maxi(1, ceili(amount * 0.45))
		_: return {}
	return {"price":price, "materials":materials, "amount":amount}
