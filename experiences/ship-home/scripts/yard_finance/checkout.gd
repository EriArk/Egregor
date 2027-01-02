# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The normal cash purchase remains FleetDesk -> wallet.pay. A purpose loan
## uses only the local wallet, the existing parked slot and one home save.
const Shift = preload("../port_pay/shift.gd")
const Ledger = preload("ledger.gd")
const Fleet = preload("../fleet.gd")
const Rates = Fleet.Rates
const Parts = preload("../yard_catalog.gd")
const Turnover = preload("../haul/turnover.gd")


# For delivery, protect the signed empty return as well as the wallet's
# normal safe destination. This is a floor on cash, not another fuel bill.
static func reserve(pc, job: Dictionary = {}) -> int:
	var a = pc.ship.flight.avionics
	if not is_finite(a.fuel) or a.fuel < 0 or a.fuel > Rates.Bill.CAPACITY:
		return -1
	var target: float = pc.wallet.shift_target()
	var forecast: Dictionary = job.get("hire", {}).get("forecast", {})
	if not job.is_empty() and forecast.is_empty():
		return -1
	if job.is_empty() and not a.world.deliveries.is_empty():
		var last: Dictionary = a.world.deliveries.back()
		if last.get("dest") == pc.freight_port() and last.has("statement"):
			forecast = last.statement.get("estimate", {})
	if not forecast.is_empty():
		if not Ledger.Haul.valid_forecast(forecast):
			return -1
		var back := ceili(float(forecast.back) / Rates.Bill.UNIT)
		target = maxf(target, back + pc.ship.flight.autopilot.RESERVE)
	if not is_finite(target) or target <= 0 or target > Rates.Bill.CAPACITY:
		return -1
	return Rates.Bill.fuel_price(a.fuel, target)


static func comparison(pc) -> Dictionary:
	var w = pc.ship.flight.avionics.world
	var cash: int = w.captain_credits
	var keep := reserve(pc)
	var terms := Ledger.offer(Ledger.HULL)
	if terms.is_empty() or keep < 0:
		return {}
	var full := Rates.compare(terms.price, cash, pc.wallet.total(), keep)
	var down := Rates.compare(terms.down, cash, cash, keep)
	if full.is_empty() or down.is_empty():
		return {}
	var debt: int = terms.principal + terms.fee
	return {"cash": full, "loan": down, "terms": terms, "debt": debt,
			"total": terms.down + debt, "work": w.finance.estimate(debt, true),
			"save": w.finance.saving_runs(full.shortfall, pc.freight_port(), w.deliveries)}


static func _ready(pc) -> bool:
	var ship = pc.ship
	var store = ship.store
	var w = ship.flight.avionics.world
	var site: int = pc.freight_port()
	var berth: int = ship.flight.berth
	return ship.profile != "" and store.owner == ship.profile and store.writable \
			and not pc.wallet.pending() and not pc.workshop.busy and not pc.captain_freight.writing \
			and site in Ledger.R.PORT_CONTACT and w.ports.has(str(site)) and Parts.eligible(pc) \
			and berth >= 0 and berth < store.BERTH_KEYS.size() and Ledger.R.BERTH_CONTACT.find(site) == berth \
			and Ledger.linked(w.finance.snapshot(), ship.profile, store.model, store.parked, store.BERTH_KEYS)


# The review is bound to identity, berth, purchase and remaining money, not
# to elapsed time. Recompute from live state before any change or save.
static func order(pc, op: String, sku := "") -> Dictionary:
	if not _ready(pc):
		return {}
	var ship = pc.ship
	var store = ship.store
	var w = ship.flight.avionics.world
	var book: Ledger = w.finance
	var q := {"finance": op, "profile": ship.profile, "hull": store.model,
			"site": pc.freight_port(), "berth": store.BERTH_KEYS[ship.flight.berth], "sku": sku}
	if op == "goal":
		if sku not in Parts.KITS:
			return {}
		q.old = book.goal()
		q.goal = {"hull": store.model, "sku": sku}
		if q.goal == q.old:
			q.goal = {}
		elif sku in ship.flight.avionics.installed or pc.has_free_kit(sku):
			return {}
		return q
	if sku != Ledger.HULL:
		return {}
	if op in ["save", "loan"]:
		if store.model != Ledger.HOME or not book.contract().is_empty() or Fleet.purchase_block(pc, sku) != "":
			return {}
		if op == "save":
			q.saving = not book.saving()
			return q
		var plans := comparison(pc)
		if plans.is_empty() or not plans.loan.can_return:
			return {}
		q.terms = plans.terms
		q.funds = plans.loan
		q.yard_quote = Rates.quote(sku)
		return q
	if op == "extra" and book.pledged(sku) and (additional(w) or book.extra_enabled()):
		q.id = book.contract().id
		q.revision = book.revision()
		q.enable = not book.extra_enabled()
		return q
	if op not in ["half", "pay"] or not book.pledged(sku):
		return {}
	var keep := reserve(pc)
	var cash: int = w.captain_credits
	if keep < 0 or cash <= keep:
		return {}
	var amount := mini(book.remaining(), cash - keep)
	if op == "half":
		amount = floori(amount * 0.5)
	if amount <= 0:
		return {}
	q.id = book.contract().id
	q.due = book.remaining()
	q.funds = Rates.compare(amount, cash, cash, keep)
	return q


