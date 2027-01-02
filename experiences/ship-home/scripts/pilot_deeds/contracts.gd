# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local commissions only. No dispatch data, manifest selectors or world totals
## ever enter this path. Capture the outstanding obligation before settlement.
const Receipts = preload("receipts.gd")
const SCOPES := ["arrival", "passenger", "orbit", "field", "lot", "pier", "launch", "company", "search", "connection"]


static func berth(h) -> int:
	var f = h.flight
	if f.mode != f.Mode.BERTH or f.berth < 0 or f.berth >= f.Regions.BERTH_CONTACT.size():
		return -1
	return f.Regions.BERTH_CONTACT[f.berth]


static func sample(h, scope: String, subject: Variant) -> Dictionary:
	var w = h.flight.avionics.world
	match scope:
		"passenger":
			return w.Service.Terms.observe(h, berth(h), subject)
		"arrival":
			var site := berth(h)
			if site < 0 or not h.store.recall.is_empty():
				return {}
			var tickets := {}
			for id: String in w.guest_parties:
				var party: Dictionary = w.guest_parties[id]
				var ticket: Dictionary = party.get("ticket", {})
				if ticket.get("dest", -1) != site or not ticket.has("fare") or ticket.origin == site \
						or not w.Service.Order.aboard(w, id, ticket):
					continue
				var start: int = ticket.slot * w.Service.SHIFT
				var run: Dictionary = w.Service.departure(ticket.origin, start)
				if run.get("id") == id and run.dest == site and run.seats == party.seats \
						and w.Service.valid_ticket(ticket, run, w.now) and ticket.due >= start + run.duration \
						and (ticket.has(w.Service.Income.SIGNED) or ticket.due < start + w.Service.SHIFT + run.duration):
					tickets[id] = ticket.duplicate()
					tickets[id].seats = party.seats
					tickets[id].prior = w.Service.Order.cursor(w.record.marks, ticket.origin)
			var repeats := {}
			if site == w.record.Rescue.INFIRMARY and w.replays.has(w.Replay.LARK) and w.lark_phase() == "aboard":
				repeats[w.Replay.LARK] = w.Replay.fee(w.Replay.LARK, w)
			if site == w.Ticket.ATOLL and w.replays.has(w.Ticket.CASE) and w.guest_parties.has(w.Ticket.PARTY):
				repeats[w.Ticket.CASE] = w.Replay.fee(w.Ticket.CASE, w)
			var lark: bool = site == w.record.Rescue.INFIRMARY and w.rescue_story == "aboard" \
					and not w.replays.has(w.Replay.LARK) and not w.record.marks.has("lark")
			var sella: bool = site == w.Ticket.ATOLL and w.guest_parties.has(w.Ticket.PARTY) \
					and w.record.memories.has("boarded") and not w.replays.has(w.Ticket.CASE) \
					and not w.record.marks.has("orchard")
			return {"site": site, "tickets": tickets, "replays": repeats, "lark": lark, "sella": sella,
					"orbit": _orbit(w), "clock": w.now, "cash": w.captain_credits}
		"orbit":
			return _orbit(w)
		"field":
			var team: Dictionary = w.expedition
			if team.has("duty") and not w.Trip.Orders.can_report(h, w):
				return {}
			if team.get("phase") == "lab" and team.samples == team.need and team.need in w.Trip.MASKS:
				if w.record.marks.get("field", -1) < team.slot and h.passage_site() == w.Trip.LAB:
					return {"team": team.duplicate(true), "cash": w.captain_credits}
		"connection":
			return _connection(h)
		"lot":
			return _lot(h, subject)
		"pier":
			var pier = h.store.frontier.freight
			if pier.bill.has("slip") and h.store.frontier.available(h):
				return {"bill": pier.bill.duplicate(true), "loaded": pier.loaded, "cash": w.captain_credits}
		"launch":
			var book = h.store.frontier
			var active: Dictionary = book.launches.active()
			if not active.is_empty() and book.state(active.site) == 3:
				return {"order": active, "cash": w.captain_credits}
		"company":
			var company: Dictionary = w.company.book
			if company.get("order", {}).get("stage") == "aboard" and company.flight.is_empty():
				var product: int = w.company.good(w)
				var dest: int = company.order.dest
				if berth(h) == dest:
					return {"order": company.order.duplicate(), "home": company.home, "runs": company.runs,
						"cash": company.cash, "sold": company.sold, "product": product,
						"physical": w.ports[str(dest)].stock[product], "blocked": _blocked(w, dest, product)}
		"search":
			return {"case": w.record.search_party.duplicate(true)}
	return {}


