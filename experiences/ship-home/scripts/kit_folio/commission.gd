# SPDX-License-Identifier: GPL-3.0-or-later
extends "entries.gd"
## Extras on an existing article or service card. Keep the chosen part IDs
## in the page bookmark, including across a manifest or balance refresh.
const Orders = Binding.Commission
const LABELS := {
	Orders.STANDARD: "E · Standard kit",
	Orders.REFIT: "D · Field overhaul",
	Orders.DESIGN: "S · Original design"
}
const OMIT := "omit"


func _init(binding: Binding) -> void:
	super(binding)


static func duty_text(source: String) -> String:
	return Binding.Language.t(source, "gear-duty")


func heading(page: Dictionary) -> String:
	if page.page == "socket":
		return card(page.field).name
	if page.page == "style" and page.kind in Orders.SERVICES:
		return duty_text(LABELS[page.kind])
	return super.heading(page)


static func preview_item(page: Dictionary) -> Dictionary:
	var thing: Dictionary = page.item.duplicate(true)
	if page.kind == Orders.DESIGN:
		thing = sample(thing.sku)
	if page.kind in [Orders.REFIT, Orders.DESIGN]:
		for part: String in Catalog.profile(thing.sku).compatible:
			if page.picks.has(part) and part not in thing.mods:
				thing.mods.append(part)
		if page.kind == Orders.REFIT:
			thing.condition = Bench.MAX_CONDITION
	thing.merge(page.design, true)
	return thing


func _source_id(sku: String) -> String:
	for part: Dictionary in book.parts:
		if part.sku == sku and part.mounted == "":
			return part.id
	return ""


func _order_link(kind: String, thing: Dictionary) -> Dictionary:
	var refit := kind == Orders.REFIT
	var label := duty_text(LABELS[kind])
	var sub := duty_text("Repair wear and fit missing modules") if refit else t("Uses your own materials")
	if not refit and thing.id != "":
		label = duty_text("S · Make another")
		sub = duty_text("Use %s as a pattern") % title(thing)
	var entry := row(kind, label, sub, thing, "work" if refit else "paint")
	if book.rental:
		return blocked(entry, t("Return the loan kit first."))
	if book.gear_duty[kind] != "":
		return blocked(entry, book.gear_duty[kind])
	if not refit and thing.sku not in book.plans:
		return blocked(entry, t("Learn this plan first."))
	var parts: Array = Orders.missing(thing) if refit else thing.mods
	if refit and parts.is_empty():
		return blocked(entry, duty_text("Refit modules in place. For wear, choose Repair."))
	if parts.is_empty():
		parts = [Orders.standard(thing.sku)]
	var page := {"page": "style", "item": thing, "kind": kind, "picks": {}, "design": {}}
	for sku: String in parts:
		page.picks[sku] = _source_id(sku)
	if not refit:
		for field: String in Bench.STYLE:
			page.design[field] = thing[field]
	return link(entry, page, t("Inspect") if refit else t("Choose finish"))


func _order_row(kind: String, thing: Dictionary, options: Dictionary, preview: Dictionary) -> Dictionary:
	var label := duty_text(LABELS[kind])
	var sub := named_parts(preview.mods)
	var entry := row(kind, label, sub, preview, "work")
	entry.before = thing if kind == Orders.REFIT else sample(thing.sku)
	entry.module = sub
	entry.note = t("Changes this item only") if kind == Orders.REFIT else t("One finished item")
	if book.gear_duty.get(kind, "") != "":
		return blocked(entry, book.gear_duty[kind])
	if kind == Orders.DESIGN and options.parts.is_empty():
		return blocked(entry, duty_text("Select at least one module."))
	var offer := Orders.quote(book.kit, kind, thing.sku, thing.id, options)
	var why := book.reason(kind, thing.sku, offer)
	if offer.is_empty():
		if options.has("parts"):
			var purchases := 0
			for sku: String in options.parts:
				var source: String = options.parts[sku]
				if source == "":
					purchases += 1
				elif not _loose(sku, source):
					return blocked(entry, duty_text("Module unavailable. Pick another."))
			if book.parts.size() + purchases > Binding.Loadout.Save.MAX_PARTS:
				why = t("No space for another module.")
		return blocked(entry, why)
	entry.badge = t("%d cr") % offer.price
	entry.reason = why
	if why != "":
		entry.note = why
	return command(entry, {"kind": "trade", "offer": offer}, true)


func _loose(sku: String, id: String) -> bool:
	for part: Dictionary in book.parts:
		if part.id == id:
			return part.sku == sku and part.mounted == ""
	return false


func _standard(thing: Dictionary) -> Dictionary:
	var preview := thing.duplicate(true)
	preview.mods.append(Orders.standard(thing.sku))
	return _order_row(Orders.STANDARD, thing, {}, preview)


func _sockets(page: Dictionary, preview: Dictionary) -> Array:
	var rows := []
	var model := Catalog.profile(page.item.sku)
	for sku: String in model.compatible:
		if page.kind == Orders.REFIT and not page.picks.has(sku):
			continue
		var selected: String = page.picks.get(sku, OMIT)
		var sub := t("None")
		if selected == "":
			sub = t("Buy and fit") + "  ·  " + t("%d cr") % Bench.product(sku).price
		elif selected != OMIT:
			sub = t("Loose module") + "  ·  №" + selected.get_slice("-", 1)
			if not _loose(sku, selected):
				sub = duty_text("Module unavailable. Pick another.")
		var entry := row("socket/" + sku, card(sku).name, sub, preview, "modules")
		var detail := page.duplicate(true)
		detail.page = "socket"
		detail.field = sku
		rows.append(link(entry, detail, t("Select")))
	return rows


func _pick(page: Dictionary, id: String, label: String, price: int) -> Dictionary:
	var choice := page.duplicate(true)
	if id == OMIT:
		choice.picks.erase(page.field)
	else:
		choice.picks[page.field] = id
	var preview := preview_item(choice)
	var current: bool = page.picks.get(page.field, OMIT) == id
	var entry := row(id if id != "" else "buy", label,
			t("Selected") if current else card(page.field).purpose, preview, "modules")
	entry.value = id
	entry.badge = t("%d cr") % price
	entry.verb = t("Select")
	entry.before = preview_item(page)
	entry.note = card(page.field).description
	return entry


func _sources(page: Dictionary) -> Array:
	var rows := []
	for part: Dictionary in book.parts:
		if part.sku == page.field and part.mounted == "":
			rows.append(_pick(page, part.id, title(part), 0))
	rows.append(_pick(page, "", t("Buy and fit"), Bench.product(page.field).price))
	if page.kind == Orders.DESIGN:
		rows.append(_pick(page, OMIT, duty_text("Leave empty"), 0))
	return rows
