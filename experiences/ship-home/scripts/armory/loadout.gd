# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One verified campaign owner's equipment. Only owned items enter snapshot().
## No filesystem, authority, world inventory, transaction commits or input here.
const Catalog = preload("catalog.gd")
const Bench = preload("bench.gd")
const Save = preload("record.gd")
const SLOTS := ["primary", "sidearm", "melee", "focus", "tool_a", "tool_b", "utility", "consumable"]
const FREE := "hands"
const START := ["ship-field-pulse", "ship-field-prism", "", "", "ship-field-scanner", "ship-field-rod", "", ""]
var _owner := ""
var _items: Dictionary = {}
var _parts: Dictionary = {}
var _wall: Array = []
var _plans: Array = []
var _order := 0
var _personal: Dictionary = {}
var _loan: Dictionary = {}
var _borrowed: Dictionary = {}
var _wheel := 0
var _serial := 0
var _temporary := ""
var _epoch := 0
var _session := 0
var _profile_revision := 0


func reset(owner: String, complete := true) -> void:
	if not Save.valid_owner(owner): return
	_profile_revision += 1
	_clear_session()
	_items = {}
	_parts = {}
	_wall = []
	_plans = []
	_order = 0
	_personal = {}
	_owner = owner
	_personal = {"slots":START.duplicate(), "pair":[FREE, ""]}
	_personal.slots.fill("")
	if complete:
		for sku: String in Catalog.STARTERS:
			grant_field(sku)


func begin_arrival(owner: String) -> void:
	# A pupil starts in street clothes. The lab, pier and ship handover
	# supply these tools separately; the range uses its own loan stock.
	reset(owner,false)


func grant_field(sku: String) -> bool:
	if sku not in Catalog.STARTERS or _owner.is_empty() or in_range():
		return false
	var id := "ship-field-" + sku
	if _items.has(id):
		return false
	_items[id] = _new_item(id,sku,"starter")
	var preferred := START.find(id)
	if preferred >= 0 and _personal.slots[preferred] == "":
		_personal.slots[preferred] = id
	_changed()
	return true


func issued_field(sku: String) -> bool:
	return sku in Catalog.STARTERS and _items.has("ship-field-" + sku)


func snapshot() -> Dictionary:
	if _owner.is_empty(): return {}
	return Save.pack(_owner, _order, _items, _parts, _plans, _wall, _personal)


func restore(data: Variant, owner: String) -> bool:
	var checked := Save.unpack(data, owner)
	if checked.is_empty(): return false
	_profile_revision += 1
	_clear_session()
	_owner = owner
	_order = checked.order
	_items = checked.items
	_parts = checked.parts
	_plans = checked.plans
	_wall = checked.wall
	_personal = checked.personal
	return true


func profile_revision() -> int:
	return _profile_revision


func session() -> int:
	return _session


func _clear_session() -> void:
	_session += 1
	_loan = {}
	_borrowed = {}
	_changed()


func _changed() -> void:
	_temporary = ""
	_wheel = 0
	_epoch += 1


func generation() -> int:
	return _epoch


func in_range() -> bool:
	return not _loan.is_empty()


func _active() -> Dictionary:
	return _loan if in_range() else _personal


func _stock() -> Dictionary:
	return _borrowed if in_range() else _items


func slots() -> Array:
	return [] if _owner.is_empty() else _active().slots.duplicate()


func pair() -> Array:
	return [] if _owner.is_empty() else _active().pair.duplicate()


func wall() -> Array:
	return _wall.duplicate()


func blueprints() -> Array:
	return _plans.duplicate()


func parts() -> Array:
	return _parts.values().duplicate(true)


func has_wand() -> bool:
	return _items.has("ship-field-wand")


# Ownership survives storage. Field actions may only use the actual focus
# the pilot is carrying, including between a belt event and the next tick.
func carries_wand() -> bool:
	const ID := "ship-field-wand"
	if in_range() or not has_wand() or ID in _wall: return false
	var focus: Dictionary = _items[ID]
	return focus.sku == "wand" and focus.source == "course" and focus.condition > 0