static func collect(h, scope: String, _subject: Variant, old: Dictionary, out: Receipts) -> void:
	if old.is_empty():
		return
	var w = h.flight.avionics.world
	match scope:
		"passenger":
			var trip: Dictionary = old.trip
			if berth(h) == trip.origin and w.Service.Terms.refunded(w, old):
				out.close("line/%d" % trip.origin, old.order, w.Service.Terms.outcome(w, trip))
		"arrival":
			if old.site == berth(h) and old.clock == w.now:
				_arrival(w, old, out, h)
		"orbit":
			_step(w, old, out)
		"field":
			_field(w, old, out)
		"connection":
			_rebook(h, old, out)
		"lot":
			_delivery(h, old, out)
		"pier":
			_pier(h, old, out)
		"launch":
			_launch(h, old, out)
		"company":
			_company(h, old, out)
		"search":
			_search(w, old.case, out)


static func _arrival(w, old: Dictionary, out: Receipts, h = null) -> void:
	var total := 0
	for replay: String in old.replays:
		if not w.replays.has(replay):
			total += int(old.replays[replay])
	for id: String in old.tickets:
		var t: Dictionary = old.tickets[id]
		if not w.guest_parties.has(id):
			total += int(t.fare)
	var paid := _landed(w, old.orbit, old.site)
	if paid > 0:
		total += paid
	# Compare the physical tickets with their own paid receipts, not an
	# aggregate count or the last entry in a bounded, rotating log.
	for row: Dictionary in w.record.recent:
		if row.actor != "owner" or row.site != old.site or row.at != w.now:
			continue
		if old.lark and row.id == "lark/0" and row.case == "lark" and row.track == "rescue" \
				and w.rescue_story == "delivered" and row.units == 2:
			out.earn("evacuation_finished", "lark")
			continue
		if row.track != "passengers" or row.role != "pilot":
			continue
		if old.sella and row.id == "orchard/0" and row.case == w.Ticket.CASE \
				and not w.guest_parties.has(w.Ticket.PARTY) and w.record.memories.get("arrived") == w.now:
			out.earn("passengers_arrived", "orchard")
	if w.captain_credits != old.cash + total:
		return
	if paid > 0:
		_returned(old.orbit.job, old.orbit.voice, out)
		# Gross arrival has already been matched. Preserve tickets and career proofs.
		if h and w.get("finance") and w.finance.extra_enabled():
			h.computer.YardSale.arrived(h.computer, old.orbit.job, old.cash + total - paid)
	for id: String in old.tickets:
		var t: Dictionary = old.tickets[id]
		if w.guest_parties.has(id) or t.fare <= 0 or t.seats <= 0:
			continue
		var line := "line/%d" % t.origin
		var prompt: bool = w.now <= t.due
		var status := "on time" if prompt else "late"
		for receipt: Dictionary in w.deliveries:
			if receipt.id != id or receipt.at != w.now or receipt.family != "passengers" \
					or receipt.source != t.origin or receipt.dest != t.dest or receipt.units != t.seats \
					or receipt.outcome != status or receipt.get("paid") != t.fare \
					or not w.Service.Order.witnessed(w.record, receipt, t.prior):
				continue
			out.earn("passengers_arrived", id)
			out.close(line, receipt.order, "completed" if prompt else "failed")
			if prompt:
				out.earn("transfer_kept", id)
				var shift: Dictionary = w.duty.get(str(t.dest), {})
				if t.get("shift", false) and shift.get("origin") == t.origin and shift.slot == t.slot \
						and shift.seats == t.seats and shift.until > w.now:
					out.earn("crew_assigned", id)
					out.earn("group_guided", id)
			break


static func _orbit(w) -> Dictionary:
	var orbit = w.orbital
	if orbit.job.is_empty() or orbit.paid(orbit.job):
		return {}
	var job: Dictionary = orbit.job
	# Use the same stable signal/v1 variant as Signals.plan. Labels can be
	# translated. Never rebuild the plan or search the belt for this lookup.
	var voice := -1
	if job.slot < 0:
		var signals = orbit.Signals
		voice = signals.pick(job.id + "/voice", signals.SCRIPTS[job.family].size())
	return {"job": job.duplicate(true), "voice": voice, "done": orbit.done, "ready": orbit.ready(),
			"receipt": orbit.receipt_key(job), "crew": w.guest_parties.has(orbit.CREW)}


