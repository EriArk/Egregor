# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local counter offer. Rebuild the work in serial order on a private
## Loadout. No free-standing inventory grants, rank fields or network payload.
const Loadout = preload("loadout.gd")
const Catalog = Loadout.Catalog
const Bench = Loadout.Bench
const STANDARD := "standard_gear"
const REFIT := "special_equipment"
const DESIGN := "original_design"
const SERVICES := [STANDARD, REFIT, DESIGN]


static func standard(sku: String) -> String:
	return "guard" if Catalog.profile(sku).family == "melee" else "sight"


# Keep everything already fitted. Sustained fire favours cooling, a cold
# weapon gets optics instead. The two suit emitters have their own sockets.
static func missing(thing: Dictionary) -> Array:
	var model := Catalog.profile(thing.sku)
	var wanted := ["balance", "guard"]
	if model.family == "ranged":
		wanted = ["balance", "sink" if model.heat > 0.0 else "sight"]
		if "lens" in model.compatible:
			wanted = ["sight", "lens"]
	var result := []
	for part: String in wanted:
		if part not in thing.mods:
			result.append(part)
	return result


static func quote(gear: Loadout, kind: String, sku: String, id := "", options := {}) -> Dictionary:
	return _build(gear, Loadout.new(), kind, sku, id, options)


static func fulfill(draft: Loadout, offer: Dictionary) -> Dictionary:
	if not offer.get("kind") is String or not offer.get("sku") is String \
			or not offer.get("id") is String or not offer.get("options") is Dictionary:
		return {}
	var work := Loadout.new()
	var checked := _build(draft, work, offer.kind, offer.sku, offer.id, offer.options)
	if checked.is_empty() or checked != offer:
		return {}
	var finished := work.snapshot()
	if not draft.restore(finished, finished.owner):
		return {}
	return {"operation_id": checked.operation_id, "order": checked.order, "kind": checked.kind,
		"sku": checked.sku, "id": checked.product_id, "amount": 1}


static func _line(work: Loadout, bill: Dictionary, kind: String, id := "", options := {}) -> String:
	var line := work.quote(kind, bill.sku, id, options)
	var receipt := work.fulfill(line)
	if receipt.is_empty():
		return ""
	bill.lines.append(line)
	bill.price += line.price
	bill.order = receipt.order
	for key: String in line.materials:
		bill.materials[key] = int(bill.materials.get(key, 0)) + int(line.materials[key])
	return receipt.id


static func _build(gear: Loadout, work: Loadout, kind: String, sku: String, id: String,
		options: Dictionary) -> Dictionary:
	if not gear or gear.in_range() or kind not in SERVICES or sku not in Catalog.IDS or sku == Loadout.FREE:
		return {}
	var data := gear.snapshot()
	if data.is_empty() or not work.restore(data, data.owner):
		return {}
	var original := work.item(id)
	if id != "" and (original.get("sku") != sku or original.on_wall):
		return {}
	var fitted := {}
	var loose := {}
	for part: Dictionary in work.parts():
		if part.mounted == "":
			loose[part.id] = part.sku
		elif part.mounted == id:
			fitted[part.id] = part.sku
	var bill := {"kind": kind, "sku": sku, "id": id, "maker": "smith", "order": data.order,
		"options": options, "price": 0, "materials": {}, "lines": [], "product_id": id}
	# A blank source explicitly buys a new part. Any other value names one
	# particular loose module. Never move a mount or silently substitute a fee.
	var picks := {}
	match kind:
		STANDARD:
			if id != "" or not options.is_empty():
				return {}
			picks[standard(sku)] = ""
			bill.product_id = _line(work, bill, "buy")
		REFIT:
			if id == "" or options.size() != 1 or not options.get("parts") is Dictionary:
				return {}
			picks = options.parts
			var required := missing(original)
			if required.is_empty() or picks.size() != required.size() or not picks.has_all(required):
				return {}
			if original.condition < Bench.MAX_CONDITION and _line(work, bill, "service", id).is_empty():
				return {}
		DESIGN:
			if options.size() != 2 or not options.get("parts") is Dictionary \
					or not options.get("style") is Dictionary or options.style.size() != Bench.STYLE.size() \
					or not Bench.valid_style(sku, options.style) or sku not in work.blueprints():
				return {}
			picks = options.parts
			bill.product_id = _line(work, bill, "craft", "", options.style)
	if bill.product_id == "" or picks.is_empty() or not Catalog.profile(sku, picks.keys()):
		return {}
	# Catalogue order fixes both the displayed lines and the new serials.
	for part: String in Catalog.profile(sku).compatible:
		if not picks.has(part):
			continue
		if not picks[part] is String:
			return {}
		var source: String = picks[part]
		if source == "":
			if _line(work, bill, "mod", bill.product_id, {"part": part}).is_empty():
				return {}
		else:
			if loose.get(source) != part or not work.install(source, bill.product_id):
				return {}
			bill.lines.append({"kind": "install", "sku": part, "part": source,
				"id": bill.product_id, "price": 0})
	if bill.price > 500:
		return {}
	original.erase("heat")
	original.erase("hot")
	bill.options = options.duplicate(true)
	var binding := JSON.stringify([data.owner, data.order, original, fitted, bill], "", true, true)
	bill.operation_id = "arms-" + binding.sha256_text().left(32)
	return bill
