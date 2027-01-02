# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read-only Jobs+ amounts. Empty means display the original fee as a fee.
## Never merge the return value into a signed job or Shift.offer().
const Sale = preload("checkout.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const Book = Sale.Ledger
const Shift = Sale.Shift
const Bill = Sale.Rates.Bill


static func _preview(w, key: String, serial: int, fee: int, cost: int, keep: int) -> Dictionary:
	var book: Book = w.finance
	if not book.extra_enabled() or not Book._stream(key) or not Book.Fund.whole(serial) \
			or serial <= book._extra.seen.get(key, -1) or w.now < book._extra.at \
			or w.now < book.contract().last.get("at", 0) or keep < 0:
		return {}
	var available := maxi(0, int(w.captain_credits) + fee - keep)
	var part := mini(book.forecast_payment(fee - cost), available)
	return {"expected": fee - part}


# Pass the live raw Shift.offer, never its translated description. Do not
# call offer() here: that may acquire a temporary priority on port funds.
static func inspection_preview(pc, terms: Dictionary) -> Dictionary:
	var h = pc.ship
	var w = h.flight.avionics.world
	var site: int = pc.freight_port()
	if not w.get("finance") or not w.finance.extra_enabled() or pc.visiting() or site not in Book.R.PORT_CONTACT \
			or terms.get("site") != site or terms.get("model") != h.store.model or not terms.has("last") \
			or pc.access.local_only() or not h.day.ready() or not h.day.pilot.course.graduated or terms.get("actor") != h.day.pilot.actor \
			or terms.get("session") != h.day.pilot.get_instance_id():
		return {}
	var before := Sale.before_inspection(pc, terms)
	if before.is_empty() or before.from < Shift.WAGE or not Shift.valid(w.ports[str(site)], site, w.now) \
			or (before.prior >= 0 and w.now - before.prior < w.Service.SHIFT):
		return {}
	return _preview(w, "inspection/%d" % site, w.now, Shift.WAGE, 0, Sale._service(pc).get("reserve", -1))


# Only a current, eligible station offer before acceptance. Fly both ways
# with the fitted drive, no stops, no new damage and no missiles fired.
static func orbit_preview(pc, job: Dictionary) -> Dictionary:
	var f = pc.ship.flight
	var a = f.avionics
	var w = a.world
	var site: int = pc.freight_port()
	if not w.get("finance") or not w.finance.extra_enabled() or pc.visiting() or not Sale._owner(pc) \
			or Identity.local(pc.ship).is_empty() or not pc.ship.store.pilot.course.graduated \
			or pc.ship.eva.active or pc.ship.fighter.active \
			or not pc.ship.store.recall.is_empty() or not w.orbital.Pay.watch_block(pc.ship).is_empty() \
			or site not in Book.R.PORT_CONTACT or job.get("port") != site or not w.orbital.job.is_empty() \
			or not Book.Fund.whole(job.get("slot"), 0, int(w.now / w.orbital.SHIFT)) \
			or not w.orbital.TYPES.has(job.get("family")) or not job.get("id") is String \
			or not Book.Fund.whole(job.get("units", 0), 0, w.orbital.Ore.MAX_UNITS):
		return {}
	if job.slot != int(w.now / w.orbital.SHIFT) and not is_same(w.orbital._shown.get(job.get("id")), job):
		return {}
	if job != w.orbital.plan(site, job.slot, job.family, w.orbital.Pay.Rate.REVISION, job.get("units", 0)) \
			or not w.orbital.blocked(w, job).is_empty() or not f is Object or not f.has_method("landing_point") \
			or not a.enabled[2] or not a.enabled[4] or a.sustained_drive() <= 0.0 \
			or (not w.record.maintenance.is_empty() and w.record.maintenance.back().at >= w.now):
		return {}
	var service := Sale._service(pc)
	if service.is_empty() or f.berth != Book.R.BERTH_CONTACT.find(site) \
			or a.CATALOG[job.target].sector != a.sector or a.CATALOG[site].sector != a.sector:
		return {}
	var helm = f.autopilot
	var start: Vector3 = f.landing_point(f.berth)
	var target: Vector3 = helm.contact_goal(f, job.target)
	var out: Dictionary = helm.estimate(f, a.sector, start, 0.0, a.sector, target)
	var back: Dictionary = helm.estimate(f, a.sector, target, 0.0, a.sector, helm.contact_goal(f, site))
	if out.is_empty() or back.is_empty() or a.fuel < out.need or a.fuel - out.burn < back.need:
		return {}
	var burn: float = out.burn + back.burn
	if not is_finite(burn) or burn < 0.0 or burn > a.fuel:
		return {}
	# The service bill is a cash floor only. Value the combined burn once.
	var bill := Bill.quote(a, pc.ship.store.model, "service")
	bill.tank -= Bill.reading(burn)
	bill.fill = Bill.FULL - bill.tank
	var keep := maxi(service.reserve, Bill.total(bill))
	return _preview(w, "%s/%d" % [job.family, site], job.slot, job.fee, Bill.fuel_price(0.0, burn), keep)


# Read raw, validated local records. A missing orbital observation may be
# a legacy payment. Neither today's wallet nor the latest loan can price it.
static func inspection_fact(row: Dictionary, site: int) -> Dictionary:
	if site not in Book.R.PORT_CONTACT or not Shift._receipt(row, site, Book.Fund.LIMIT):
		return {}
	return {"deposit": Shift.take_home(row)}


static func orbit_fact(row: Dictionary) -> Dictionary:
	var amount := Book.orbit_deposit(row)
	return {"deposit": amount} if amount >= 0 else {}