func grant_wand(graduated: bool) -> bool:
	# Called only with the course's confirmed voluntary issue event.
	if not graduated or _owner.is_empty() or has_wand(): return false
	var id := "ship-field-wand"
	_items[id] = _new_item(id, "wand", "course")
	if _personal.slots[3] == "":
		_personal.slots[3] = id
	_wheel = 0
	return true


func _new_item(id: String, sku: String, source: String) -> Dictionary:
	var stats := Catalog.profile(sku)
	var reserve := Bench.reserve_limit(sku)
	var result := Bench.defaults(sku)
	result.merge({
		"id":id, "sku":sku, "source":source, "ammo":stats.capacity,
		"reserve":reserve, "heat":0.0, "hot":false, "condition":Bench.MAX_CONDITION
	})
	return result


func first(sku: String) -> String:
	if _owner.is_empty(): return ""
	if sku == FREE: return FREE
	for id: String in _active().slots:
		if not id.is_empty() and _stock()[id].sku == sku: return id
	for id: String in _stock():
		if id not in _wall and _stock()[id].sku == sku: return id
	return ""


func inventory() -> Array:
	var result: Array = []
	for id: String in _items:
		result.append(item(id))
	return result


func item(id: String) -> Dictionary:
	if _owner.is_empty(): return {}
	var result: Dictionary
	if id == FREE and not _borrowed.has(FREE):
		result = _new_item(FREE, FREE, "body")
	elif _items.has(id):
		result = _items[id].duplicate()
	elif _borrowed.has(id):
		result = _borrowed[id].duplicate()
	else:
		return {}
	var mods: Array = []
	if result.source == "loan":
		if result.has("mods"):
			mods = result.mods.duplicate()
	else:
		for part: Dictionary in _parts.values():
			if part.mounted == id: mods.append(part.sku)
	result.mods = mods
	result.ammo_source = Bench.restriction(result.sku)
	if result.source == "loan" and result.ammo_source == "reserve":
		result.ammo_source = "range"
	result.on_wall = id in _wall
	return result


func hand() -> String:
	if _owner.is_empty(): return ""
	return _temporary if not _temporary.is_empty() else _active().pair[0]


func current() -> Dictionary:
	return item(hand())


func _available(id: String) -> bool:
	return not _owner.is_empty() and (id == FREE or (_stock().has(id) and id not in _wall))


func assign(index: int, id: String) -> bool:
	if _owner.is_empty() or index < 0 or index >= SLOTS.size() or id == FREE:
		return false
	if id != "" and not _available(id): return false
	var row: Array = _active().slots
	if row[index] == id: return false
	var other := row.find(id)
	if other >= 0 and id != "": row[other] = row[index]
	row[index] = id
	_wheel = 0
	return true


func hang(id: String) -> bool:
	if in_range() or not _items.has(id) or id in _wall: return false
	_changed()
	_wall.append(id)
	var pos: int = _personal.slots.find(id)
	if pos >= 0: _personal.slots[pos] = ""
	var recent: Array = _personal.pair
	if recent[0] == id:
		recent[0] = recent[1] if recent[1] != "" else FREE
		recent[1] = ""
	elif recent[1] == id:
		recent[1] = ""
	return true


func take(id: String) -> bool:
	if in_range() or id not in _wall: return false
	_wall.erase(id)
	_wheel = 0
	return true


func choose(id: String) -> bool:
	if not _available(id): return false
	var recent: Array = _active().pair
	if recent[0] == id and _temporary.is_empty(): return false
	_changed()
	if recent[0] != id:
		recent[1] = recent[0]
		recent[0] = id
	return true


func select_slot(index: int) -> bool:
	if _owner.is_empty() or index < 0 or index >= SLOTS.size(): return false
	return choose(_active().slots[index])


func swap() -> bool:
	if _owner.is_empty(): return false
	return choose(_active().pair[1])


func wheel_open() -> int:
	if _owner.is_empty() or not _temporary.is_empty(): return 0
	_serial += 1
	_wheel = _serial
	return _wheel


func wheel_close(ticket: int, index := -1) -> bool:
	if ticket <= 0 or ticket != _wheel: return false
	_wheel = 0
	return select_slot(index)


func begin_range(skus: Array = ["carbine", "sword"]) -> bool:
	return _begin_range(skus, {})


