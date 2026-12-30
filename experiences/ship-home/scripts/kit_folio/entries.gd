# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Rows carry instance IDs or pattern keys. A bookmark is never an action.
const Binding = preload("binding.gd")
const Catalog = Binding.Catalog
const Bench = Binding.Bench
const SLOTS := ["Primary", "Sidearm", "Melee", "Reserve", "Tool I", "Tool II", "Utility", "Consumable"]
const STORAGE := ["bag", "belt", "parts", "rack"]
const TABS := {
	"inventory": ["bag", "belt", "parts"],
	"wall": STORAGE, "locker": STORAGE,
	"smith": ["melee", "ranged", "modules", "plans", "service", "favorites"]
}
const TITLES := {
	"bag": "My gear", "belt": "Belt", "parts": "Modules", "rack": "Wall",
	"melee": "Melee", "ranged": "Ranged", "modules": "Modules", "plans": "Plans",
	"service": "Service", "favorites": "Favorites", "compare": "Compare",
	"fit": "Fit a module", "mount": "Choose an item", "slot": "Choose a slot",
	"compatibility": "Compatible models", "style": "Finish", "engraving": "Engraving"
}
const ICONS := {
	"bag": "bag", "belt": "list", "parts": "modules", "rack": "ship", "melee": "shield",
	"ranged": "focus", "modules": "modules", "plans": "copy", "service": "work",
	"favorites": "pin", "slot": "list", "assign": "list", "compare": "tune",
	"mount": "modules", "fit": "modules", "style": "paint", "engraving": "paint",
	"option": "paint", "compatibility": "modules", "article": "market", "repair": "work"
}
const SOURCE := {"starter": "Field kit", "course": "Personal issue", "craft": "Crafted",
	"order": "Commissioned", "buy": "Purchased", "loan": "On loan", "body": "Free hands",
	"mod": "Fitted by Rusk"}
const STYLE := {"grip": "Grip", "sheath": "Mount", "color": "Colour", "finish": "Finish",
	"engraving": "Engraving"}
const VALUES := {
	"plain": "Plain", "wrap": "Wrapped", "inlay": "Inlaid", "cuff": "Cuff",
	"scabbard": "Scabbard", "clip": "Clip", "sling": "Sling", "strap": "Strap",
	"brushed": "Brushed", "matte": "Matte", "lacquer": "Lacquered"
}
const COLOURS := {
	"9eb6bf": "Steel", "c47c49": "Copper", "337e72": "Sea glass", "223b56": "Midnight",
	"b04f44": "Coral", "e4b549": "Honey", "73558e": "Iris", "ebe3cf": "Ivory"
}
var book: Binding
var tabs: Array
var _cards := {}


func _init(binding: Binding) -> void:
	book = binding
	tabs = TABS[book.mode]


static func t(words: String) -> String:
	return Binding.t(words)


func card(sku: String) -> Dictionary:
	if not _cards.has(sku):
		var text := Catalog.card(sku)
		# This line in the shared catalogue also mentions the optional course.
		if sku == "lens" and not book.kit.has_wand():
			text.description = t("Fit it to your scanner, Pulse or Prism for extra reach.")
		_cards[sku] = text
	return _cards[sku]


func slot_name(slot: int) -> String:
	if slot == 3 and book.kit.has_wand():
		return t("Focus")
	return t(SLOTS[slot])


static func sample(sku: String) -> Dictionary:
	var result := Bench.defaults(sku)
	result.merge({"sku": sku, "mods": [], "id": "", "source": "", "on_wall": false})
	return result


func title(thing: Dictionary) -> String:
	if thing.is_empty():
		return t("Empty")
	var text: String = card(thing.sku).name
	var id: String = thing.get("id", "")
	if id.begins_with("arm-") or id.begins_with("part-"):
		text += "  ·  №" + id.get_slice("-", 1)
	elif id.begins_with("loan-"):
		text += "  ·  " + t("On loan") + " " + str(int(id.get_slice("-", 2)) + 1)
	return text


