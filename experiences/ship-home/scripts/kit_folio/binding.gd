# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A reading of one verified pilot. The counter can prepare a change but
## never holds the wallet, calls the store or mutates the equipped Loadout.
const Loadout = preload("../armory/loadout.gd")
const Commission = preload("../armory/commission.gd")
const Catalog = Loadout.Catalog
const Bench = Loadout.Bench
const Yard = preload("../yard_catalog.gd")
const Language = preload("../game_language.gd")
const MODES := ["inventory", "wall", "locker", "smith"]

var owner := ""
var revision := -1
var mode := ""
var dorm := false
var credits := 0
var materials := {}
var trade := false
var can_try: Callable
var gear_duty := {}
var favorites := []
var signature := ""
var rental := false
var loans := []
var slots := []
var hand := ""
var personal := []
var parts := []
var plans := []
var kit := Loadout.new()
var _source: Loadout
var _before := {}
var _session := -1
var _expected := {}
var _result := {}
var _action := {}
var _used := false


static func t(words: String) -> String:
	return Language.t(words, "kit-folio")


static func market_model(sku: String) -> bool:
	return sku in Catalog.IDS and sku != Loadout.FREE


func read(gear: Loadout, context: Dictionary, desk: String) -> bool:
	if not gear or desk not in MODES or not context.get("owner") is String \
			or not context.get("revision") is int or context.revision < 0 \
			or not context.get("wand") is bool or context.wand != gear.has_wand():
		return false
	owner = context.owner
	revision = context.revision
	mode = desk
	var trial_limit: Variant = context.get("can_try",Callable())
	can_try = trial_limit if mode == "smith" and trial_limit is Callable else Callable()
	dorm = mode == "locker" or (mode != "wall" and context.get("dorm",false) == true)
	gear_duty.clear()
	var snapshot := gear.snapshot()
	if not kit.restore(snapshot, owner):
		return false
	if not context.get("favorites", []) is Array:
		return false
	for sku in context.get("favorites", []):
		if sku is String and market_model(sku) and sku not in favorites:
			favorites.append(sku)
	if context.get("name") is String:
		var mark: String = context.name.left(24).strip_edges()
		if Bench.valid_engraving(mark):
			signature = mark
	if mode == "smith":
		if not context.get("credits") is int or context.credits < 0 \
				or not context.get("trade") is bool or not context.get("materials") is Dictionary:
			return false
		credits = context.credits
		for key: String in Yard.NAMES:
			var count: Variant = context.materials.get(key, 0)
			if not (count is int or count is float) or not is_finite(count) or count < 0 or count != int(count):
				return false
			materials[key] = int(count)
		trade = context.trade
		# Optional display reasons. Old callers keep the original catalogue.
		# Payment consults the acting captain independently of this reading.
		if context.get("gear_duty") is Dictionary:
			for key: String in Commission.SERVICES:
				if context.gear_duty.get(key) is String:
					gear_duty[key] = context.gear_duty[key]
	_source = gear
	_session = gear.session()
	rental = gear.in_range()
	hand = gear.hand()
	slots = gear.slots()
	personal = kit.inventory()
	parts = kit.parts()
	plans = kit.blueprints()
	if rental:
		for id: String in slots:
			if id == "":
				continue
			var loan := gear.item(id)
			if loan.get("source") != "loan" or loan.get("id") != id:
				return false
			if id == Loadout.FREE:
				# Keep the practice slot and hand. Inventory already shows the
				# body once via kit.item(FREE), outside the list of loan weapons.
				if mode != "inventory" or loan.sku != Loadout.FREE or slots.count(id) != 1:
					return false
				continue
			if not market_model(loan.sku):
				return false
			loans.append(loan)
	_before = _stable(snapshot)
	return true


# Only idle cooling may continue while reading. Never write back the old heat.
static func _stable(snapshot: Dictionary) -> Dictionary:
	var values := snapshot.duplicate(true)
	var heat := Loadout.Save.FIELDS.find("heat")
	var hot := Loadout.Save.FIELDS.find("hot")
	for row: Array in values.get("items", []):
		row[heat] = 0.0
		row[hot] = false
	return values


func current() -> bool:
	return _source.session() == _session and _source.hand() == hand and _source.slots() == slots \
		and _stable(_source.snapshot()) == _before


func item(id: String) -> Dictionary:
	for loan: Dictionary in loans:
		if loan.id == id:
			return loan
	return kit.item(id)


func storage() -> bool:
	return mode in ["wall", "locker"]


func stored_label() -> String:
	return t("In the locker")


func store_label() -> String:
	return t("Put in locker")


static func storage_hint(in_dorm: bool) -> String:
	return t("Get it from your dorm locker.") if in_dorm else t("Aboard Wayfarer: Inventory → Loadout → Ship locker.")


func collect_hint() -> String:
	return storage_hint(dorm)


func can_handle(thing: Dictionary) -> bool:
	return not rental and not thing.is_empty() and thing.source not in ["body", "loan"] \
		and (not thing.on_wall or storage())