## Keep belt positions even when previewing from another loan. Only the
## personal slots identify which of several matching weapons to copy.
func practice_rack() -> Array:
	if _owner.is_empty(): return []
	var row: Array = []
	for id: String in _personal.slots:
		var sku: String = _items[id].sku if _items.has(id) and id not in _wall else ""
		row.append(sku if sku in Catalog.IDS and sku != FREE else "")
	var melee := SLOTS.find("melee")
	var free_slot := melee if row[melee] == "" else row.find("")
	if free_slot >= 0: row[free_slot] = FREE
	return row


## Drill owns admission and page changes. Reject an empty selection or
## overlapping loan before invalidating a wheel ticket or action.
func begin_practice_rack(index: int) -> bool:
	if in_range(): return false
	var row := practice_rack()
	if index < 0 or index >= row.size() or row[index] == "": return false
	# Unarmed input needs the body ID, while range contacts require a loan.
	# It remains the quick fallback even when all eight slots hold weapons.
	var loans := {}
	loans[FREE] = _new_item(FREE, FREE, "loan")
	for i in row.size():
		var sku: String = row[i]
		if sku == "" or sku == FREE: continue
		var original := item(_personal.slots[i])
		var id := _loan_id(i)
		var loan := _new_item(id, sku, "loan")
		loan.mods = original.mods
		for key: String in Bench.STYLE: loan[key] = original[key]
		row[i] = id
		loans[id] = loan
	return _start_range(row, loans, row[index])


func _loan_id(index: int) -> String:
	return "loan-%d-%d" % [_serial + 1, index]


# Drill checks the optional rack's authority. Its temporary modules live
# only on borrowed entries, never in the personal collection or record.
func _begin_range(skus: Array, fittings: Dictionary) -> bool:
	if _owner.is_empty() or in_range() or skus.is_empty() or skus.size() > SLOTS.size():
		return false
	for index in fittings:
		if not index is int or index < 0 or index >= skus.size() or not fittings[index] is Array:
			return false
	var row: Array = ["", "", "", "", "", "", "", ""]
	var loans: Dictionary = {}
	var primary := ""
	# The suit court issues one hand scanner if both personal tools
	# stayed on the rack. Other tools, including the wand, need an owner.
	var practice_tool: bool = skus.size() == 1 and skus[0] is String and skus[0] == "scanner"
	for i in skus.size():
		if not skus[i] is String or (not practice_tool and skus[i] not in Catalog.IDS) or skus[i] == FREE:
			return false
		var sku: String = skus[i]
		var id := _loan_id(i)
		var place := SLOTS.find("tool_a") if practice_tool else (2 if Catalog.profile(sku).family == "melee" else 0)
		if row[place] != "": place = row.find("")
		row[place] = id
		loans[id] = _new_item(id, sku, "loan")
		if fittings.has(i):
			if not Catalog.profile(sku, fittings[i]):
				return false
			loans[id].mods = fittings[i].duplicate()
		if primary == "": primary = id
	return _start_range(row, loans, primary)


func _start_range(row: Array, loans: Dictionary, primary: String) -> bool:
	_changed()
	_serial += 1
	_session += 1
	_loan = {"slots":row, "pair":[primary, ""]}
	_borrowed = loans
	return true


func end_range() -> bool:
	if not in_range(): return false
	_clear_session()
	return true


## Temporary draws do not change either remembered ID. The second deliberate
## command commits the blade only once the new action can start.
func quick_id() -> String:
	if _owner.is_empty(): return ""
	var row: Array = _active().slots
	for i: int in [2, 0, 1, 3, 4, 5, 6, 7]:
		var id: String = row[i]
		if id != "" and id != FREE and Catalog.profile(_stock()[id].sku).family == "melee":
			return id
	return FREE


func start_quick() -> bool:
	if _owner.is_empty() or not _temporary.is_empty(): return false
	if Catalog.profile(current().sku).family == "melee": return false
	_wheel = 0
	_temporary = quick_id()
	return true


func finish_quick(keep := false) -> bool:
	if _temporary.is_empty(): return false
	var id := _temporary
	_temporary = ""
	if keep: return choose(id)
	return true