func icon(thing: Dictionary) -> String:
	if thing.is_empty():
		return "plus"
	match thing.sku:
		"rod": return "fish"
		"scanner": return "scan"
		"wand": return "wand"
		"hands": return "user"
	if thing.sku in Catalog.MODS:
		return "modules"
	return ICONS[Catalog.profile(thing.sku).family]


func heading(page: Dictionary) -> String:
	match page.page:
		"gear", "article", "repair", "facts": return title(page.item)
		"assign": return slot_name(page.slot)
		"option": return t(STYLE[page.field])
		"style": return t("Made to measure")
		"melee": return t("Melee and defence")
		"ranged": return t("Ranged weapons")
		"rack": return t("Personal locker") if book.dorm else t("Ship locker")
		"service": return t("Repairs and alterations")
		"favorites": return t("Range favorites")
	return t(TITLES[page.page])


static func style_value(field: String, value: String) -> String:
	match field:
		"color": return t(COLOURS[value]) if COLOURS.has(value) else "#" + value
		"engraving": return value if value != "" else t("None")
	return t(VALUES[value])


func named_parts(skus: Array) -> String:
	var names := PackedStringArray()
	for sku: String in skus:
		names.append(card(sku).name)
	return " · ".join(names) if not names.is_empty() else t("None")


func place(thing: Dictionary) -> String:
	if thing.on_wall:
		return book.stored_label()
	var labels := PackedStringArray()
	if thing.id == book.hand:
		labels.append(t("In hand"))
	var slot := book.slots.find(thing.id)
	if slot >= 0:
		labels.append(slot_name(slot))
	if labels.is_empty():
		labels.append(t("In the bag"))
	return " · ".join(labels)


func condition(thing: Dictionary) -> String:
	return t("Condition %s") % ("%.1f%%" % (float(thing.condition) * 100.0 / Bench.MAX_CONDITION))


func row(key: String, label: String, sub: String, thing: Dictionary, symbol := "") -> Dictionary:
	return {"key": key, "label": label, "sub": sub, "thing": thing,
		"icon": symbol if symbol != "" else icon(thing), "verb": t("Open"), "note": ""}


func link(entry: Dictionary, target: Dictionary, verb := "") -> Dictionary:
	entry.go = target
	if verb != "":
		entry.verb = verb
	return entry


func command(entry: Dictionary, action: Dictionary, confirm := false) -> Dictionary:
	entry.command = action
	entry.verb = t("Review") if confirm else entry.label
	entry.confirm = confirm
	return entry


func blocked(entry: Dictionary, why: String) -> Dictionary:
	entry.note = why
	entry.disabled = true
	entry.verb = t("Unavailable")
	return entry


func empty(message: String, symbol: String) -> Dictionary:
	var entry := row("empty", message, "", {}, symbol)
	entry.back = true
	entry.verb = t("Back")
	return entry


func _gear(thing: Dictionary) -> Dictionary:
	var note := place(thing)
	if thing.source != "body":
		note += "  ·  " + condition(thing)
	var entry := row(thing.id, title(thing), note, thing)
	return link(entry, {"page": "gear", "item": thing}, t("Inspect"))


func _bag(rack: bool) -> Array:
	var carried := []
	var stored := []
	if not rack:
		for loan: Dictionary in book.loans:
			carried.append(_gear(loan))
	for thing: Dictionary in book.personal:
		if not thing.on_wall:
			carried.append(_gear(thing))
	for id: String in book.kit.wall():
		stored.append(_gear(book.item(id)))
	if not rack:
		carried.append(_gear(book.item("hands")))
	# The wall preserves the actual hanging order, even with identical models.
	return stored + carried if rack else carried + stored


