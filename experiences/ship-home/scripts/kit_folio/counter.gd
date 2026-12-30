# SPDX-License-Identifier: GPL-3.0-or-later
extends "commission.gd"
## The catalogue describes real patterns. Only a quote from this reading of
## Loadout determines price, quantities, labour, or the existence of an offer.
const Drill = preload("../school_range/drill.gd")
const KINDS := {
	"buy": "Buy ready-made", "order": "Order with materials", "blueprint": "Learn plan",
	"craft": "Craft", "service": "Repair", "ammo": "Refill reserve", "mod": "Buy and fit",
	"customize": "Alter item"
}
const TERMS := {
	"buy": "One finished item", "order": "Your materials. Rusk charges for labour.",
	"blueprint": "Plan only. You make the item.", "craft": "Uses your own materials",
	"customize": "Changes this item only", "mod": "Rusk fits a new module to this item."
}


func _init(binding: Binding) -> void:
	super(binding)


static func money(value: int) -> String:
	return t("%d cr") % value


static func offer_name(kind: String) -> String:
	return duty_text(LABELS[kind]) if kind in Orders.SERVICES else t(KINDS[kind])


static func material_name(key: String) -> String:
	return Binding.Language.t(Binding.Yard.NAMES[key], "devices")


func _article(sku: String, plan: bool) -> Dictionary:
	var thing := sample(sku)
	var offer := book.kit.quote("blueprint" if plan else "buy", sku)
	var known := sku in book.plans
	var text := card(sku)
	var sub: String = text.maker if not plan else text.purpose
	var entry := row(sku, text.name, sub, thing, "copy" if plan else "")
	entry.badge = t("Known") if plan and known else money(offer.price) if not offer.is_empty() else "—"
	entry.pinned = sku in book.favorites
	return link(entry, {"page": "article", "item": thing, "plan": plan}, t("View plan") if plan else t("View offers"))


func _catalogue(tab: String) -> Array:
	var rows := []
	match tab:
		"ranged", "melee":
			for sku: String in Catalog.IDS:
				if Binding.market_model(sku) and Catalog.profile(sku).family == tab:
					rows.append(_article(sku, false))
		"favorites":
			for sku: String in book.favorites:
				rows.append(_article(sku, false))
			if rows.is_empty():
				rows.append(empty(t("Like a model? Pin it here or at the range."), "pin"))
		"modules":
			for sku: String in Catalog.MODS:
				rows.append(_article(sku, false))
		"plans":
			for sku: String in book.plans:
				rows.append(_article(sku, true))
			for sku: String in Catalog.IDS + Catalog.MODS:
				if sku != "hands" and sku not in book.plans:
					rows.append(_article(sku, true))
		"service":
			for thing: Dictionary in book.personal:
				if not Binding.market_model(thing.sku):
					continue
				var sub := condition(thing) + "  ·  " + place(thing)
				var entry := row(thing.id, title(thing), sub, thing)
				rows.append(link(entry, {"page": "repair", "item": thing}, t("Inspect")))
	return rows


func offer_row(kind: String, thing: Dictionary, options := {}) -> Dictionary:
	var sku: String = thing.sku
	var offer := book.kit.quote(kind, sku, thing.id, options)
	var target := thing.duplicate(true)
	var label := t(KINDS[kind])
	var sub := t(TERMS.get(kind, ""))
	var key := kind
	if kind == "mod":
		label = card(options.part).name
		key = "mod/" + options.part
		sub = card(options.part).purpose
		if options.part not in target.mods:
			target.mods.append(options.part)
	elif kind in ["customize", "order", "craft"]:
		target.merge(options, true)
	elif not offer.is_empty():
		if kind == "service":
			sub = condition(thing) + "  →  100%"
		elif kind == "ammo":
			sub = t("Reserve %d / %d") % [thing.reserve, Bench.reserve_limit(sku)] + "  +" + str(offer.amount)
	var entry := row(key, label, sub, target, "modules" if kind == "mod" else "work")
	entry.note = sub
	if kind == "mod":
		entry.before = thing
		entry.effect = label + "  ·  " + title(thing)
		if options.part in thing.mods:
			return blocked(entry, t("One of these is fitted. Remove it first."))
		entry.note = t("Buy and fit")
	var why := book.reason(kind, sku, offer)
	if offer.is_empty():
		return blocked(entry, why)
	entry.badge = money(offer.price)
	entry.reason = why
	entry.effect = entry.get("effect", t(KINDS[kind]) + "  ·  " + title(target))
	if why != "":
		entry.note = why
	return command(entry, {"kind": "trade", "offer": offer}, true)


func _styled(kind: String, thing: Dictionary) -> Dictionary:
	var entry := offer_row(kind, thing)
	if thing.sku in Catalog.MODS or (entry.get("disabled", false) and kind != "customize"):
		return entry
	var values := {}
	for field: String in Bench.STYLE:
		values[field] = thing[field]
	entry.erase("disabled")
	entry.erase("command")
	entry.erase("confirm")
	if kind == "customize":
		entry.note = t("See how the finish looks before you pay.")
	return link(entry, {"page": "style", "item": thing, "kind": kind, "design": values}, t("Choose finish"))


