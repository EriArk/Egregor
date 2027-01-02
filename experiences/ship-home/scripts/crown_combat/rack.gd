# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Per authenticated visit. This is a firing chamber in the simulation, not
## a second profile or a way to grant items. Only Hand publishes a debit.
const Wire = preload("wire.gd")
const D = Wire.D
const U = Wire.U
const Gear = Wire.Gear
const Action = Wire.Action
const Spell = preload("res://addons/avatar/items/spell_motion.gd")
var drawn: Array = []
var reach := 0.
var stock := {}
var start := 0
var step := 1
var round_no := 0
var last := 0
var recoil := 0
var element := -1
var expires := 0
var next := 0
var chain := 0
var until := 0


func coat(index: int, tick: int) -> void:
	if index >= 0 and index < Spell.ELEMENTS.size():
		element = index
		expires = tick + Spell.Fields.LIFE


func coating(tick: int) -> String:
	if element < 0 or tick >= expires: return ""
	return Spell.ELEMENTS[element].to_lower()


func open(cmd: Array, tick: int) -> bool:
	if not Wire.valid_draw(cmd): return false
	var row := Wire.numbers(cmd)
	var id: int = row[D.ITEM]
	var known: Array = stock.get(id, [])
	# Changing slots cannot refill a weapon. A real bench operation
	# advances the kit's persistent order. Reloading away from the encounter
	# may move rounds out of this instance's reserve, never add to it.
	if not known.is_empty():
		if row[D.SKU] != known[1] or row[D.ORDER] < known[8]: return false
		var sku: String = Wire.Catalog.IDS[known[1]]
		var p := Wire.Catalog.profile(sku, Wire.fittings(known[5]))
		if row[D.AMMO] > known[2] and (tick-known[7])*Spell.STEP < p.reload: return false
		var orders: int = row[D.ORDER] - known[8]
		if row[D.WEAR] > known[4]: orders -= 1
		if orders < 0 or (orders == 0 and row[D.RESERVE] > known[3]): return false
		var gain: int = row[D.AMMO] + row[D.RESERVE] - known[2] - known[3]
		if gain > 0 and Gear.Bench.restriction(sku) != "cell":
			if orders == 0: return false
			# The bench alone defines the maximum quantity of one refill.
			var target := {"source":"buy","sku":sku,"reserve":0}
			var supply := Gear.Bench.offer("ammo",sku,target,{},false)
			if supply.is_empty() or gain > orders*int(supply.amount): return false
		var minimum := maxf(0., absf(known[6])*.01 - p.cooling * (tick-known[7])*Spell.STEP)
		if known[6] < 0 and minimum > 35.:
			row[D.HEAT] = -maxi(absi(row[D.HEAT]), maxi(3501, roundi(minimum*100.)))
		elif row[D.HEAT] >= 0: row[D.HEAT] = maxi(row[D.HEAT], roundi(minimum*100.))
	if drawn and row[D.SEQ] <= drawn[D.SEQ]: return false
	if drawn and id == 0 and drawn[D.ITEM] == 0 and drawn[D.SWING] == row[D.SWING] and round_no > 0:
		return false
	drawn = row
	var m := Wire.move(row, 1, 0)
	reach = m.reach
	if tick > until: chain = 0
	step = chain % 3 + 1 if m.family == "melee" and m.command in ["primary","light","air"] else 1
	round_no = 0
	start = tick
	return true


# Recreate just the bound hand. This transient copy is consumed by the
# same Action._commit, Loadout._release, Catalog.supply and spread code.
static func chamber(row: Array) -> Gear:
	var kit := Gear.new()
	kit.reset("island-simulation", false)
	kit._order = row[D.ORDER]
	var id := Wire.instance(int(row[D.ITEM]))
	if id == Gear.FREE: return kit
	var sku: String = Wire.Catalog.IDS[int(row[D.SKU])]
	var item := kit._new_item(id, sku, "starter" if row[D.ITEM] < 0 else "buy")
	item.ammo = int(row[D.AMMO])
	item.reserve = int(row[D.RESERVE])
	item.condition = int(row[D.WEAR])
	item.heat = absf(row[D.HEAT]) * .01
	item.hot = row[D.HEAT] < 0
	kit._items[id] = item
	for mod in Wire.fittings(int(row[D.MODS])):
		kit._parts[mod] = {"sku":mod,"mounted":id}
	if row[D.SLOT] < Wire.PAIR: kit.assign(row[D.SLOT], id)
	kit.choose(id)
	return kit