func _belt() -> Array:
	var rows := []
	for i: int in book.slots.size():
		var thing := book.item(book.slots[i])
		var entry := row("slot/" + str(i), slot_name(i), title(thing), thing)
		entry.note = t("Leave the slot free or fill it with any gear you’re carrying.")
		if book.rental:
			if thing.is_empty():
				rows.append(blocked(entry, t("Return the loan kit first.")))
			else:
				rows.append(link(entry, {"page": "gear", "item": thing}, t("Inspect")))
		else:
			rows.append(link(entry, {"page": "assign", "slot": i}, t("Change slot")))
	return rows


func _assignment(slot: int, thing: Dictionary, by_slot: bool) -> Dictionary:
	var old := book.item(book.slots[slot])
	var id: String = thing.get("id", "")
	var label := title(thing) if by_slot else slot_name(slot)
	if id == "":
		label = t("Clear slot")
	var entry := row(id if by_slot and id != "" else "slot/" + str(slot), label,
		title(old) if not by_slot or id == "" else place(thing), old if id == "" else thing)
	if id != "" and book.slots[slot] == id:
		return blocked(entry, t("Already in this slot."))
	var other := book.slots.find(id)
	var note := t("Goes in the bag.") if id == "" else t("Put on belt")
	if not old.is_empty() and id != "":
		note = t("%s goes in the bag.") % title(old) if other < 0 \
			else t("%s moves to %s.") % [title(old), slot_name(other)]
	elif id != "" and other >= 0:
		note = t("Leaves %s empty.") % slot_name(other)
	entry.note = note
	entry.effect = slot_name(slot) + "  ·  " + title(thing)
	entry = command(entry, {"kind": "assign", "slot": slot, "id": id}, not old.is_empty() and id != "")
	if not entry.confirm:
		entry.verb = t("Clear slot") if id == "" else t("Put on belt")
	return entry


func _assignments(page: Dictionary) -> Array:
	var rows := []
	if page.page == "slot":
		for i: int in book.slots.size():
			rows.append(_assignment(i, page.item, false))
	else:
		if book.slots[page.slot] != "":
			var current := book.item(book.slots[page.slot])
			var held: bool = current.id == book.hand
			var label := t("Free hands") if held else t("Take in hand")
			rows.append(command(row("choose", label, title(current), current, "user"),
				{"kind": "choose", "id": "hands" if held else current.id}))
			rows.append(_assignment(page.slot, {}, true))
		for thing: Dictionary in book.personal:
			if not thing.on_wall:
				rows.append(_assignment(page.slot, thing, true))
	if rows.is_empty():
		rows.append(empty(book.collect_hint(), "ship"))
	return rows


func compare_link(thing: Dictionary) -> Dictionary:
	return link(row("compare", t("Compare"), card(thing.sku).purpose, thing, "tune"),
		{"page": "compare", "item": thing}, t("Compare"))


func favorite(thing: Dictionary) -> Dictionary:
	var sku: String = thing.sku
	var label := t("Unpin model") if sku in book.favorites else t("Pin model")
	var entry := row("favorite", label, t("Range favorites"), thing, "pin")
	entry.note = t("Rusk stocks this model. You can check your favorites at his counter.")
	return command(entry, book.favorite_action(sku))