func install(part_id: String, id: String) -> bool:
	if in_range() or not _parts.has(part_id) or not _items.has(id): return false
	var part: Dictionary = _parts[part_id]
	var target := item(id)
	if part.mounted == id or Catalog.profile(target.sku, target.mods + [part.sku]) == null:
		return false
	part.mounted = id
	_changed()
	return true


func detach(part_id: String) -> bool:
	if in_range() or not _parts.has(part_id) or _parts[part_id].mounted == "": return false
	_parts[part_id].mounted = ""
	_changed()
	return true

## A quote is a proposal for a *specific* order of this owner, not a receipt.
## Recompute at commit. No caller-supplied totals, stock counts or grants.
func quote(kind: String, sku: String, id := "", options: Dictionary = {}) -> Dictionary:
	if _owner.is_empty() or _order >= Save.MAX_ORDER: return {}
	if id != "" and not _items.has(id): return {}
	var target := item(id)
	var result := Bench.offer(kind, sku, target, options, sku in _plans)
	if result.is_empty(): return {}
	if kind == "mod" or (sku in Catalog.MODS and kind != "blueprint"):
		if _parts.size() >= Save.MAX_PARTS: return {}
	elif kind in ["buy", "craft", "order"]:
		# Leave the course's one reserved place available regardless of purchases.
		if _items.size() + Save.reserved(_items) >= Save.MAX_ITEMS: return {}
	result.merge({
		"kind":kind, "sku":sku, "id":id, "options":options.duplicate(),
		"order":_order + 1, "maker":"smith"
	})
	# Passive cooling must not invalidate the counter while the player reads it.
	target.erase("heat")
	target.erase("hot")
	var binding := JSON.stringify([_owner, result, target], "", true, true)
	result.operation_id = "arms-" + binding.sha256_text().left(32)
	return result


func fulfill(offer: Dictionary) -> Dictionary:
	for key: String in ["kind", "sku", "id", "operation_id"]:
		if not offer.get(key) is String: return {}
	if not offer.get("options") is Dictionary: return {}
	var expected := quote(offer.kind, offer.sku, offer.id, offer.options)
	if expected.is_empty() or expected != offer: return {}
	var kind: String = expected.kind
	var sku: String = expected.sku
	var id: String = expected.id
	var options: Dictionary = expected.options
	var next := _order + 1
	match kind:
		"blueprint":
			_plans.append(sku)
		"mod", "buy", "craft", "order":
			if kind == "mod" or sku in Catalog.MODS:
				var mounted := id
				id = "part-%d" % next
				var part: String = options.part if kind == "mod" else sku
				_parts[id] = {"id":id, "sku":part, "mounted":mounted, "source":kind}
				if mounted == hand() and not in_range(): _changed()
			else:
				id = "arm-%d" % next
				var thing := _new_item(id, sku, kind)
				thing.merge(options, true)
				_items[id] = thing
		"service":
			_items[id].condition = Bench.MAX_CONDITION
		"ammo":
			_items[id].reserve += expected.amount
		"customize":
			_items[id].merge(options, true)
		_: return {}
	_order = next
	return {
		"operation_id":expected.operation_id, "order":next, "kind":kind,
		"sku":sku, "id":id, "amount":expected.amount
	}


## The action clock is the only caller. A missed release consumes the same as a
## hit. Loading transfers from this item only, never the other copy of its SKU.
func blocked(id: String, m: Dictionary) -> String:
	if id != hand() or not _available(id): return "changed"
	return Catalog.supply(m, current()).reason


func _release(id: String, m: Dictionary) -> String:
	if id != hand() or not _available(id): return "changed"
	var next := Catalog.supply(m, current())
	if next.reason != "": return next.reason
	if id == FREE or m.mode in Catalog.DEFENSE: return ""
	var live: Dictionary = _stock()[id]
	for key: String in ["ammo", "reserve", "heat", "hot"]:
		live[key] = next[key]
	if m.mode != "reload": live.condition = maxi(0, live.condition - 1)
	return ""


func cool(seconds: float) -> void:
	if seconds <= 0.0 or not is_finite(seconds): return
	for id: String in _stock():
		var live: Dictionary = _stock()[id]
		if live.heat <= 0.0: continue
		var p := Catalog.profile(live.sku, item(id).mods)
		live.heat = maxf(0.0, live.heat - p.cooling * seconds)
		if live.heat <= 35.0: live.hot = false