static func commit(pc, approved: Dictionary) -> bool:
	if not approved.get("finance") is String or not approved.get("sku") is String \
			or approved != order(pc, approved.finance, approved.sku):
		return false
	var ship = pc.ship
	var store = ship.store
	var w = ship.flight.avionics.world
	var book: Ledger = w.finance
	var port: Dictionary = w.ports[str(approved.site)]
	var before := book.snapshot()
	var cash: int = w.captain_credits
	var yard: int = port.credits
	var parked: Dictionary = store.parked
	var prior_fund := {}
	match approved.finance:
		"goal":
			book._goal = approved.goal.duplicate()
		"save":
			book._saving = approved.saving
		"loan":
			if not book._sign(ship.profile, approved.site, approved.berth, w.now, approved.terms):
				return false
			w.captain_credits -= approved.terms.down
			port.credits += approved.terms.price
			store.parked = parked.duplicate(true)
			store.parked[approved.sku] = Fleet.build_order(store, ship.flight.berth)
			# The lender's principal stays with the yard. Only the down payment is personal.
			prior_fund = Turnover.sale(w, approved.site, yard, approved.terms.price, approved.terms.down)
		"extra":
			if not book._toggle(w.now):
				return false
		"pay", "half":
			if book._collect(w, approved.funds.price, approved.funds.reserve, "early") == 0:
				return false
		_:
			return false
	# Refuse to charge on a partially wired build. The wallet's existing
	# save boundary also restores the systems and region caches on failure.
	var after := book.snapshot()
	if Ledger.linked(after, ship.profile, store.model, store.parked, store.BERTH_KEYS) \
			and w.snapshot().get("finance", {}) == after and pc.wallet._save():
		return true
	Turnover.rollback(w, prior_fund)
	book.restore(before)
	w.captain_credits = cash
	port.credits = yard
	store.parked = parked
	return false


# The counter must not advertise a standing instruction until both settlement
# adapters are present. The director opts in only on the integrated build.
static func additional(w) -> bool:
	return w.has_method("yard_repayment_version") and w.yard_repayment_version() == 1


static func _owner(pc) -> bool:
	var h = pc.ship
	var w = h.flight.avionics.world
	var book: Ledger = w.finance
	return additional(w) and book.extra_enabled() and h.store.writable and not pc.wallet.pending() \
			and not pc.captain_freight.writing and not h.flight.remote_helm and not h.crew.bridge.guest \
			and h.profile == h.store.owner and h.profile == book.contract().profile \
			and Ledger.linked(book.snapshot(), h.profile, h.store.model, h.store.parked, h.store.BERTH_KEYS)


# The full current service bill is a cash floor. Only incremental wear and
# consumed fuel enter the job's cost. Never subtract the same fuel twice.
static func _service(pc) -> Dictionary:
	var a = pc.ship.flight.avionics
	var keep := reserve(pc)
	if keep < 0:
		return {}
	var bill := Rates.Bill.quote(a, pc.ship.store.model, "service")
	var due := Rates.Bill.total(bill)
	if not Rates.Bill.valid(bill, "service", due) and not (due == 0 and bill.fill == 0 \
			and bill.rack == Rates.Bill.MAGAZINE and bill.parts.all(func(n): return n == Rates.Bill.UNDAMAGED)):
		return {}
	return {"reserve": maxi(keep, due), "repair": Rates.Bill.repair_price(bill.parts),
			"rack": bill.rack, "tank": bill.tank}