func _actions(thing: Dictionary) -> Array:
	var rows := []
	var id: String = thing.id
	if thing.source == "loan":
		rows.append(favorite(thing))
	if not book.rental and not thing.on_wall:
		var held := id == book.hand
		if not held or id != "hands":
			var label := t("Free hands") if held or id == "hands" else t("Take in hand")
			var draw := row("choose", label, place(thing), thing, "user")
			rows.append(command(draw, {"kind": "choose", "id": "hands" if held else id}))
		if id != "hands":
			rows.append(link(row("slot", t("Put on belt"), place(thing), thing, "list"),
				{"page": "slot", "item": thing}, t("Choose a slot")))
	if book.storage() and book.can_handle(thing):
		var key := "take" if thing.on_wall else "hang"
		var label := t("Return to bag") if thing.on_wall else book.store_label()
		var mount := row(key, label, place(thing), thing, "ship")
		mount.note = t("It goes back in your bag. Want it handy? Pick a belt slot next.") if thing.on_wall \
			else t("Once it’s in the locker, it’s out of your hands and off your belt.")
		if key == "hang" and id == book.hand:
			var last: String = book.kit.pair()[1]
			mount.note += "  " + t("In hand") + "  ·  " + title(book.item(last if last != "" else "hands"))
		rows.append(command(mount, {"kind": key, "id": id}, not thing.on_wall))
	elif thing.on_wall:
		rows.append(blocked(row("stored", book.stored_label(), "", thing, "ship"),
			book.collect_hint()))
	elif book.rental:
		rows.append(blocked(row("rental", t("Change gear"), "", thing, "bag"),
			t("Return the loan kit first.")))
	rows.append(compare_link(thing))
	if book.can_handle(thing):
		var mods := row("fit", t("Fit a module"), named_parts(thing.mods), thing, "modules")
		rows.append(link(mods, {"page": "fit", "item": thing}))
	if Binding.market_model(thing.sku) and thing.source != "loan":
		rows.append(favorite(thing))
	rows.append(facts(thing))
	return rows


func facts(thing: Dictionary) -> Dictionary:
	return link(row("facts", t("Details"), card(thing.sku).controls, thing, "search"),
		{"page": "facts", "item": thing}, t("Inspect"))

func _facts(thing: Dictionary) -> Array:
	var text := card(thing.sku)
	var rows := []
	var detail := row("use", text.purpose, text.controls, thing, "manual")
	detail.note = text.description
	rows.append(detail)
	if thing.has("condition") and thing.source != "body":
		var state := row("wear", condition(thing), t(SOURCE[thing.source]), thing, "work")
		state.note = t("Below 20%, expect weaker blows or wider spread. Rusk does repairs.")
		rows.append(state)
		var supply := row("supply", t("Supply"), "", thing, "charge")
		match thing.ammo_source:
			"reserve", "range":
				supply.sub = t("Magazine %d / %d") % [thing.ammo, Catalog.profile(thing.sku).capacity]
				supply.note = t("Reserve %d / %d") % [thing.reserve, Bench.reserve_limit(thing.sku)] \
					if thing.ammo_source == "reserve" else t("Practice rounds stay at the range.")
			"cell": supply.sub = t("Cell %d / %d") % [thing.ammo, Catalog.profile(thing.sku).capacity]
			"suit": supply.sub = t("Suit energy")
			_: supply = {}
		if not supply.is_empty():
			rows.append(supply)
		if Catalog.profile(thing.sku).heat > 0.0:
			var heat := row("heat", t("Heat"), "%.0f%%" % thing.heat, thing, "charge")
			heat.note = t("Overheated. Cool to 35%.") if thing.hot else t("Overheats at 100%.")
			rows.append(heat)
	if thing.sku != "hands":
		var compatible := Catalog.profile(thing.sku).compatible
		var fitted := row("fitted", t("Fitted"), named_parts(thing.mods), thing, "modules")
		fitted.note = t("Fits") + "  ·  " + named_parts(compatible)
		rows.append(fitted)
		var mount := row("mount", style_value("grip", thing.grip), style_value("sheath", thing.sheath), thing, "paint")
		mount.note = " · ".join([style_value("color", thing.color), style_value("finish", thing.finish),
			style_value("engraving", thing.engraving)])
		rows.append(mount)
	for entry: Dictionary in rows:
		entry.back = true
		entry.verb = t("Back")
	return rows


func _parts() -> Array:
	var rows := []
	for part: Dictionary in book.parts:
		var installed := book.item(part.mounted)
		var sub := t("Loose module") if installed.is_empty() else t("On %s") % title(installed)
		var entry := row(part.id, title(part), sub, part)
		if book.rental:
			rows.append(blocked(entry, t("Return the loan kit first.")))
		elif not installed.is_empty() and not book.can_handle(installed):
			rows.append(blocked(entry, book.collect_hint()))
		else:
			rows.append(link(entry, {"page": "mount", "part": part}, t("Choose an item")))
	if rows.is_empty():
		rows.append(empty(t("Rusk sells modules and the plans to make them."), "modules"))
	return rows


