# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two messages on the existing ordered island journal. Draw names the actual
## equipped instance. Release refers to that draw, never to a victim or power.
const Action = preload("../armory/action.gd")
const Gear = Action.Loadout
const Catalog = Action.Catalog
const Save = Gear.Save
const DRAW := 9
const USE := 10
const PAIR := 8
const BODY := 9
const MAX_ID := Save.MAX_ORDER
const LIMIT := 24
const COMMANDS := ["primary", "alt", "reload"] + Catalog.MELEE_ACTIONS
const AIM := 1
const AIR := 2
const DASH := 4
const SLIDE := 8
const COVER := 16
const STEADY := 32
const RETURN := 64
const CHARGE := 10000.
const ANGLE := 100000.
const UNIT := 1000.
# Indices of the two integer vectors. The channel, never either vector,
# identifies the sender. No inventory, profile names or asset paths.
enum D { SEQ, TYPE, SLOT, ITEM, SKU, MODS, AMMO, RESERVE, WEAR, HEAT, CMD, SWING, ORDER, SIZE }
enum U { SEQ, TYPE, DRAW_ID, ROUND, CHARGE, FLAGS, MOTION, STILL, X, Y, Z, YAW_X, YAW_Y, ROLL, ENERGY, SIZE }


static func ints(row: Variant, count: int) -> bool:
	if not row is Array or row.size() != count: return false
	for value in row:
		if not (value is int or value is float) or not is_finite(value) or absf(value) > 2147483647. or value != int(value):
			return false
	return true


static func serial(id: String) -> int:
	if id == Gear.FREE: return 0
	if id == "ship-field-pulse": return -1
	if id == "ship-field-prism": return -2
	var suffix := id.trim_prefix("arm-")
	var n := suffix.to_int()
	return n if n > 0 and n <= MAX_ID and id == "arm-%d" % n else -3


static func instance(n: int) -> String:
	match n:
		0: return Gear.FREE
		-1: return "ship-field-pulse"
		-2: return "ship-field-prism"
	return "arm-%d" % n


static func parts(mods: Array) -> int:
	var result := 0
	for key in mods:
		result = result * 8 + 1 + Catalog.MODS.find(key)
	return result


static func fittings(bits: int) -> Array:
	var result := []
	while bits > 0:
		var index := (bits & 7) - 1
		if index < 0 or index >= Catalog.MODS.size(): return ["invalid"]
		result.push_front(Catalog.MODS[index])
		bits >>= 3
	return result


static func heat(item: Dictionary) -> int:
	var value := roundi(item.heat * 100.)
	return -maxi(value, 3501) if item.hot else mini(value, 9999)


# A quick blade can already be back on the wheel when a long frame ends.
# Its actual slot and attachments must still belong to the original pilot.
static func still_bound(gear: Gear, row: Array, quick: bool) -> bool:
	if gear.in_range(): return false
	if gear._order != row[D.ORDER]: return false
	var id := instance(row[D.ITEM])
	var item := gear.item(id)
	if item.is_empty() or item.on_wall or item.source == "loan" or item.sku != Catalog.IDS[row[D.SKU]] \
			or parts(item.mods) != row[D.MODS]: return false
	if id != gear.hand() and (not quick or id != gear.quick_id()): return false
	var slot: int = row[D.SLOT]
	if slot < PAIR: return gear.slots()[slot] == id
	if slot == PAIR: return gear.pair()[0] == id
	return id == Gear.FREE


static func draw(seq: int, gear: Gear, owner: String, state: Dictionary) -> Array:
	if gear == null or gear.in_range() or owner.is_empty() or gear._owner != owner or state.get("zone") != "field":
		return []
	var item := gear.current()
	if item.is_empty() or item.on_wall or item.source == "loan" or state.id != item.id or state.move.get("sku") != item.sku:
		return []
	var slot := gear.slots().find(item.id)
	# Choosing a carried item from the folio does not rewrite the wheel.
	if item.id == Gear.FREE:
		slot = BODY
	elif slot < 0:
		if gear.pair()[0] != item.id: return []
		slot = PAIR
	if item.id != gear.pair()[0] and item.id != gear.quick_id(): return []
	var row := [seq, DRAW, slot, serial(item.id), Catalog.IDS.find(item.sku), parts(item.mods),
		item.ammo, item.reserve, item.condition, heat(item), COMMANDS.find(state.move.command), state.swing, gear._order]
	return row if valid_draw(row) else []


