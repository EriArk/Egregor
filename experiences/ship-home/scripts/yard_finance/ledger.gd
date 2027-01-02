# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local purchase per Bison slot. The loan is a transfer from the bank
## to the yard, never an inflow to the pilot. No clock or login callbacks.
const Rates = preload("../yard_pricing/rates.gd")
const Haul = preload("../haul/tariff.gd")
const Fund = Haul.Fund
const DriftRate = preload("../drift_pay/rate.gd")
const R = Haul.R
const V := 1
const CAPITAL := 300_000
const WINDOW := 8
const INSPECTION_KEY := "port_pay"
const HULL := "bison"
const HOME := "saucer"
# The ledger layout and the signed schedule version are independent.
# Acceptance of a historical schedule never authorises a new sale.
const SHARE := 25
const SIGNED_V1 := {"v": 1, "sku": HULL, "price": 400_000, "down": 100_000,
		"principal": 300_000, "fee": 24_000, "share": SHARE}
const SIGNED_V2 := {"v": 2, "sku": HULL, "price": 80_000, "down": 20_000,
		"principal": 60_000, "fee": 4_800, "share": SHARE}

var _contract: Dictionary = {}
var _latest: Dictionary = {}
var _trips: Array = []
var _goal: Dictionary = {}
var _saving := false
var _extra: Dictionary = {}


static func offer(sku: String) -> Dictionary:
	if sku != HULL or sku not in Rates.SELLABLE:
		return {}
	var price: int = Rates.quote(sku).price
	var down := ceili(price * 0.25)
	var principal := price - down
	var terms := {"v": SIGNED_V2.v, "sku": sku, "price": price, "down": down,
			"principal": principal, "fee": ceili(principal * 0.08), "share": SHARE}
	# A changed price needs its own schedule and capital check.
	return terms if terms == SIGNED_V2 and principal <= CAPITAL else {}