static func _step(w, old: Dictionary, out: Receipts) -> void:
	var orbit = w.orbital
	var job: Dictionary = old.job
	if orbit.job != job or old.ready or (orbit.done & old.done) != old.done:
		return
	var added: int = orbit.done ^ old.done
	if added <= 0 or added >= (1 << job.steps.size()) or (added & (added - 1)) != 0:
		return
	# The EVA adapter already checked the fixture, real contact and reach.
	# Resolve the completed step from the changed mask, never its caption.
	var signal_job: bool = job.slot < 0
	match job.family:
		"rescue":
			if old.done == 0:
				out.earn("distress_located", job.id)
			if orbit.ready() and not old.crew and job.seats > 0 \
					and w.guest_parties.get(orbit.CREW, {}).get("seats") == job.seats:
				out.earn("aid_delivered", job.id)
			elif old.voice == 1 and added == 1 and job.steps.size() == 2: # oxygen valve
				out.earn("casualty_stabilized", job.id)
		"power":
			if orbit.ready():
				out.earn("grid_restored", job.id)
				if old.voice == 1 and job.steps.size() == 2: # seed vault
					out.earn("stock_survived", job.id)
			elif old.done == 0:
				out.earn("fault_traced", job.id)
		"assay":
			if old.done == 0:
				out.earn("vein_assayed", job.id)
			if orbit.ready() and job.steps.size() >= 2:
				out.earn("ore_sorted", job.id)
		"recorder":
			if signal_job and orbit.ready() and job.steps.size() == 3:
				out.earn("anomaly_verified", job.id)


static func _landed(w, old: Dictionary, site: int) -> int:
	if old.is_empty() or not old.ready or not w.orbital.job.is_empty() or old.job.port != site:
		return 0
	var job: Dictionary = old.job
	var row: Dictionary = w.orbital.receipts.get(old.receipt, {})
	if row.get("slot") != job.slot or row.get("family") != job.family or row.get("paid") != job.fee \
			or row.get("at") != w.now or row.get("port") != site:
		return 0
	if job.seats > 0 and (not old.crew or w.guest_parties.has(w.orbital.CREW)):
		return 0
	return job.fee


static func _returned(job: Dictionary, voice: int, out: Receipts) -> void:
	match job.family:
		"rescue":
			out.earn("evacuation_finished", job.id)
			if job.slot < 0 and job.steps.size() >= 2:
				out.earn("search_party_home", job.id)
		"recorder":
			out.earn("field_report", job.id)
		"assay":
			out.earn("lab_delivery", job.id)
			if job.steps.size() >= 3:
				out.earn("batch_verified", job.id)
		"power":
			if voice == 0 and job.steps.size() == 2: # home beacon
				out.earn("landing_lit", job.id)
	# Two independently logged endpoints: an actual EVA operation and the
	# same case physically returned to its issuing port.
	out.earn("return_route", job.id)


static func _field(w, old: Dictionary, out: Receipts) -> void:
	var team: Dictionary = old.team
	var done: Dictionary = w.expedition
	if done.get("phase") != "done" or team.slot != done.slot or done.need != team.need \
			or team.samples != done.samples or done.role != team.role or done.carrier != team.carrier \
			or w.captain_credits != old.cash + w.Trip.reward(team) or w.record.marks.get("field") != team.slot:
		return
	if not w.Trip.Orders.same_report(w, team, done):
		return
	var repeated := true
	for i in w.Trip.KEYS.size():
		var taken := int((team.samples & (1 << i)) != 0)
		if done.archive[i] != team.archive[i] + taken:
			return
		if taken and team.archive[i] == 0:
			repeated = false
	var ref: String = w.Trip.team_id(team)
	out.earn("study_replicated" if repeated else "field_report", ref)
	out.earn("lab_delivery", ref)
	if team.get("duty", {}).get("kind") == "expedition":
		out.earn("crew_assigned", ref)
	if team.role == "traverse" and team.has("rover") and team.rover.cargo == "hangar":
		out.earn("surface_survey", ref)
	if team.carrier == "private" and team.role in ["pilot", "traverse"]:
		out.earn("group_guided", ref)
	out.close("lab/orchard", team.slot + 1, "completed")


static func _search(w, old: Dictionary, out: Receipts) -> void:
	var row: Dictionary = w.record.search_party
	if old.is_empty() or old.has("later") or row.has("later") or row.size() != old.size() + 1 \
			or not w.record.Case.valid(row, w.now):
		return
	for key: String in old:
		if row.get(key) != old[key]:
			return
	if not old.has("meet") and row.has("meet") and (row.has("boot") or row.has("witness")):
		out.earn("distress_located", "orchard/search")
	if not old.has("return") and row.has("return") and row.has("meet"):
		out.earn("search_party_home", "orchard/search")
		if row.has("relay"):
			out.earn("aid_delivered", "orchard/relay")
		elif row.has("observe") and row.has("study"):
			out.earn("field_report", "orchard/naturalist")
	if not old.has("compare") and row.has("compare") and row.has("observe") and row.compare != row.observe:
		out.earn("study_replicated", "orchard/return")


