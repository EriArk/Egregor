# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The issuer is the departure office. Its customer at the other end
## finances the trip. Only the customer's escrow ever changes hands here.
const Duty = preload("../registry/duty.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const Order = preload("order.gd")
const Income = preload("income.gd")
const RATE = Income.RATE


static func price(base: int, tier: int) -> int:
	return ceili(float(base * RATE[tier]) / 100.0)


# Transient. Neither a character identifier nor a quote enters the save.
# Pupils can still board immediately, without a delayed charter.
static func quote(w, run: Dictionary) -> Dictionary:
	var book = Duty.current(w)
	if run.is_empty() or (w.get("captain_duty") != null and not book):
		return {}
	var offer := run.duplicate()
	var graduate: bool = book != null and book.rank >= 0
	var trust: int = book.trust("line/%d" % run.origin) if graduate else 0
	offer.session = w.get_instance_id()
	offer.pilot = w.captain_duty.get_ref().get_instance_id() if book else 0
	offer.graduate = graduate
	offer.tier = clampi(-trust, 0, RATE.size() - 1)
	offer.base_fare = w.Service.fare(run)
	if offer.base_fare <= 0:
		return {}
	offer.fare = price(offer.base_fare, offer.tier)
	return offer


static func whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and value == int(value)


# Only new tickets have a tier. Older saves can include a non-shift party
# bound for a workshop or an older deadline. Keep their original checks.
static func valid(ticket: Dictionary, run: Dictionary, now: int, base: int, period: int, recipe: Dictionary) -> bool:
	if ticket.has("after") and not whole(ticket.after, 0, now + 1):
		return false
	var charter := ticket.has(Income.SIGNED)
	if not charter and not ticket.has("tier"):
		return whole(ticket.get("fare"), base, base)
	var fields := 6 if ticket.has("origin") else 5
	if ticket.has("tier"):
		fields += 1
	elif not ticket.has("origin"):
		return false
	if charter:
		fields += 1
		if base <= 0 or not ticket.has("after") or not whole(ticket[Income.SIGNED], run.slot * period, now) \
				or not whole(ticket.get("due"), 0, 2147483647) or ticket.due != ticket[Income.SIGNED] + run.duration:
			return false
	if ticket.has("after"):
		fields += 1
	if ticket.size() != fields or not whole(ticket.get("tier", 0), 0, RATE.size() - 1) or not ticket.get("shift") is bool \
			or ticket.shift != (not recipe.is_empty()) or ticket.get("dest") != run.dest \
			or ticket.get("slot") != run.slot or ticket.get("origin", run.origin) != run.origin:
		return false
	var pay := price(base, int(ticket.get("tier", 0)))
	if charter:
		return whole(ticket.get("fare"), pay, pay)
	var start: int = run.slot * period
	return whole(ticket.get("fare"), pay, pay) and whole(ticket.get("due"),
			start + run.duration, mini(2147483647, mini(start + period - 1, now) + run.duration))


static func normalize(w) -> void:
	for hold: Dictionary in w.fare_offers.values():
		for key in ["window", "slot", "due", "tier", "after", Income.SIGNED]:
			if hold.has(key):
				hold[key] = int(hold[key])
	for party: Dictionary in w.guest_parties.values():
		var ticket: Dictionary = party.get("ticket", {})
		for key in ["origin", "dest", "slot", "due", "tier", "fare", "after", Income.SIGNED]:
			if ticket.has(key):
				ticket[key] = int(ticket[key])
	for row: Dictionary in w.deliveries:
		if row.family == "passengers" and row.has("order"):
			row.order = int(row.order)


static func aboard(w, origin: int) -> bool:
	for party: Dictionary in w.guest_parties.values():
		if party.get("ticket", {}).get("origin") == origin:
			return true
	return false


static func can_sign(w, run: Dictionary) -> bool:
	if not run.get("graduate", false) or run.seats > w.seat_limit or aboard(w, run.origin):
		return false
	for hold: Dictionary in w.fare_offers.values():
		if hold.has("slot"):
			return false
	return true


# The original slot remains claimed across shifts. People, names and seats
# come from that departure even when it is no longer on the public board.
static func waiting(w, origin: int) -> Dictionary:
	var key := str(origin)
	var hold: Dictionary = w.fare_offers.get(key, {})
	if not hold.has("slot") or w.departures.get(key) != hold.slot:
		return {}
	var run: Dictionary = w.Service.departure(origin, int(hold.slot) * w.Service.SHIFT)
	if run.is_empty() or not w.Service.valid_ticket(hold, run, w.now) \
			or not Order.open(hold, origin, w.record.marks):
		return {}
	if hold.shift:
		run.title = w.port_service(run.dest).title + " crew"
	run.base_fare = w.Service.fare(run) if hold.has(Income.SIGNED) else Income.legacy(run)
	run.merge(hold)
	return run


static func pending(w) -> Dictionary:
	for key: String in w.fare_offers:
		if w.fare_offers[key].has("slot"):
			return waiting(w, int(key))
	return {}


# An open offer still covers the entire listed price. Return the difference
# once at signature, before moving the rest into exactly one reservation.
static func accept(w, site: int, advert: String, shown: Dictionary, advance: bool) -> bool:
	var run: Dictionary = w.Service.candidate(w, site)
	if run.is_empty() or run.id != advert or w.Service.rides_public(w, run) \
			or run.seats > w.seat_limit - w.passengers() or w.guest_parties.has(advert) \
			or w.now + run.duration > 2147483647:
		return false
	var current := quote(w, run)
	if current.is_empty() or (advance and not can_sign(w, current)):
		return false
	var key := str(site)
	if shown.is_empty():
		# Historical, non-character simulations can still board in one call.
		if advance or current.pilot != 0 or w.Service.offer(w, site).is_empty():
			return false
	elif shown != current:
		return false
	var escrow: Dictionary = w.fare_offers.get(key, {})
	if escrow != {"dest": run.dest, "fare": current.base_fare, "window": run.slot}:
		return false
	if not advance and not w.embark_party(run.id, run.title, run.seats):
		return false
	var ticket := {"dest": run.dest, "slot": run.slot, "due": w.now + run.duration,
			"shift": run.get("shift", false), "fare": current.fare, "after": Order.stamp(w, site, run.slot),
			Income.SIGNED: w.now}
	if current.graduate:
		ticket.tier = current.tier
	w.ports[str(int(run.dest))].credits += current.base_fare - current.fare
	w.departures[key] = run.slot
	if advance:
		w.fare_offers[key] = ticket
	else:
		w.fare_offers.erase(key)
		ticket.origin = site
		w.guest_parties[run.id].ticket = ticket
	if ticket.shift:
		w.Service.release_offers(w, run.dest)
	return true


static func pickup(w, site: int, shown: Dictionary) -> bool:
	var run := waiting(w, site)
	if run.is_empty() or run != shown or not w.embark_party(run.id, run.title, run.seats):
		return false
	var ticket: Dictionary = w.fare_offers[str(site)]
	w.fare_offers.erase(str(site))
	ticket.origin = site
	w.guest_parties[run.id].ticket = ticket
	return true


static func outcome(w, run: Dictionary) -> String:
	var period: int = w.Service.SHIFT
	var slot := floori(float(run[Income.SIGNED]) / period) if run.has(Income.SIGNED) else int(run.slot)
	if w.now <= run.due and w.now < (slot + 1) * period:
		return "cancelled"
	return "abandoned"


static func at_counter(h, site: int) -> bool:
	if site < 0 or not h.outside or h.flight.mode != h.flight.Mode.BERTH \
			or h.visit_berth() != h.flight.berth or h.passage_site() != site \
			or not h.store.recall.is_empty() or Identity.local(h).is_empty():
		return false
	var w = h.flight.avionics.world
	var book = Duty.current(w)
	return book != null and book == h.store.pilot.career and book.rank >= 0 \
			and h.store.pilot.course.graduated and h._station() == "departures"


# A tentative change in the live simulation is never a cancellable order.
# Match the last saved reservation, including after JSON number conversion.
static func confirmed(h, site: int) -> bool:
	var key := str(site)
	var hold: Dictionary = h.flight.avionics.world.fare_offers.get(key, {})
	var saved: Dictionary = h.store.region_state
	var prior: Dictionary = saved.get("fare_offers", {}).get(key, {})
	if not hold.has("slot") or saved.get("departures", {}).get(key) != hold.slot or prior.size() != hold.size():
		return false
	for field: String in hold:
		if prior.get(field) != hold[field]:
			return false
	return true


# Capture the obligation independently of the card. A button cannot select
# a trust event or refund amount. There is no path from a cabin to a refund.
static func observe(h, site: int, subject: Variant) -> Dictionary:
	if not subject is String or not at_counter(h, site) or not confirmed(h, site):
		return {}
	var w = h.flight.avionics.world
	var run := waiting(w, site)
	if run.is_empty() or run.id != subject or aboard(w, site):
		return {}
	return {"trip": run, "clock": w.now, "cash": w.captain_credits,
			"order": Order.next(w.record.marks, run),
			"balance": w.ports[str(int(run.dest))].credits}


static func refunded(w, old: Dictionary) -> bool:
	var run: Dictionary = old.trip
	var key := str(int(run.origin))
	return old.clock == w.now and w.departures.get(key) == run.slot \
			and not w.fare_offers.has(key) and not aboard(w, run.origin) \
			and old.cash == w.captain_credits and w.ports[str(int(run.dest))].credits == old.balance + run.fare


static func release(h, site: int, shown: Dictionary, decision: String) -> bool:
	var w = h.flight.avionics.world
	var old := observe(h, site, shown.get("id"))
	if old.is_empty() or old.trip != shown or outcome(w, old.trip) != decision:
		return false
	w.ports[str(int(old.trip.dest))].credits += old.trip.fare
	w.fare_offers.erase(str(site))
	return refunded(w, old)