func change_part(thing: Dictionary, part: Dictionary, by_item: bool) -> Dictionary:
	var mounted := book.item(part.mounted)
	var remove: bool = thing.id == part.mounted
	var next := thing.duplicate(true)
	var label := title(part) if by_item else title(thing)
	var key: String = part.id if by_item else thing.id
	var entry := row(key, label, "", next, "modules")
	entry.module = title(part)
	var action := {"kind": "detach" if remove else "install", "part": part.id}
	if remove:
		entry.sub = t("Remove")
		next.mods.erase(part.sku)
		entry.note = t("Returns the module to your bag.")
	else:
		if not mounted.is_empty() and not book.can_handle(mounted):
			return blocked(entry, book.collect_hint())
		if not Catalog.profile(thing.sku, thing.mods + [part.sku]):
			return blocked(entry, t("One of these is fitted. Remove it first."))
		next.mods.append(part.sku)
		action.id = thing.id
		entry.sub = t("Fit") if mounted.is_empty() else t("Move from %s") % title(mounted)
		entry.note = card(part.sku).description if mounted.is_empty() else entry.sub
	entry.effect = title(part) + "  ·  " + title(thing)
	entry.before = thing
	entry = command(entry, action, not remove and not mounted.is_empty())
	if not entry.confirm:
		entry.verb = entry.sub
	return entry


func _mount(part: Dictionary) -> Array:
	var rows := []
	for thing: Dictionary in book.personal:
		if not book.can_handle(thing) or part.sku not in Catalog.profile(thing.sku).compatible:
			continue
		var choice := change_part(thing, part, false)
		if thing.id == part.mounted:
			rows.push_front(choice)
		else:
			rows.append(choice)
	if rows.is_empty():
		rows.append(empty(t("Check your locker or visit Rusk.") if book.dorm \
			else t("Nothing here fits. Check your ship locker or see Rusk."), "modules"))
	return rows


func _fit(thing: Dictionary) -> Array:
	var rows := []
	for sku: String in Catalog.profile(thing.sku).compatible:
		var found := false
		for part: Dictionary in book.parts:
			if part.sku == sku:
				rows.append(change_part(thing, part, true))
				found = true
		if not found:
			var entry := row("need/" + sku, card(sku).name, card(sku).purpose, thing, "modules")
			rows.append(blocked(entry, t("Rusk sells modules and the plans to make them.")))
	return rows


func _comparison(ref: Dictionary) -> Array:
	var rows := []
	var pool: Array = book.loans + book.personal
	if book.mode == "smith":
		for sku: String in Catalog.IDS:
			if Binding.market_model(sku):
				pool.append(sample(sku))
	else:
		pool.append(book.item("hands"))
	for other: Dictionary in pool:
		if (other.id == ref.id and ref.id != "") or (other.id == "" and ref.id == "" and other.sku == ref.sku):
			continue
		var personal: bool = other.id != ""
		var key: String = other.id if personal else other.sku
		var entry := row(key, title(other), place(other) if personal else card(other.sku).maker, other)
		entry.before = ref
		var page := "gear" if book.mode != "smith" else "repair" if personal else "article"
		rows.append(link(entry, {"page": page, "item": other}, t("Inspect")))
	return rows


func rows(page: Dictionary) -> Array:
	match page.page:
		"bag", "rack": return _bag(page.page == "rack")
		"gear": return _actions(page.item)
		"facts": return _facts(page.item)
		"belt": return _belt()
		"slot", "assign": return _assignments(page)
		"parts": return _parts()
		"mount": return _mount(page.part)
		"fit": return _fit(page.item)
		"compare": return _comparison(page.item)
	return []