static func valid_draw(row: Variant) -> bool:
	if not ints(row, D.SIZE) or row[0] <= 0 or row[1] != DRAW: return false
	if row[D.SKU] < 0 or row[D.SKU] >= Catalog.IDS.size() or row[D.MODS] < 0 or row[D.MODS] >= 4096: return false
	var sku: String = Catalog.IDS[int(row[D.SKU])]
	var n := int(row[D.ITEM])
	if row[D.ORDER] < maxi(n,0) or row[D.ORDER] > MAX_ID: return false
	if n < -2 or n > MAX_ID or (n == 0) != (sku == Gear.FREE): return false
	if n == -1 and sku != "pulse" or n == -2 and sku != "prism": return false
	if row[D.SLOT] < 0 or row[D.SLOT] > BODY or (row[D.SLOT] == BODY) != (n == 0): return false
	if row[D.CMD] < 0 or row[D.CMD] >= COMMANDS.size() or row[D.SWING] < 1: return false
	var p := Catalog.profile(sku, fittings(int(row[D.MODS])))
	if p == null or row[D.WEAR] < 0 or row[D.WEAR] > Gear.Bench.MAX_CONDITION: return false
	if row[D.AMMO] < 0 or row[D.AMMO] > p.capacity or row[D.RESERVE] < 0 or row[D.RESERVE] > Gear.Bench.reserve_limit(sku):
		return false
	var h := int(row[D.HEAT])
	if h < -10000 or h >= 10000 or h < 0 and h >= -3500 or p.heat == 0. and h != 0: return false
	return not move(row, 1, 0).is_empty()


static func move(row: Array, step: int, charge: int) -> Dictionary:
	return Catalog.move(Catalog.IDS[int(row[D.SKU])], COMMANDS[int(row[D.CMD])], step,
		charge / CHARGE, fittings(int(row[D.MODS])))


static func vec(p: Vector3, factor := UNIT) -> Array:
	return [roundi(p.x * factor), roundi(p.y * factor), roundi(p.z * factor)]


static func point(row: Array, i: int, factor := UNIT) -> Vector3:
	return Vector3(row[i], row[i+1], row[i+2]) / factor


static func release(seq: int, draw_id: int, e: Dictionary, context: Dictionary, traits: Dictionary,
		frame: Transform3D, covered: bool) -> Array:
	if not frame.is_finite() or absf(frame.basis.determinant()) < .01: return []
	var flags := AIM if e.aiming else 0
	if e.airborne: flags |= AIR
	if context.get("dashing",false): flags |= DASH
	if context.get("sliding",false): flags |= SLIDE
	if covered: flags |= COVER
	if traits.get("aim_sway",1.) < 1.: flags |= STEADY
	if traits.get("recoil_time",1.) < 1.: flags |= RETURN
	var row := [seq, USE, draw_id, e.round, roundi(e.charge * CHARGE), flags,
		roundi(context.get("motion",0.) * UNIT), roundi(context.get("steady",0.) * UNIT)] \
		+ vec(frame.origin) + vec(frame.basis.orthonormalized().get_euler(),ANGLE) \
		+ [floori(clampf(context.get("energy",0.),0.,100.)*100.)]
	return row if valid_release(row) else []


static func valid_release(row: Variant) -> bool:
	return ints(row, U.SIZE) and row[1] == USE and row[U.DRAW_ID] > 0 and row[0] > row[U.DRAW_ID] \
		and row[U.ROUND] > 0 and row[U.ROUND] <= 256 and row[0]-row[U.DRAW_ID] >= row[U.ROUND] \
		and row[U.ENERGY] >= 0 and row[U.ENERGY] <= 10000 and row[U.CHARGE] >= 0 and row[U.CHARGE] <= CHARGE \
		and row[U.FLAGS] >= 0 and row[U.FLAGS] < 128 and row[U.MOTION] >= 0 and row[U.MOTION] <= UNIT \
		and row[U.STILL] >= 0 and row[U.STILL] <= UNIT and point(row,U.X).distance_to(Vector3.UP) <= 2.5 \
		and absf(row[U.YAW_X]) <= 157081 and absf(row[U.YAW_Y]) <= 314160 and absf(row[U.ROLL]) <= 314160


static func frame(row: Array, feet: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(point(row,U.YAW_X,ANGLE)), feet + point(row,U.X))


static func context(row: Array) -> Dictionary:
	var flags := int(row[U.FLAGS])
	return {"zone":"field", "aiming":bool(flags & AIM), "airborne":bool(flags & AIR),
		"dashing":bool(flags & DASH), "sliding":bool(flags & SLIDE), "motion":float(row[U.MOTION])/UNIT,
		"steady":float(row[U.STILL])/UNIT, "energy":float(row[U.ENERGY])*.01}


static func numbers(row: Array) -> Array:
	var result := []
	for v in row: result.append(int(v))
	return result