func favorite_action(sku: String) -> Dictionary:
	return {"kind": "favorite", "sku": sku, "enabled": sku not in favorites}


func reason(kind: String, sku: String, offer: Dictionary) -> String:
	if rental:
		return t("Return the loan kit first.")
	if kind in Commission.SERVICES:
		if not gear_duty.has(kind):
			return t("No offer for this combination.")
		if gear_duty[kind] != "":
			return gear_duty[kind]
		if kind == Commission.DESIGN and sku not in plans:
			return t("Learn this plan first.")
		if offer.is_empty():
			if kind != Commission.REFIT and personal.size() >= Loadout.Save.MAX_ITEMS - int(not kit.has_wand()):
				return t("No space for another item.")
			if parts.size() >= Loadout.Save.MAX_PARTS:
				return t("No space for another module.")
	if kind == "blueprint" and sku in plans:
		return t("Plan learned. Choose Craft.")
	if kind == "craft" and sku not in plans:
		return t("Learn this plan first.")
	if offer.is_empty():
		match kind:
			"service": return t("Already in perfect condition.")
			"ammo": return t("Reserve full.")
			"customize": return t("Change a detail first.")
			"buy", "craft", "order", "mod":
				if kind == "mod" or sku in Catalog.MODS:
					if parts.size() >= Loadout.Save.MAX_PARTS:
						return t("No space for another module.")
				elif personal.size() >= Loadout.Save.MAX_ITEMS - int(not kit.has_wand()):
					return t("No space for another item.")
		return t("No offer for this combination.")
	if not trade:
		return t("The counter is closed. Try again later.")
	if credits < offer.price:
		return t("Short by %d cr.") % (offer.price - credits)
	for key: String in offer.materials:
		if materials.get(key, 0) < offer.materials[key]:
			return t("Missing materials. Check the hold.")
	return ""


func _perform(action: Dictionary, draft: Loadout) -> Dictionary:
	var ok := false
	if action.kind == "favorite":
		if not market_model(action.sku) or action.enabled == (action.sku in favorites):
			return {}
		var updated := favorites.duplicate()
		if action.enabled:
			updated.append(action.sku)
		else:
			updated.erase(action.sku)
		return {"kind": "favorite", "favorites": updated}
	if not draft or draft == _source or draft == kit or rental or draft.in_range():
		return {}
	if action.kind == "trade":
		if mode != "smith" or not trade or not action.get("offer") is Dictionary:
			return {}
		var offer: Dictionary = action.offer
		if not offer.get("kind") is String or not offer.get("sku") is String or not offer.get("id") is String:
			return {}
		if offer.kind in Commission.SERVICES and gear_duty.get(offer.kind) != "":
			return {}
		if offer.id != "" and not can_handle(draft.item(offer.id)):
			return {}
		# Use the reconstructed bill before reading any costs or material rows.
		var result := Commission.fulfill(draft, offer) if offer.kind in Commission.SERVICES else draft.fulfill(offer)
		if result.is_empty() or not reason(offer.kind, offer.sku, offer).is_empty():
			return {}
		return result
	if mode == "smith":
		return {}
	match action.kind:
		"choose": ok = draft.choose(action.id)
		"assign": ok = draft.assign(action.slot, action.id)
		"hang": ok = storage() and draft.hang(action.id)
		"take": ok = storage() and draft.take(action.id)
		"install", "detach":
			for part: Dictionary in parts:
				if part.id != action.part:
					continue
				if part.mounted != "" and not can_handle(draft.item(part.mounted)):
					return {}
				if action.kind == "detach":
					ok = draft.detach(part.id)
				elif can_handle(draft.item(action.id)):
					ok = draft.install(part.id, action.id)
				break
	return {"kind": action.kind} if ok else {}


# Preflight exactly what the page described. Keep a private deep copy across
# the signal boundary so a stale or modified ticket cannot change the order.
func propose(command: Dictionary) -> Dictionary:
	if not _action.is_empty() or command.is_empty() or not current():
		return {}
	var draft := Loadout.new()
	if not draft.restore(_source.snapshot(), owner):
		return {}
	_result = _perform(command, draft)
	if _result.is_empty():
		return {}
	_expected = _stable(draft.snapshot())
	_action = command.duplicate(true)
	_action.merge({"owner": owner, "revision": revision, "mode": mode})
	return _action.duplicate(true)


func apply_draft(action: Dictionary, draft: Loadout) -> Dictionary:
	if _used or _action.is_empty() or action != _action or not current():
		return {}
	if _action.kind != "favorite" and (not draft or draft.snapshot() != _source.snapshot()):
		return {}
	var receipt := _perform(_action, draft)
	if receipt != _result:
		return {}
	_used = true
	return receipt.duplicate(true)


func matches(next) -> bool:
	if _action.is_empty() or _expected != next._before:
		return false
	if _action.kind == "favorite":
		return next.favorites.size() == _result.favorites.size() and next.favorites.all(
			func(sku): return sku in _result.favorites)
	return not next.rental
