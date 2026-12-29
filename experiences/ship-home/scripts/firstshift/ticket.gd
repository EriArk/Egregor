# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One journal entry per commission. The resident is paid by the district.
## A tracked job changes the captain's bearing, never the captain's wallet.
const Lang = preload("../game_language.gd")
const Recipe = preload("../plaza/recipe.gd")
const Orders = preload("orders.gd")
const Trial = Orders.Trial
const PREFIX := "frontier/shift/"
const SHOPS := ["Bakery","Chart room","Glasshouse"]
const ISSUE := ["Share with the neighbours","Post the chart","Take the trees outside"]
const DONE := ["Servings delivered · %d","The chart is on display.","Saplings planted · %d"]
const LATE := "The chart is in the archive."


static func t(s: String) -> String:
	return Lang.t(s,"frontier-shift")


static func product(card: Dictionary) -> String:
	if card.slot==Orders.Needs.BREAD:
		return Recipe.meal(card.biome)
	return t("A chart of the coast" if card.slot==Orders.Needs.CHART else "Young trees")


static func name_of(id: int, slot: int) -> String:
	return PREFIX+str(id*3+slot)


static func tracked(id: int, tag: String) -> int:
	for slot in 3:
		if tag==name_of(id,slot):
			return slot
	return -1


static func includes(orders: Orders, id: int) -> bool:
	for i in 3:
		if orders.records.has(id*3+i):
			return true
	return false


static func keys(orders: Orders, out: Dictionary) -> void:
	for code: int in orders.records:
		if orders.records[code][2] < 0:
			out[PREFIX+str(code)] = true


static func result(card: Dictionary) -> String:
	if card.slot==Orders.Needs.CHART:
		return t(LATE if card.archive_only or not card.statement.current else DONE[1])
	return t(DONE[card.slot]) % card.statement.supplied


static func next(card: Dictionary, now: int) -> String:
	match int(card.phase):
		Trial.PLEDGED: return t("Check the materials")
		Trial.WORKING:
			if not card.here:
				return t("On the ferry · %d s") % maxi(0,card.statement.when.x-now)
			return t("At work · %d s") % maxi(0,card.statement.when.y-now)
		Trial.READY: return t("File the old chart" if card.archive_only else ISSUE[card.slot])
		Trial.SERVED: return result(card)
		Trial.VACANT: return t("Choose a worker")
	return t("Already provided for")


static func page(book, ship, tag: String, past: bool) -> Dictionary:
	var code := int(tag.trim_prefix(PREFIX))
	var index: Dictionary = book.shifts.records
	if code<72 or not index.has(code) or tag!=PREFIX+str(code) or past!=(index[code][2]>=0):
		return {}
	var id := floori(code/3.)
	var slot := code%3
	var now: int = ship.flight.avionics.world.now
	var card: Dictionary = book.shifts.offer(book,id,slot,now)
	if card.is_empty():
		return {}
	var district: String = book.address(id)
	var issued := t(ISSUE[slot])
	if past:
		issued = result(card)
	elif card.archive_only:
		issued = t("File the old chart")
	return {"key":tag,"shift":slot,"frontier":id,"title":product(card)+"  ·  "+district,
			"tip":next(card,now),"goal":-1,"pay":0,"drop":"","locked":"",
			"art":"galley" if slot==0 else "receiver","origin":district,
			"endpoint":t("Trades hall")+" · "+t(SHOPS[slot]),
			"steps":[[card.name+"  ·  "+Trial.Jobs.title(card.role),true],
			[t("Check the materials"),card.phase>=Trial.WORKING],
			[t("Pay · %d cr") % card.worker.pay,card.phase>=Trial.READY],[issued,past]]}


static func pages(book, ship, out: Array, past: bool, compact: bool) -> void:
	for code: int in book.shifts.records:
		if past!=(book.shifts.records[code][2]>=0):
			continue
		var tag := PREFIX+str(code)
		if compact:
			out.append({"key":tag,"field_card":floori(code/3.)})
		else:
			var card := page(book,ship,tag,past)
			if not card.is_empty():
				out.append(card)


## Bind confirmation to the exact person, material and accepted order.
## A tide change may affect an unsigned offer. A signed one keeps its terms.
static func intent(card: Dictionary, op: String, pick := -1, recipe := -1, council := false) -> Dictionary:
	if card.is_empty():
		return {}
	var stamp := {"site":card.id,"slot":card.slot,"operation":op,"accepted":card.accepted_at,
			"need":card.need,"key":card.key,"pick":pick,"recipe":recipe,"council":council}
	match op:
		"hire":
			if not card.can_enlist or pick not in card.choices or recipe not in card.recipes:
				return {}
			if council and pick!=card.council:
				return {}
			stamp.person = card.candidates[pick].key
			stamp.amount = card.candidates[pick].cost
			stamp.links = card.profile.links
		"supply":
			if not card.can_supply:
				return {}
			stamp.method = card.supply_recipe
			stamp.person = card.actor
		"deliver":
			if not card.can_deliver:
				return {}
			stamp.archive = card.archive_only
			stamp.person = card.actor
		_: return {}
	return stamp


static func commit(v, token: Dictionary) -> String:
	var ship = v.ship
	var store = ship.store
	var book = store.frontier
	var wrong := t("The order has changed. Check it again.")
	if not token.has_all(["operation","pick","recipe","council"]) or ship.frontier!=v or ship.profile.is_empty() or ship.profile!=store.owner:
		return wrong
	if not book.available(ship):
		return book.t("Solo flight required")
	if ship.paused or not v.confirm or not v.guild.inside() or not book.at_site(ship,v.id):
		return wrong
	var slot: int = v.guild.slot(v.contact)
	if slot<0 or v.nearby()!=v.contact or token.get("site")!=v.id or token.get("slot")!=slot:
		return wrong
	var trip = ship.flight.expedition
	if not trip.plan or trip.plan.id!=trip.region or trip.region!=floori(v.id/6.) or trip.selected!=v.id%6:
		return wrong
	if not book.serviced(trip.plan,trip.selected) or trip.plan.echoes[trip.selected].key!=v.entry.key:
		return wrong
	var jobs: Orders = book.shifts
	var world = ship.flight.avionics.world
	var now: int = world.now
	var current := jobs.offer(book,v.id,slot,now)
	if token!=intent(current,token.operation,token.pick,token.recipe,token.council):
		return wrong
	if token.operation=="hire" and not token.council:
		var reason := Orders.Duty.why(world, "hire")
		if not reason.is_empty():
			return reason
	var before := [store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories]
	var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"shift",slot)
	var rollback := jobs.records.duplicate()
	var committed := false
	match token.operation:
		"hire": committed = jobs.enlist(book,v.id,slot,token.pick,token.recipe,token.council,now,world)
		"supply": committed = jobs.supply(book,v.id,slot,now)
		"deliver": committed = jobs.deliver(book,v.id,slot,now)
	if not committed:
		return wrong
	var tag := name_of(v.id,slot)
	if token.operation=="deliver":
		if store.tracked_job==tag:
			store.tracked_job = ""
	elif store.tracked_job.is_empty():
		store.tracked_job = tag
	if deed.save():
		return ""
	jobs.records = rollback
	store.tracked_job = before[0]
	store.region_state = before[1]
	store.systems = before[2]
	store.suit = before[3]
	store.meadows = before[4]
	store.territories = before[5]
	return book.t("Save failed. Nothing changed.")