static func _lot(h, key: Variant) -> Dictionary:
	var w = h.flight.avionics.world
	if not key is String or not w.jobs.has(key):
		return {}
	var job: Dictionary = w.jobs[key]
	if job.phase != "aboard" or job.owner != w.CAPTAIN or key != str(job.dest) or job.units <= 0 \
			or job.dest != berth(h) or job.dest == job.source or job.has("lines") or job.has("manifest"):
		return {}
	var stock: int = w.Board.quantity(w.ports[key], job.good)
	return {"key": key, "job": job.duplicate(true), "stock": stock, "cash": w.captain_credits,
			"debt": w.finance.remaining() if w.get("finance") else 0,
			"mark": w.record.marks.get("lot/" + key, -1), "blocked": _blocked(w, job.dest, job.good)}


static func _delivery(h, old: Dictionary, out: Receipts) -> void:
	var w = h.flight.avionics.world
	var job: Dictionary = old.job
	if w.jobs.has(old.key) or w.deliveries.is_empty() or w.freight_receipts.is_empty() \
			or job.dest != berth(h) or job.born <= old.mark or w.record.marks.get("lot/" + old.key) != job.born \
			or w.Board.quantity(w.ports[old.key], job.good) != old.stock + job.units:
		return
	var dock: Dictionary = w.freight_receipts.back()
	var slip: Dictionary = w.deliveries.back()
	var ref: String = w.Board.freight_id(job)
	if dock.carrier != w.CAPTAIN or dock.source != job.source or dock.dest != job.dest or dock.at != w.now \
			or dock.good != job.good or dock.units != job.units or slip.get("paid", 0) != w.captain_fee(job) \
			or slip.id != ref or slip.family != "freight" or slip.at != w.now or slip.units != job.units \
			or slip.source != job.source or slip.dest != job.dest or slip.goods_value != job.goods_value:
		return
	# A financed captain still earns the same work credit. Count only the
	# payment recorded for this exact signed-off lot in the same save.
	var amount: int = slip.get("statement", {}).get("withheld", 0)
	if amount < 0 or amount > slip.paid or w.captain_credits != old.cash + slip.paid - amount:
		return
	var due: int = w.finance.remaining() if w.get("finance") else 0
	if due + amount != old.debt:
		return
	if amount > 0 and (not w.get("finance") or w.finance.contract().get("last", {}) != \
			{"amount": amount, "at": w.now, "source": ref}):
		return
	# The payment is only a consistency check. No local path awards the two
	# manifest events, even if the same two contact numbers appear online.
	out.earn("market_supply", ref)
	if old.blocked and _resumed(w, job.dest):
		out.earn("exchange_restored", ref)
	if old.stock == 0 and w.supply_gap(job.dest, job.good) == 0:
		out.earn("shortage_relieved", ref)
	if job.good == w.Board.FUEL:
		out.earn("special_cargo", ref)
		if old.stock == 0:
			out.earn("line_restored", ref)
	if job.born < Receipts.Ledger.MAX_SERIAL:
		out.close("lot/" + old.key, job.born + 1, "completed")


static func _pier(h, old: Dictionary, out: Receipts) -> void:
	var book = h.store.frontier
	var w = h.flight.avionics.world
	var pier = book.freight
	var bill: Dictionary = old.bill
	if not pier.bill.is_empty() or pier.loaded or not h.frontier.active or not h.frontier.visiting \
			or w.pier_freight.get("serial") != bill.serial or w.pier_freight.get("held") != 0 \
			or not pier.valid_region({"pier_freight": w.pier_freight, "now": w.now}, h.store.drift.deadlines, h.profile):
		return
	var id: int = h.frontier.id
	if old.loaded and id == bill.receiver and not pier.receipts.is_empty():
		var row: Dictionary = pier.receipts.front()
		if row == bill.merged({"balance": old.cash + bill.fee, "at": w.now}) and row.balance == w.captain_credits:
			out.earn("special_cargo", "pier/%d" % bill.serial)
			out.close("pier", bill.serial, "completed")
	elif id == (bill.source if old.loaded else bill.receiver) and old.cash == w.captain_credits:
		# Returned to the owner or released at the office. No broken promise.
		out.close("pier", bill.serial, "cancelled")