static func _name(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length() <= 256


# Separate, revocable early-payment instruction. The signed freight loan and
# its existing receipts retain their v1 shape, even after opting in.
const JOBS := ["inspection", "power", "recorder", "rescue", "assay", "mining"]


static func _stream(key: Variant) -> bool:
	if not _name(key):
		return false
	var fields: PackedStringArray = key.split("/")
	if fields.size() != 2 or fields[0] not in JOBS or not fields[1].is_valid_int():
		return false
	var site := int(fields[1])
	if str(site) != fields[1] or site not in R.PORT_CONTACT:
		return false
	if fields[0] == "mining":
		return R.services_hulls(site) and R.CONTACTS[site].get("shipyard", false)
	return fields[0] == "inspection" or R.CONTACTS[site].kind == "station" \
			or (fields[0] == "assay" and R.services_hulls(site) and R.CONTACTS[site].kind == "island")


static func _valid_extra(data: Variant, c: Dictionary) -> bool:
	if not data is Dictionary or data.size() != 5 or c.is_empty() \
			or not Fund.whole(data.get("v"), 1, 1) or not Fund.whole(data.get("change"), 1) \
			or not Fund.whole(data.get("at"), int(c.at)) or not data.get("seen") is Dictionary \
			or not data.get("flight") is Dictionary or data.seen.size() > JOBS.size() * R.PORT_CONTACT.size():
		return false
	for key in data.seen:
		if not _stream(key) or not Fund.whole(data.seen[key]):
			return false
	var flight: Dictionary = data.flight
	if flight.is_empty():
		return true
	return int(data.change) % 2 == 1 and c.paid < c.principal + c.fee and flight.size() == 9 \
			and _stream(flight.get("key")) and not flight.key.begins_with("inspection/") \
			and Fund.whole(flight.get("slot"), int(data.seen.get(flight.key, -1)) + 1) \
			and Fund.whole(flight.get("at"), int(data.at)) and Fund.whole(flight.get("fee"), 1) \
			and flight.get("hull") in [HOME, HULL] and Fund.whole(flight.get("meter"), 0, Haul.MAX_METER) \
			and Fund.whole(flight.get("tank"), 0, Haul.Bill.FULL) \
			and Fund.whole(flight.get("repair"), 0, Haul.Bill.LIMIT) \
			and Fund.whole(flight.get("rack"), 0, Haul.Bill.MAGAZINE)


static func _valid_mark(source: String, seen: Dictionary) -> bool:
	var key := source.get_slice("/", 1) + "/" + source.get_slice("/", 2)
	var serial := source.get_slice("/", 3)
	# A more recent loss consumes its serial but does not replace the last payment.
	return _stream(key) and serial.is_valid_int() and source == "job/%s/%d" % [key, int(serial)] \
			and int(serial) >= 0 and seen.get(key, -1) >= int(serial)


static func _valid_contract(c: Variant) -> bool:
	if not c is Dictionary:
		return false
	if c.is_empty():
		return true
	if not Fund.whole(c.get("v"), 1, 2):
		return false
	var signed: Dictionary = SIGNED_V1 if c.v == 1 else SIGNED_V2
	if c.size() != signed.size() + 8:
		return false
	for key: String in signed:
		if key == "sku":
			if not c.get(key) is String or c.sku != HULL:
				return false
		elif not Fund.whole(c.get(key), signed[key], signed[key]):
			return false
	if not _name(c.get("profile")) or not _name(c.get("id")) or c.id.length() != 32 \
			or not c.id.is_valid_hex_number(false) or not _name(c.get("berth")) \
			or not Fund.whole(c.get("site")) or int(c.site) not in R.PORT_CONTACT \
			or not R.CONTACTS[int(c.site)].get("shipyard", false) or not Fund.whole(c.get("at")) \
			or not Fund.whole(c.get("paid"), 0, int(c.principal + c.fee)) \
			or not Fund.whole(c.get("count"), 0, int(c.paid)) or not c.get("last") is Dictionary:
		return false
	if c.paid == 0:
		return c.count == 0 and c.last.is_empty()
	var last: Dictionary = c.last
	if c.count < 1 or last.size() != 3 or not Fund.whole(last.get("at"), int(c.at)) \
			or not Fund.whole(last.get("amount"), 1, int(c.paid - c.count + 1)) \
			or (c.count == 1 and last.amount != c.paid) or not _name(last.get("source")):
		return false
	if last.source == "early" or last.source.begins_with("job/"):
		return true
	var parts: PackedStringArray = last.source.split("-")
	if parts.size() != 4 or parts[0] != "lot":
		return false
	for i in range(1, 4):
		if not parts[i].is_valid_int() or str(int(parts[i])) != parts[i]:
			return false
	return int(parts[1]) in R.PORT_CONTACT and int(parts[2]) in R.PORT_CONTACT \
			and parts[1] != parts[2] and int(parts[3]) <= last.at


static func valid(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	if raw.is_empty():
		return true
	if raw.size() != (7 if raw.has("extra") else 6) or not Fund.whole(raw.get("v"), V, V) or not _valid_contract(raw.get("contract")) \
			or not raw.get("saving") is bool or not raw.get("goal") is Dictionary \
			or not raw.get("latest") is Dictionary or not raw.get("trips") is Array:
		return false
	if raw.has("extra") and not _valid_extra(raw.extra, raw.contract):
		return false
	var goal: Dictionary = raw.goal
	if not goal.is_empty() and (goal.size() != 2 or not goal.get("hull") is String or goal.hull not in [HOME, HULL] \
			or not goal.get("sku") is String or goal.sku not in Rates.KITS):
		return false
	if raw.saving and not raw.contract.is_empty():
		return false
	if not raw.contract.is_empty() and not raw.contract.last.is_empty():
		var source: String = raw.contract.last.source
		if source.begins_with("job/"):
			if not _valid_mark(source, raw.get("extra", {}).get("seen", {})):
				return false
		elif source != "early":
			var born: Variant = raw.latest.get(source.get_slice("-", 2))
			if not Fund.whole(born, int(source.get_slice("-", 3))):
				return false
	if raw.latest.size() > R.PORT_CONTACT.size() or raw.trips.size() > WINDOW \
			or (raw.latest.is_empty() and not raw.trips.is_empty()):
		return false
	for site in raw.latest:
		if not site is String or not site.is_valid_int() or str(int(site)) != site \
				or int(site) not in R.PORT_CONTACT or not Fund.whole(raw.latest[site]):
			return false
	for trip in raw.trips:
		if not trip is Array or trip.size() != 3 or not Fund.whole(trip[0], -Fund.LIMIT) \
				or not Fund.whole(trip[1]) or not Fund.whole(trip[2], 0, _share(int(trip[0]))):
			return false
	return true


static func _share(net: int) -> int:
	return floori(maxi(0, net) * SHARE / 100.0)


# Extra consistency check for the director after it validates its delivery
# log. The log rotates, so the paid total can exceed the visible tail.
static func valid_region(region: Dictionary) -> bool:
	var raw: Variant = region.get("finance", {})
	if not valid(raw) or not Fund.whole(region.get("now")) or not region.get("deliveries", []) is Array:
		return false
	var c: Dictionary = raw.get("contract", {})
	var latest: Dictionary = raw.get("latest", {})
	for born in latest.values():
		if born > region.now:
			return false
	if not c.is_empty() and c.last.get("at", c.at) > region.now:
		return false
	var extra: Dictionary = raw.get("extra", {})
	if extra.get("at", 0) > region.now or extra.get("flight", {}).get("at", 0) > region.now:
		return false
	for stamp in extra.get("seen", {}).values():
		if stamp > region.now:
			return false
	var amount := 0
	var count := 0
	# Orders.escrow validates the gross agreement. Reconcile only its
	# optional local evidence with the same bank, including after payoff.
	var orbit: Variant = region.get("orbital", {})
	if not orbit is Dictionary or not orbit.get("receipts", {}) is Dictionary \
			or not orbit.get("active", {}) is Dictionary or orbit.get("active", {}).has("jobs_plus"):
		return false
	for id in orbit.get("receipts", {}):
		var row: Variant = orbit.receipts[id]
		if not row is Dictionary:
			return false
		if not row.has("jobs_plus"):
			continue
		if orbit_deposit(row) < 0 or c.is_empty() or extra.is_empty() \
				or id != "%d/%s" % [int(row.port), row.family] or row.at < c.at or row.at > region.now:
			return false
		var key := "%s/%d" % [row.family, int(row.port)]
		var p: Dictionary = row.jobs_plus
		if extra.seen.get(key, -1) != row.slot or p.change > extra.change \
				or (p.change == extra.change and p.at < extra.at) \
				or (p.change < extra.change and p.at > extra.at):
			return false
		if c.last.get("source") == p.source and (c.last.amount != p.withheld or c.last.at != p.at):
			return false
		if p.withheld > 0:
			if c.last.get("at", -1) < p.at:
				return false
			if c.last.source != p.source and (c.count < 2 or c.paid - c.last.amount < p.withheld):
				return false
			amount += int(p.withheld)
			count += 1
	# Only the first and latest port shifts remain on file. Match their
	# repayments to the instruction and, when retained, the exact bank entry.
	var ports: Variant = region.get("ports", {})
	if not ports is Dictionary:
		return false
	for site in ports:
		var port: Variant = ports[site]
		if not port is Dictionary or not port.has(INSPECTION_KEY):
			continue
		var book: Variant = port[INSPECTION_KEY]
		if not book is Dictionary:
			return false
		var collected_at := -1
		for shift in [book.get("first"),book.get("last")]:
			if not shift is Dictionary or shift.get("v") != 2:
				continue
			var key := "inspection/" + str(site)
			if c.is_empty() or not Fund.whole(shift.get("at"), int(c.at), int(region.now)) \
					or extra.get("seen", {}).get(key,-1) < shift.at or not Fund.whole(shift.get("withheld"),1):
				return false
			var source := "job/%s/%d" % [key, int(shift.at)]
			if c.last.get("source") == source and c.last.amount != shift.withheld:
				return false
			if collected_at != int(shift.at):
				amount += int(shift.withheld)
				count += 1
				collected_at = int(shift.at)
	for row in region.get("deliveries", []):
		if not row is Dictionary or not row.get("statement", {}) is Dictionary:
			return false
		var s: Dictionary = row.get("statement", {})
		if not Fund.whole(s.get("withheld", 0)):
			return false
		if s.get("withheld", 0) == 0:
			continue
		if c.is_empty() or row.get("family") != "freight" or row.get("outcome") != "Delivered" \
				or not Fund.whole(row.get("at"), int(c.at), int(region.now)) \
				or not Fund.whole(row.get("dest")) or not Fund.whole(row.get("source")) \
				or not _name(row.get("id")) or not Haul.valid_receipt(row, Fund.LIMIT) \
				or s.withheld > _share(int(row.paid - s.cost)):
			return false
		var born: int = row.id.get_slice("-", 3).to_int()
		if row.id != "lot-%d-%d-%d" % [row.source, row.dest, born] \
				or latest.get(str(int(row.dest)), -1) < born:
			return false
		amount += int(s.withheld)
		count += 1
	return amount <= c.get("paid", 0) and count <= c.get("count", 0)


static func balance(raw: Variant) -> int:
	if not valid(raw):
		return -1
	var c: Dictionary = raw.get("contract", {})
	return CAPITAL if c.is_empty() else CAPITAL - int(c.principal) + int(c.paid)


# Cross-check the same home file, including after active/parked swaps.
static func linked(raw: Variant, profile: String, active: String, parked: Dictionary, berth_keys: Array = []) -> bool:
	if not valid(raw):
		return false
	var goal: Dictionary = raw.get("goal", {})
	if not goal.is_empty() and goal.hull != active and not parked.has(goal.hull):
		return false
	var c: Dictionary = raw.get("contract", {})
	if c.is_empty():
		return true
	if not berth_keys.is_empty():
		var index := R.BERTH_CONTACT.find(int(c.site))
		if index < 0 or index >= berth_keys.size() or berth_keys[index] != c.berth:
			return false
	if c.profile != profile or parked.has(active):
		return false
	if c.paid == c.principal + c.fee:
		return active == HOME or parked.has(HOME)
	return (active == HOME and parked.has(HULL)) or (active == HULL and parked.has(HOME))


func snapshot() -> Dictionary:
	if _contract.is_empty() and _goal.is_empty() and _latest.is_empty() and not _saving:
		return {}
	var state := {"v": V, "contract": _contract, "goal": _goal, "saving": _saving,
			"latest": _latest, "trips": _trips}
	if not _extra.is_empty():
		state.extra = _extra
	return state.duplicate(true)


func restore(raw: Variant) -> bool:
	if not valid(raw):
		return false
	var copy: Dictionary = raw.duplicate(true)
	_contract = Haul.normalize(copy.get("contract", {}))
	_extra = Haul.normalize(copy.get("extra", {}))
	_goal = copy.get("goal", {})
	_saving = copy.get("saving", false)
	_latest = Haul.normalize(copy.get("latest", {}))
	_trips = copy.get("trips", [])
	for trip: Array in _trips:
		trip[0] = int(trip[0])
		trip[1] = int(trip[1])
		trip[2] = int(trip[2])
	return true


func contract() -> Dictionary:
	return _contract.duplicate(true)


func remaining() -> int:
	return 0 if _contract.is_empty() else int(_contract.principal + _contract.fee - _contract.paid)


# Estimate only. No promise to debit until there is a matching receipt,
# sufficient fuel money, and a positive, realised margin.
func forecast_payment(cycle_net: int) -> int:
	return mini(remaining(), _share(cycle_net))


func pledged(model: String) -> bool:
	return model == HULL and remaining() > 0


func saving() -> bool:
	return _saving


func goal() -> Dictionary:
	return _goal.duplicate()


func target(cash: int, available: int, reserve: int) -> Dictionary:
	if _goal.is_empty():
		return {}
	return Rates.compare(Rates.KITS[_goal.sku], cash, available, reserve)


# Called only by the yard checkout, inside the same home save as the hull.
func _sign(profile: String, site: int, berth: String, now: int, terms: Dictionary) -> bool:
	if not _contract.is_empty() or terms.is_empty() or terms != offer(HULL):
		return false
	var c := terms.duplicate()
	c.merge({"id": Crypto.new().generate_random_bytes(16).hex_encode(), "profile": profile,
			"site": site, "berth": berth, "at": now, "paid": 0, "count": 0, "last": {}})
	if not _valid_contract(c):
		return false
	_contract = c
	_saving = false
	return true


func _collect(w, amount: int, reserve: int, source: String) -> int:
	if reserve < 0 or amount <= 0 or remaining() == 0 or w.finance != self:
		return 0
	var take := mini(amount, mini(remaining(), w.captain_credits - reserve))
	if take <= 0 or w.now < _contract.last.get("at", _contract.at):
		return 0
	w.captain_credits -= take
	_contract.paid += take
	_contract.count += 1
	_contract.last = {"amount": take, "source": source, "at": w.now}
	if remaining() == 0:
		cancel_flight()
	return take


# Only the director's just-settled local job can be matched. Its delivered
# lot still exists until unload_freight erases it. Neither a journal replay
# nor an account transfer, a reimbursement or a balance delta is an event.
func _settled(w, row: Dictionary) -> bool:
	if w.finance != self or w.deliveries.is_empty() or not is_same(w.deliveries.back(), row) \
			or row.get("family") != "freight" or row.get("outcome") != "Delivered" \
			or row.get("at") != w.now or not row.has("statement") or not Haul.valid_receipt(row, Fund.LIMIT) \
			or row.statement.withheld != 0 or row.statement.balance != w.captain_credits \
			or row.paid > w.captain_credits or row.get("dest") not in R.PORT_CONTACT \
			or row.get("source") not in R.PORT_CONTACT or row.dest == row.source:
		return false
	var key := str(row.get("dest"))
	var job: Dictionary = w.jobs.get(key, {})
	if job.get("phase") != "delivered" or job.get("owner") != w.CAPTAIN or not job.has("hire") \
			or job.has("lines") or job.has("manifest") or job.hire.get("owner") != w.CAPTAIN \
			or job.hire.get("currency") != "cr" or job.hire.get("unit") != "crate" \
			or job.dest != row.dest or job.source != row.get("source") or job.units != row.get("units") \
			or job.goods_value != row.get("goods_value") or job.hire.fee != row.paid \
			or job.born <= _latest.get(key, -1) or job.born > w.now:
		return false
	return row.get("id") == "lot-%d-%d-%d" % [job.source, job.dest, job.born] \
			and row.statement == Haul.receipt(job.hire, w.now, w.captain_credits)


# Synchronous, after actual credit and before the enclosing delivery save.
# Exclusions are additional costs/compensation only, never the fuel already
# in statement.cost. An unknown reserve consumes this event without a debit.
func withhold(w, row: Dictionary, reserve_cr: int, excluded_cr := 0) -> int:
	if not _settled(w, row):
		return 0
	var key := str(row.dest)
	_latest[key] = int(w.jobs[key].born)
	if reserve_cr < 0 or excluded_cr < 0:
		return 0
	var s: Dictionary = row.statement
	var net := maxi(-Fund.LIMIT, int(s.net) - mini(Fund.LIMIT, excluded_cr))
	# At handover the tank meter covers only legs already flown. Protect
	# the signed empty leg too, even when spare cash masks a loss on this
	# job. Round a single refill, with no second charge to the wallet.
	# Work collected at the buyer already includes the approach.
	var full := ceili((int(s.meter) + int(s.estimate.get("back", 0))) / float(Haul.Bill.METER))
	var margin := net - maxi(0, full - int(s.cost))
	var part := mini(_share(margin), maxi(0, w.captain_credits - reserve_cr))
	_trips.append([net, int(s.elapsed), part])
	if _trips.size() > WINDOW:
		_trips.pop_front()
	if part <= 0 or remaining() == 0 or w.jobs[key].hire.at < _contract.at:
		return 0
	var paid := _collect(w, part, reserve_cr, row.id)
	s.withheld = paid
	s.net -= paid
	s.balance -= paid
	return paid


# The savings card counts paid deliveries on complete routes from this yard.
# Match the common tail only. Old trips have no receipt key; never guess past
# a gap, another port or a different settlement. An empty result shows cash left.
func saving_runs(due: int, yard: int, rows: Array) -> Dictionary:
	if due <= 0 or not R.services_hulls(yard):
		return {}
	var total := 0
	var count := 0
	var later := {}
	var start := -1
	var returning := {}
	for i in mini(_trips.size(), rows.size()):
		var row: Dictionary = rows[-1 - i]
		if row.get("family") != "freight" or row.get("outcome") != "Delivered" \
				or not row.has("statement") or not Haul.valid_receipt(row, Fund.LIMIT):
			break
		var s: Dictionary = row.statement
		var trip: Array = _trips[-1 - i]
		if s.estimate.is_empty() or s.estimate.out <= 0 or s.meter <= 0 or s.elapsed <= 0 \
				or trip[0] != s.net + s.withheld or trip[1] != s.elapsed:
			break
		var dest := str(int(row.dest))
		var born := str(row.id).get_slice("-", 3).to_int()
		if row.id != "lot-%d-%d-%d" % [row.source, row.dest, born] \
				or (born >= later[dest] if later.has(dest) else born != _latest.get(dest, -1)) \
				or (start >= 0 and row.at > start):
			break
		later[dest] = born
		start = int(row.at - s.elapsed)
		var meter := int(s.meter)
		var paid := int(row.paid - s.withheld)
		if row.source == yard and s.estimate.back > 0:
			if returning.is_empty():
				# Actual outward burn plus only the signed empty return.
				meter += int(s.estimate.back)
			else:
				# A reverse load signed at this handover replaces the empty
				# leg. Combine both readings before rounding the one refill.
				var back: Dictionary = returning.statement
				if returning.source != row.dest or returning.at - back.elapsed != row.at:
					break
				meter += int(back.meter)
				paid += int(returning.paid - back.withheld)
				count += 1
				returning = {}
		elif row.dest == yard and returning.is_empty():
			if s.estimate.back > 0:
				returning = row
				continue
			# Booked at the buyer: the approach is already in the meter.
		else:
			break
		total += paid - ceili(meter / float(Haul.Bill.METER))
		count += 1
	if count == 0 or total < count:
		return {}
	return {"runs": ceili(due * count / float(total)), "samples": count}


# Include quiet and loss-making runs in the denominator. No synthetic
# pay rate, idle time or gross cargo turnover in the player's estimate.
func estimate(due: int, loan: bool) -> Dictionary:
	var total := 0
	var seconds := 0
	for trip: Array in _trips:
		total += int(trip[2]) if loan else int(trip[0])
		seconds += trip[1]
	if _trips.is_empty() or total < _trips.size() or due <= 0:
		return {}
	return {"runs": ceili(due * _trips.size() / float(total)),
			"seconds": ceili(due * seconds / float(total)),
			"payment": floori(total / float(_trips.size())), "samples": _trips.size()}


# This is the existing receipt's local settlement, outside the signed pay
# block. Stamping never transfers credits. An older row stays unobserved.
func _record_orbit(row: Dictionary, part: int) -> void:
	if row.has("jobs_plus") or row.slot < 0 or _extra.is_empty():
		return
	var key := "%s/%d" % [row.family, row.port]
	# Even a zero deduction needs a matching consumed event. A missing
	# flight, unverified service record or an old contract gives no evidence.
	if _extra.seen.get(key, -1) != row.slot:
		return
	row.jobs_plus = {"v": 1, "source": "job/%s/%d" % [key, row.slot], "at": row.at,
			"change": revision(), "withheld": part, "deposit": int(row.paid) - part}


static func orbit_deposit(row: Dictionary) -> int:
	var p: Variant = row.get("jobs_plus")
	if not p is Dictionary or p.size() != 6 or p.get("v") != 1 or not Fund.whole(p.get("change"), 1) \
			or int(p.change) % 2 != 1 or not Fund.whole(row.get("at")) or p.get("at") != row.at \
			or not Fund.whole(row.get("slot")) or not Fund.whole(row.get("port")) \
			or not row.get("family") is String or row.family == "inspection" \
			or not Fund.whole(row.get("paid"), 1) or not row.get("pay") is Dictionary \
			or not DriftRate.has_escrow(row.pay.get("v")) or row.pay.get("fee") != row.paid \
			or not Fund.whole(p.get("withheld"), 0, _share(int(row.paid))) \
			or not Fund.whole(p.get("deposit"), 1) or p.deposit + p.withheld != row.paid:
		return -1
	var key := "%s/%d" % [row.family, int(row.port)]
	if not _stream(key) or p.get("source") != "job/%s/%d" % [key, int(row.slot)]:
		return -1
	return int(p.deposit)


func extra_enabled() -> bool:
	return remaining() > 0 and revision() % 2 == 1


func revision() -> int:
	return int(_extra.get("change", 0))


func _toggle(now: int) -> bool:
	if remaining() <= 0 or now < _extra.get("at", _contract.at) or revision() >= Fund.LIMIT:
		return false
	_extra = {"v": 1, "change": revision() + 1, "at": now,
			"seen": _extra.get("seen", {}), "flight": {}}
	return true


# Called once at acceptance, never while drawing a list or recovering old jobs.
func _depart(key: String, slot: int, fee: int, at: int, hull: String, cost: Dictionary) -> void:
	if not extra_enabled() or cost.is_empty():
		return
	var next := _extra.duplicate()
	next.flight = {"key": key, "slot": slot, "at": at, "fee": fee, "hull": hull,
			"meter": 0, "tank": cost.tank, "repair": cost.repair, "rack": cost.rack}
	if _valid_extra(next, _contract):
		_extra = next


func cancel_flight() -> void:
	if not _extra.is_empty():
		_extra.flight = {}


func meter(before: float, after: float) -> void:
	if _extra.is_empty() or _extra.flight.is_empty():
		return
	if not is_finite(before) or not is_finite(after) or before < after or after < 0 or before > Haul.Bill.CAPACITY:
		cancel_flight()
		return
	var spent := Haul.Bill.reading(before) - Haul.Bill.reading(after)
	if _extra.flight.meter > Haul.MAX_METER - spent:
		cancel_flight()
	else:
		_extra.flight.meter += spent


# Both adapters consume an exact settled source including a zero or unknown
# result. A later refill, refund or richer balance must never reopen a receipt.
func _extra_payment(w, key: String, serial: int, net: int, reserve: int) -> int:
	if not extra_enabled() or w.finance != self or not _stream(key) or w.now < _extra.at \
			or serial <= _extra.seen.get(key, -1) or not Fund.whole(serial):
		return 0
	_extra.seen[key] = serial
	if reserve < 0 or net <= 0:
		return 0
	return _collect(w, _share(net), reserve, "job/%s/%d" % [key, serial])