func discharge(cmd: Array, tick: int, clock: Array) -> Dictionary:
	if drawn.is_empty() or not Wire.valid_release(cmd) or cmd[U.DRAW_ID] != drawn[0] or cmd[U.ROUND] != round_no+1:
		return {}
	var m := Wire.move(drawn, step, int(cmd[U.CHARGE]))
	if m.is_empty() or cmd[U.CHARGE] > 0 and m.hold <= 0.: return {}
	if round_no > 0 and (m.interval <= 0. or round_no >= m.rounds and m.mode not in ["auto","beam"]): return {}
	# Times are absolute milliseconds on the host. Carry fractional tick
	# intervals forward instead of rounding every SMG round to a new tick.
	var now := tick * 50
	var due := start*50 + roundi(1000.*(m.windup + m.hold*m.charge + round_no*m.interval))
	due = maxi(due, next)
	if now + 25 < due: return {"wait":true}
	var kit := chamber(drawn)
	var motor := Action.new()
	motor.bind(kit)
	var flags := int(cmd[U.FLAGS])
	if flags & Wire.STEADY: motor._ground.aim_sway = Action.GROUND.aim_sway
	if flags & Wire.RETURN: motor._ground.recoil_time = Action.GROUND.recoil_time
	motor._recoil = recoil * .0001
	# Recoil belongs to the hand. Heat was already sampled at DRAW, so
	# do not cool a newly drawn weapon again for time spent holstered.
	if round_no == 0 and start*50 > last and drawn[D.ITEM] != 0:
		var live: Dictionary = kit._items[kit.hand()]
		motor._cool((start*50-last)*.001)
		live.heat = absf(drawn[D.HEAT])*.01
		live.hot = drawn[D.HEAT] < 0
		motor._cool((now-start*50)*.001)
	else:
		motor._cool(maxi(0,now-last)*.001)
	motor._ctx = Wire.context(cmd)
	motor._zone = "field"
	motor._move = m
	motor._wear_penalty(kit.current())
	motor._swing = int(drawn[D.SWING])
	motor._round = round_no
	motor._id = kit.hand()
	motor._coat = coating(tick)
	var events: Array[Dictionary] = []
	if not motor._commit(events, 0.): return {}
	last = now
	recoil = roundi(motor._recoil * 10000.)
	round_no = motor._round
	var item := kit.current()
	drawn[D.AMMO] = item.ammo
	drawn[D.RESERVE] = item.reserve
	drawn[D.WEAR] = item.condition
	drawn[D.HEAT] = Wire.heat(item)
	var id: int = drawn[D.ITEM]
	if id != 0:
		stock[id] = [id, drawn[D.SKU], item.ammo, item.reserve, item.condition, drawn[D.MODS], drawn[D.HEAT], tick, drawn[D.ORDER]]
		# The active wheel plus the current/previous pair is bounded.
		if stock.size() > Gear.SLOTS.size() + 2: stock.erase(stock.keys().front())
	chain = motor._combo
	until = tick + ceili(motor._combo_left / Spell.STEP)
	clock[4] = chain
	clock[5] = until
	var left := maxf(0., m.duration - m.windup - (round_no-1)*m.interval)
	if m.mode in ["auto","beam"]: left = m.active + m.recovery
	clock[1] = tick + ceili(left / Spell.STEP)
	next = maxi(now-25,due) + roundi(m.interval*1000.)
	return {"action":motor, "events":events, "move":m}


func snapshot() -> Array:
	return [drawn.duplicate(), stock.values().duplicate(true),
		[start,step,round_no,last,recoil,element,expires,next,chain,until]]


func restore(row: Variant, tick: int, seq: int) -> bool:
	if not row is Array or row.size()!=3 or not row[0] is Array or not row[1] is Array \
			or row[1].size()>Gear.SLOTS.size()+2 or not Wire.ints(row[2],10): return false
	if row[0]:
		if not Wire.valid_draw(row[0]) or row[0][0]>seq: return false
		drawn = Wire.numbers(row[0])
		reach = Wire.move(drawn,1,0).reach
	for rec in row[1]:
		if not Wire.ints(rec,9): return false
		var v := Wire.numbers(rec)
		if stock.has(v[0]) or v[0]==0 or v[7]<0 or v[7]>tick: return false
		if not Wire.valid_draw([1,Wire.DRAW,0,v[0],v[1],v[5],v[2],v[3],v[4],v[6],0,1,v[8]]): return false
		stock[v[0]]=v
	var a := Wire.numbers(row[2])
	start=a[0]; step=a[1]; round_no=a[2]; last=a[3]; recoil=a[4]
	element=a[5]; expires=a[6]; next=a[7]; chain=a[8]; until=a[9]
	if start<0 or start>tick or step<1 or step>3 or round_no<0 or round_no>256 or last<0 or last>tick*50 \
			or recoil<0 or recoil>120000 or element < -1 or element>=Spell.ELEMENTS.size() \
			or expires<0 or expires>tick+Spell.Fields.LIFE or next<0 or next>tick*50+500 \
			or chain<0 or chain>3 or until<0 or until>tick+80: return false
	if round_no > 0:
		if drawn.is_empty() or last < start*50: return false
		var id: int = drawn[D.ITEM]
		if id != 0 and stock.get(id) != [id, drawn[D.SKU], drawn[D.AMMO], drawn[D.RESERVE],
				drawn[D.WEAR], drawn[D.MODS], drawn[D.HEAT], int(last/50.), drawn[D.ORDER]]: return false
	return true