static func _launch(h, old: Dictionary, out: Receipts) -> void:
	var book = h.store.frontier
	var logbook = book.launches
	var order: Dictionary = old.order
	var last: Dictionary = logbook.last()
	if not logbook.active().is_empty() or last.get("order") != order or last.at != h.flight.avionics.world.now:
		return
	if last.outcome == "cancel":
		out.close("launch", order.serial, "cancelled")
		return
	if last.outcome != "land" or last.refund != 0 or book.state(order.site) != 4 or book.towing \
			or order.phase not in [logbook.REDEEMED, logbook.OWN_FUEL] or order.mode == logbook.CHARTER \
			or not book.at_site(h, order.site) or h.flight.avionics.world.captain_credits != old.cash + order.shares.captain:
		return
	var ref := "launch/%d" % order.site
	out.earn("camp_supplied", ref)
	out.earn("group_guided", ref)
	if order.mode == logbook.ESCORT:
		# A real sealed-group escort qualifies even with no contact or shots.
		out.earn("ship_screened", ref)
		out.earn("convoy_protected", ref)
	out.close("launch", order.serial, "completed")


static func _company(h, old: Dictionary, out: Receipts) -> void:
	var w = h.flight.avionics.world
	var book: Dictionary = w.company.book
	var order: Dictionary = old.order
	if berth(h) != order.dest or order.units <= 0 or not book.order.is_empty() or book.runs != old.runs \
			or book.home != old.home or book.sold != old.sold + order.units or book.cash != old.cash + w.company.owner_return(order) \
			or w.ports[str(order.dest)].stock[old.product] != old.physical + order.units:
		return
	var ref := "artel/%d/%d" % [old.home, book.sold]
	out.earn("market_supply", ref)
	if old.blocked and _resumed(w, order.dest):
		out.earn("exchange_restored", ref)
	if old.physical == 0 and w.supply_gap(order.dest, old.product) == 0:
		out.earn("shortage_relieved", ref)
	if order.spent > 0 and book.hand and book.shifts > 0:
		out.earn("shift_finished", ref)
	out.close("artel/%d" % old.home, book.sold, "completed")

# A link was actually blocked on this input. A new delivery must put at
# least one full production batch within reach. No scheduled NPC shipments.
static func _blocked(w, site: int, good: int) -> bool:
	var recipe: Dictionary = w.port_service(site)
	var port: Dictionary = w.ports[str(site)]
	return not recipe.is_empty() and recipe.inputs.has(good) and port.batch_due == 0 \
			and port.stock[good] < recipe.inputs[good] and w.Yard.queued_batches(port, w.MAX_STOCK, recipe) == 0


static func _resumed(w, site: int) -> bool:
	var recipe: Dictionary = w.port_service(site)
	return not recipe.is_empty() and w.Yard.queued_batches(w.ports[str(site)], w.MAX_STOCK, recipe) > 0


# A real timetable mismatch, not a player choosing to let the clock run.
# The incoming service reached the hub AFTER the onward doors closed.
# Only a paid boarding onto the first replacement from that same pier counts.
static func _connection(h) -> Dictionary:
	var w = h.flight.avionics.world
	var passbook: Dictionary = w.passage
	if passbook.get("phase") != "transfer" or not w.Line.valid(passbook, w.now) \
			or not h.outside or not h.at_ferry_gate() or w.Trip.on_reed(w.expedition):
		return {}
	var line = w.Line
	var plan: String = passbook.get("plan", "")
	var incoming: int = line.arrival_line(passbook)
	var onward: int = line.route(passbook)
	var arrived: Dictionary = line.service(passbook.leg * line.period(incoming, plan), incoming, plan)
	var missed: Dictionary = line.service(arrived.arrive, onward, plan)
	var next: Dictionary = line.service(w.now, onward, plan)
	var site: int = h.passage_site()
	if incoming == onward or arrived.dest != site or missed.origin != site or missed.docked \
			or not next.docked or next.origin != site or next.number != missed.number + 2:
		return {}
	return {"site": site, "ticket": passbook.duplicate(), "next": next,
			"from": arrived.origin, "paid": w.ports[str(site)].credits, "clock": w.now}


static func _rebook(h, old: Dictionary, out: Receipts) -> void:
	var w = h.flight.avionics.world
	var ticket: Dictionary = w.passage
	if old.clock != w.now or not w.Line.valid(ticket, w.now) or not w.Line.travelling(ticket) \
			or ticket != old.ticket.merged({"leg": old.next.number, "phase": ticket.phase}, true) \
			or w.Line.voyage(ticket) != old.next or w.ports[str(old.site)].credits != old.paid + w.Line.FARE:
		return
	out.earn("transfer_rerouted", "connection/%d/%d/%d" % [old.from, old.site, old.next.dest])