func _try_row(thing: Dictionary) -> Dictionary:
	var sku: String = thing.sku
	if book.mode != "smith" or not Binding.market_model(sku) or thing != sample(sku):
		return {}
	# The live slip belongs to Day. A catalogue or an old reading without
	# its permission callback cannot promise a route to a practice loan.
	var can_try: Variant = book.get("can_try")
	if book.rental or not can_try is Callable or not can_try.is_valid() \
			or not book.current() or not can_try.call(book.owner,sku):
		return {}
	for rack: Array in Drill.RACKS:
		if sku in rack:
			var label := t("Try in the ring") if Catalog.profile(sku).family == "melee" else t("Try at the range")
			var entry := row("try", label, t("Free practice copy"), thing)
			entry.try_sku = sku
			entry.note = t("Borrow one for free. If it sits wrong in your hand, give it back and keep your money.")
			entry.verb = t("Show route")
			return entry
	return {}


func _offers(page: Dictionary) -> Array:
	var rows := []
	var thing: Dictionary = page.item
	var known: bool = thing.sku in book.plans
	if page.get("plan", false):
		rows.append(_styled("craft", thing) if known else offer_row("blueprint", thing))
		rows.append(offer_row("buy", thing))
		rows.append(_styled("order", thing))
	else:
		rows.append(offer_row("buy", thing))
		rows.append(_styled("order", thing))
		rows.append(offer_row("blueprint", thing))
		var trial := _try_row(thing)
		if not trial.is_empty():
			rows.append(trial)
		rows.append(_styled("craft", thing))
	if thing.sku in Catalog.MODS:
		var check := row("compatibility", t("Compatible models"), card(thing.sku).purpose, thing, "modules")
		rows.append(link(check, {"page": "compatibility", "part": thing}))
	else:
		if book.gear_duty.has(Orders.STANDARD):
			rows.append(_standard(thing))
		if book.gear_duty.has(Orders.DESIGN):
			rows.append(_order_link(Orders.DESIGN, thing))
		rows.append(compare_link(thing))
		rows.append(favorite(thing))
		rows.append(facts(thing))
	return rows


func _compatibility(part: Dictionary) -> Array:
	var rows := []
	for sku: String in Catalog.IDS + Catalog.TOOLS:
		if sku == "wand" and not book.kit.has_wand():
			continue
		if not Catalog.profile(sku, [part.sku]):
			continue
		var next := sample(sku)
		next.mods.append(part.sku)
		var entry := row(sku, card(sku).name, card(part.sku).name, next)
		entry.module = card(part.sku).name
		entry.before = sample(sku)
		entry.back = true
		entry.verb = t("Back")
		rows.append(entry)
	return rows


func _repair(thing: Dictionary) -> Array:
	if not Binding.market_model(thing.sku):
		return [facts(thing), compare_link(thing)]
	if book.rental or thing.on_wall:
		var reason := t("Return the loan kit first.") if book.rental else book.collect_hint()
		return [blocked(row("stored", t("Service"), place(thing), thing, "work"), reason),
			compare_link(thing), facts(thing)]
	var rows := [offer_row("service", thing)]
	if thing.ammo_source == "reserve":
		rows.append(offer_row("ammo", thing))
	if book.gear_duty.has(Orders.REFIT):
		rows.append(_order_link(Orders.REFIT, thing))
	if book.gear_duty.has(Orders.DESIGN):
		rows.append(_order_link(Orders.DESIGN, thing))
	rows.append(_styled("customize", thing))
	for sku: String in Catalog.profile(thing.sku).compatible:
		rows.append(offer_row("mod", thing, {"part": sku}))
	rows.append(compare_link(thing))
	rows.append(facts(thing))
	return rows


func _style(page: Dictionary) -> Array:
	var rows := []
	var preview := preview_item(page)
	if page.kind in [Orders.DESIGN, Orders.REFIT]:
		rows.append_array(_sockets(page, preview))
	if page.kind == Orders.REFIT:
		rows.append(_order_row(page.kind, page.item, {"parts": page.picks}, preview))
		return rows
	for field: String in Bench.STYLE:
		var entry := row(field, t(STYLE[field]), style_value(field, page.design[field]), preview, "paint")
		var detail := page.duplicate(true)
		detail.field = field
		detail.page = "engraving" if field == "engraving" else "option"
		rows.append(link(entry, detail, t("Edit")))
	if page.kind == Orders.DESIGN:
		var options := {"parts": page.picks, "style": page.design}
		rows.append(_order_row(page.kind, page.item, options, preview))
	else:
		rows.append(offer_row(page.kind, page.item, page.design))
	return rows


func _options(page: Dictionary) -> Array:
	var choices := []
	match page.field:
		"grip": choices = Bench.grips(page.item.sku)
		"sheath": choices = Bench.sheaths(page.item.sku)
		"color": choices = COLOURS.keys()
		"finish": choices = Bench.FINISHES
	var rows := []
	for value: String in choices:
		var preview := preview_item(page)
		preview[page.field] = value
		var sub := t("Selected") if page.design[page.field] == value else ""
		var entry := row(value, style_value(page.field, value), sub, preview, "paint")
		entry.value = value
		entry.verb = t("Select")
		if page.field == "color":
			entry.colour = Color(value)
		rows.append(entry)
	return rows


func rows(page: Dictionary) -> Array:
	match page.page:
		"melee", "ranged", "modules", "favorites", "plans", "service":
			return _catalogue(page.page)
		"article": return _offers(page)
		"repair": return _repair(page.item)
		"style": return _style(page)
		"socket": return _sources(page)
		"option": return _options(page)
		"compatibility": return _compatibility(page.part)
	return super.rows(page)
