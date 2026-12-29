# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A posting is local to one visit. Only a confirmed stop can change the
## council book. No money, cargo, staffing mandate or reserved tram seat.
const Ledger = preload("ledger.gd")
const Watch = Ledger.Watch
const Identity = preload("../pilot_deeds/identity.gd")
const Duty = preload("../registry/duty.gd")
const Deeds = preload("../pilot_deeds/deeds.gd")


static func session(v) -> Array:
	var h = v.ship
	var stamp := Identity.local(h)
	if stamp.is_empty() or h.paused or h.get("suspended_for_focus") or h.frontier != v:
		return []
	var book = h.store.frontier
	var trip = h.flight.expedition
	var pilot = h.store.pilot
	var world = h.flight.avionics.world
	if not book.available(h) or not pilot.course.graduated or Duty.current(world) != pilot.career \
			or world.captain_duty.get_ref() != pilot or not Ledger.Rules.whole(world.now, 0, Ledger.LIMIT) \
			or not book.council.valid_for(pilot, world.now) or book.council.writing:
		return []
	if not book.at_site(h, v.id) or not v.shore.town or not trip.plan or trip.moving() \
			or trip.plan.id != trip.region or trip.selected != v.id % 6 \
			or v.id != book.site(trip.region, trip.selected) or not book.serviced(trip.plan, trip.selected) \
			or trip.plan.echoes[trip.selected] != v.entry or not book.Yards.valid_site(book, book.sites, v.id):
		return []
	stamp.append(book.council.get_instance_id())
	stamp.append(v.get_instance_id())
	return stamp


static func partners(v, job: int) -> Array[int]:
	var book = v.ship.store.frontier
	var plan = v.ship.flight.expedition.plan
	var stops: Array[int] = []
	for slot: int in book.connected(plan, v.id % 6):
		var other: int = book.site(plan.id, slot)
		if Ledger.pair(book, v.id, other) and not Watch.has(book.council.word(other), job):
			stops.append(other)
	return stops


static func offer(v, job: int, other: int) -> Dictionary:
	var book = v.ship.store.frontier
	var council: Ledger = book.council
	var local := council.word(v.id)
	if not council.pending.is_empty() or not Watch.allowed(v.ship.store.pilot.career, job) or Watch.has(local, job):
		return {}
	var now: int = v.ship.flight.avionics.world.now
	var here := Watch.reports(book, v.id, local, now)
	var there := 0
	if job in Watch.TWIN:
		if book.towing or other not in partners(v, job):
			return {}
		there = Watch.reports(book, other, council.word(other), now)
	elif other != -1:
		return {}
	if not Watch.backed(job, here, there):
		return {}
	# The actual start second belongs to the signature, not to the preview.
	return Ledger.posting(v.entry, local, v.id, other, job, 0, here, there)


static func arrived(v, order: Dictionary) -> bool:
	return v.id == Watch.goal(order) and v.contact == Watch.contact(order) and (order.step == 0 \
			or (v.ward.walk and v.ward.walk.done() and v.ward.walk.matches(v)))


static func intent(v, job: int, other: int, option: int, cancel: bool) -> Dictionary:
	var stamp := session(v)
	if stamp.is_empty() or v.contact not in ["desk", "town"] or v.nearby() != v.contact:
		return {}
	var council: Ledger = v.ship.store.frontier.council
	var order := council.pending
	if order.is_empty():
		if cancel:
			return {}
		order = offer(v, job, other)
	if order.is_empty() or order.job != job or order.peer != other:
		return {}
	if cancel:
		if option != -1:
			return {}
	elif not arrived(v, order) or not Watch.accepts(order, option):
		return {}
	return {"session": stamp, "id": v.id, "where": v.contact, "order": order.duplicate(true),
			"option": option, "cancel": cancel, "local": council.word(order.home),
			"remote": council.word(other), "last": council.last, "new": council.pending.is_empty()}


static func change(v, shown: Dictionary) -> String:
	var h = v.ship
	var book = h.store.frontier
	var wrong: String = book.t("Check the current assignment")
	if not v.confirm or v.menu.size() != 2 or not v.menu[1] is Array or v.menu[1].size() != 4 \
			or v.menu[1][0] != "ward_apply" \
			or not is_same(v.menu[1][2], shown) or not shown.get("order") is Dictionary \
			or not shown.order.get("job") is int or not shown.order.get("peer") is int \
			or not shown.get("option") is int or not shown.get("cancel") is bool:
		return wrong
	var terms := intent(v, shown.order.job, shown.order.peer, shown.option, shown.cancel)
	if terms.is_empty() or terms != shown:
		return wrong
	var next: Dictionary = terms.order
	var council: Ledger = book.council
	var now: int = h.flight.avionics.world.now
	var job: int = next.job
	var final_stop: bool = not terms.cancel and next.step + 1 == Watch.ROUTES[job].size()
	var words := Vector2i.ZERO
	var deed
	if final_stop:
		words = Watch.installed(next, terms.local, terms.remote)
		if not Watch.improved(v.entry, next.here, terms.local, words.x):
			return wrong
		if job in Watch.TWIN:
			var peer: Dictionary = h.flight.expedition.plan.echoes[next.peer % 6]
			if not Watch.improved(peer, next.there, terms.remote, words.y):
				return wrong
		deed = Deeds.watch(h, "ward", job)
		if not deed.watching():
			return wrong
	var store = h.store
	var cache := [store.tracked_job, store.region_state, store.systems, store.suit, store.meadows, store.territories]
	var previous := council.pending
	var owner := council.owner
	var tag := council.key()
	council.writing = true
	if final_stop:
		council.records[next.home] = words.x
		if job in Watch.TWIN:
			council.records[next.peer] = words.y
	if terms.cancel or final_stop:
		council.pending = {}
		if store.tracked_job == tag:
			store.tracked_job = ""
	else:
		if terms.new:
			next.started = now
		if next.step == 0:
			next.choice = terms.option
		next.step += 1
		council.pending = next
		if terms.new and store.tracked_job.is_empty():
			store.tracked_job = council.key()
	council.last = 0 if council.empty() else now
	council.owner = "" if council.empty() else store.pilot.actor
	var saved: bool = deed.save() if final_stop else store.save(h.rows)
	council.writing = false
	if saved:
		if terms.cancel or final_stop:
			council.arrived(book, Watch.goal(previous))
		return ""
	if final_stop:
		_restore(council, next.home, terms.local)
		if job in Watch.TWIN:
			_restore(council, next.peer, terms.remote)
	council.pending = previous
	council.owner = owner
	council.last = terms.last
	store.tracked_job = cache[0]
	store.region_state = cache[1]
	store.systems = cache[2]
	store.suit = cache[3]
	store.meadows = cache[4]
	store.territories = cache[5]
	return book.t("Save failed. Nothing changed.")


static func _restore(council: Ledger, id: int, word: int) -> void:
	if word == 0:
		council.records.erase(id)
	else:
		council.records[id] = word