# Exact boundary inside Shift.finish, on either side of the wage transfer.
static func before_inspection(pc, terms: Dictionary) -> Dictionary:
	var w = pc.ship.flight.avionics.world
	if not _owner(pc) or terms.get("id") != Shift.JOB or terms.get("pay") != Shift.WAGE \
			or terms.get("pilot") != pc.ship.profile or terms.get("site") != pc.freight_port() \
			or terms.get("payer") not in [terms.site, Shift.gate(terms.site)]:
		return {}
	var site := str(terms.site)
	var payer := str(terms.payer)
	if not w.ports.has(site) or not w.ports.has(payer):
		return {}
	var port: Dictionary = w.ports[site]
	if port.get(Shift.KEY, {}).get("last", {}).get("at", -1) != terms.last:
		return {}
	return {"site": terms.site, "payer": terms.payer, "prior": terms.last, "at": w.now,
			"from": w.ports[payer].credits, "to": w.captain_credits, "finance": w.finance.snapshot()}


static func after_inspection(pc, before: Dictionary, receipt: Dictionary) -> int:
	var w = pc.ship.flight.avionics.world
	if before.is_empty() or not _owner(pc) or before.finance != w.finance.snapshot() \
			or before.at != w.now or before.site != pc.freight_port() or before.prior >= w.now \
			or w.captain_credits != before.to + Shift.WAGE \
			or w.ports[str(before.payer)].credits != before.from - Shift.WAGE:
		return 0
	var port: Dictionary = w.ports[str(before.site)]
	if not is_same(port.get(Shift.KEY, {}).get("last"), receipt) or not Shift.valid(port, before.site, w.now) \
			or receipt.at != w.now or receipt.payer != before.payer:
		return 0
	var keep: int = _service(pc).get("reserve", -1)
	return w.finance._extra_payment(w, "inspection/%d" % before.site, receipt.at, Shift.WAGE, keep)


# Escrowed station orders only. Ignore radio incidents, story rescues,
# combat, passengers, personal sales and every pre-instruction contract.
static func depart(pc) -> void:
	var w = pc.ship.flight.avionics.world
	if not _owner(pc):
		return
	var orbit = w.orbital
	var job: Dictionary = orbit.job
	if job.is_empty() or job.slot < 0 or job.port != pc.freight_port() or orbit.done != 0 \
			or not Turnover.DriftRate.has_escrow(orbit._terms.get("v")) or orbit._terms.get("fee") != job.fee \
			or orbit.paid(job) or not orbit._intact(w):
		return
	w.finance._depart("%s/%d" % [job.family, job.port], job.slot, job.fee, w.now,
			pc.ship.store.model, _service(pc))


# Called inside the arrival proof, after it matched the pre-landing jobs,
# full gross credit and passengers, before the enclosing home save.
static func arrived(pc, job: Dictionary, prior_cash: int) -> int:
	var w = pc.ship.flight.avionics.world
	var book: Ledger = w.finance
	if not book.extra_enabled() or book._extra.flight.is_empty():
		return 0
	var flight: Dictionary = book._extra.flight
	var site: int = job.get("port", -1)
	var kind: String = job.get("family", "")
	var slot: int = job.get("slot", -1)
	if flight.key != "%s/%d" % [kind, site] or flight.slot != slot or flight.fee != job.get("fee") \
			or slot < 0 or not w.orbital.job.is_empty():
		return 0
	# Compare the full recovered contract below, including the exact lot
	# size and ID. A paid assay at the same berth is a different stream.
	var logged: Dictionary = w.orbital.receipts.get("%d/%s" % [site, kind], {})
	if logged.get("slot") != slot or logged.get("port") != site or logged.get("at") != w.now \
			or logged.get("family") != kind or logged.get("paid") != flight.fee \
			or not Turnover.DriftRate.has_escrow(logged.get("pay", {}).get("v")) or logged.pay.get("fee") != flight.fee \
			or not Ledger.Fund.whole(prior_cash) or w.captain_credits != prior_cash + flight.fee \
			or w.orbital.recover(logged, w.now) != job:
		return 0
	book.cancel_flight()
	if not _owner(pc) or flight.hull != pc.ship.store.model or flight.at > w.now \
			or site != pc.freight_port() or w.captain_credits < flight.fee:
		return 0
	# A service en route breaks the comparison of pre/post wear. A missing
	# cost record must never become a zero-cost job.
	var service: Dictionary = _service(pc)
	if service.is_empty() or (not w.record.maintenance.is_empty() and w.record.maintenance.back().at >= flight.at):
		return 0
	var burn := maxi(flight.meter, flight.tank - service.tank)
	var cost := ceili(burn / float(Rates.Bill.METER)) + maxi(0, service.repair - flight.repair) \
			+ maxi(0, flight.rack - service.rack) * Rates.Bill.MISSILE_PRICE
	var part := book._extra_payment(w, flight.key, slot, flight.fee - cost, service.reserve)
	book._record_orbit(logged, part)
	return part
