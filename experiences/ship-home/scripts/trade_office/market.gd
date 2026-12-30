# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Quotes use the Director's *free* balances. Only outputs can be shipped.
## In particular a sale may not re-export a factory's inputs or a named pallet.
const Duty = preload("../registry/duty.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const Line = preload("../public_line.gd")
const Board = preload("../contract_board.gd")
const TRADE := ["batch_verified", "outlet_opened", "shortage_relieved", "exchange_restored"]
const LOGISTICS := ["transfer_kept", "special_cargo", "transfer_rerouted", "line_opened", "line_restored"]
const FUEL = Board.FUEL
const WINDOW := 180
const MAX := 2147483647
const OUTLET := 1
const TRIAL := 2
const REGULAR := 4


static func t(key: String) -> String:
	return Duty.Lang.t(key, "trade-office")


static func profession(job: String) -> String:
	return "trade" if job in TRADE else "logistics"


static func authority(w, job: String) -> String:
	var book = Duty.current(w)
	if (job not in TRADE and job not in LOGISTICS) or not book or not book.can_lead(profession(job), job):
		return t("Professional level required.")
	if not Duty.allows(w, "commercial_freight"):
		return Duty.why(w, "commercial_freight")
	return ""


static func berth(h, w) -> int:
	if Identity.local(h).is_empty() or h.flight.avionics.world != w or not h.store.recall.is_empty() \
			or h.flight.mode != h.flight.Mode.BERTH or h.flight.berth < 0 \
			or h.flight.berth >= h.flight.Regions.BERTH_CONTACT.size():
		return -1
	var site: int = h.flight.Regions.BERTH_CONTACT[h.flight.berth]
	if site not in w.PORTS or (h.outside and (h.visit_berth() != h.flight.berth or h.passage_site() != site)):
		return -1
	var book = Duty.current(w)
	if not book or book != h.store.pilot.career or book.rank < 0 or not h.store.pilot.course.graduated:
		return -1
	return site


static func occupied(w) -> bool:
	return w.cargo_contract() != "" or w.company.aboard() or (w.get("workshop") and w.workshop.aboard()) or (w.expedition.get("carrier") == "private" \
			and w.expedition.get("phase") != "done")


static func hold(h, w) -> String:
	if not w.devices.online():
		return t("Install the compression module first.")
	if occupied(w):
		return t("Finish the current haul first.")
	var pc = h.get("computer")
	if pc:
		var feed = pc.captain_freight
		if feed.writing or h.instruments.radio.pending != "" or (pc.use_shared_freight() \
				and (feed.profile != h.profile or not feed.ready_manifest)):
			return t("Waiting for the freight manifest.")
		if feed.profile == h.profile and (not feed.active.is_empty() or feed.service_cargo() \
				or (feed.service.get("status") == "active" and feed.service.get("kind") in ["tanker", "transship"])):
			return t("Finish the current haul first.")
	return ""


static func issuer(w, source: int) -> String:
	return "office/%d" % w.R.CONTACTS[source].sector


static func limit(trust: int) -> int:
	# One bad leg reduces credit but never blocks the two-unit recovery work.
	return 2 if trust < 0 else (3 if trust == 0 else 4)


static func key(source: int, dest: int, good: int) -> String:
	return "%d/%d/%d" % [source, dest, good]


static func accepts(w, source: int, dest: int, good: int) -> bool:
	if source == dest or source not in w.PORTS or dest not in w.PORTS:
		return false
	if good == FUEL:
		return source == w.fuel_platform(dest)
	if good != w.PORTS[source][0] or w.port_service(source).get("inputs", {}).has(good):
		return false
	return w.port_service(dest).get("inputs", {w.PORTS[dest][1]: 1}).has(good)


static func surplus(w, source: int, good: int) -> int:
	var amount: int = w.exportable(source, good)
	if good != FUEL:
		amount -= int(w.districts.get(source, {}).get("reserve", 3))
	return maxi(0, amount)


static func demand(w, dest: int, good: int) -> int:
	var room: int = w.stock_room(dest, good)
	if room <= 0:
		return 0
	# Scheduled top-ups can replace a full canister even above the emergency
	# threshold. No second sale into space claimed by a normal order.
	if good == FUEL:
		return room
	var recipe: Dictionary = w.port_service(dest)
	var port: Dictionary = w.ports[str(dest)]
	var target: int
	if recipe.is_empty():
		var district: Dictionary = w.districts.get(dest, {})
		var use: int = w.League.shift_cost(district) if not district.is_empty() else 1
		target = int(district.get("reserve", 10)) + use
	else:
		var slots: int = w.Yard.output_slots(port, w.MAX_STOCK, recipe)
		target = mini(slots, w.Yard.BUFFER_BATCHES + 1) * int(recipe.inputs[good])
	var ahead: int = target - (w.MAX_STOCK - room)
	return mini(room, maxi(ahead, w.supply_gap(dest, good)))


static func inputs(w, site: int) -> Dictionary:
	var reserve := {}
	for good: int in w.port_service(site).get("inputs", {}):
		reserve[good] = w.reserved_exports(site, good)
	return reserve


static func running_next(w, site: int) -> bool:
	var recipe: Dictionary = w.port_service(site)
	if recipe.is_empty():
		return false
	var port: Dictionary = w.ports[str(site)]
	return w.Yard.output_slots(port, w.MAX_STOCK, recipe) > 0 \
			and w.Yard.ready(port.stock, recipe, inputs(w, site))


static func restart(w, site: int, good: int, units: int, take: bool) -> bool:
	var recipe: Dictionary = w.port_service(site)
	if recipe.is_empty():
		return false
	var port: Dictionary = w.ports[str(site)]
	if port.batch_due != 0 or port.has("melt") or running_next(w, site):
		return false
	var trial := port.duplicate(true)
	trial.stock[good] += -units if take else units
	return w.Yard.output_slots(trial, w.MAX_STOCK, recipe) > 0 \
			and w.Yard.ready(trial.stock, recipe, inputs(w, site))


static func sailing(w, source: int, line: int) -> Dictionary:
	if line < 0 or line >= Line.ROUTES.size() or source not in Line.ROUTES[line] \
			or (w.corridor == "" and line != Line.ALDER):
		return {}
	var at: int = w.now + Line.wait_at(source, w.now, line, w.corridor)
	var run := Line.service(at, line, w.corridor)
	if run.origin != source or run.leave <= w.now or run.arrive > MAX - WINDOW:
		return {}
	return run


static func pulse(w, dest: int, good: int) -> int:
	return Board.quantity(w.ports[str(dest)], good)


static func haul(w, source: int, dest: int, leg: int) -> int:
	# An indirect crossing cannot raise the price of a direct haul.
	var distance := minf(w.distance_between(leg, dest), w.distance_between(source, dest))
	return w.freight_quote(1, distance)


static func buyer(w, source: int, dest: int, good: int, price: int, hub: int) -> Dictionary:
	if not accepts(w, source, dest, good) or hub == dest:
		return {}
	var need := demand(w, dest, good)
	if need <= 0:
		return {}
	var leg := hub if hub >= 0 else source
	var fee := haul(w, source, dest, leg)
	var budget: int = w.available_credits(dest)
	# Even a long jump must leave working cash for routine local tasks.
	var affordable := floori(float(budget - w.GALLEY_FEE - w.Exchange.WAGE) / (price + fee))
	if affordable <= 0:
		return {}
	return {"dest": dest, "units": mini(need, affordable), "fee": fee,
			"before": pulse(w, dest, good), "gap": w.supply_gap(dest, good)}
