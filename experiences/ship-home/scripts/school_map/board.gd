# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A reading room, never a second mission desk. In particular PassengerService.offer
## makes an escrow deposit and MUST NOT be called when browsing the folio.
const Proceeds=preload("../haul/proceeds.gd")
const W = preload("words.gd")
const R = W.R
const HomePort = R.Channel
const Places = preload("../atlas_places.gd")
const Crossing = Places.Crossing
const Journey = Crossing.Journey
const Line = Journey.Line
const Card = W.Card
const Orders = preload("../drift_orders.gd")
const OreWords = preload("../drift_pay/ore_words.gd")
const Survey = preload("../surface_survey.gd")
const Cargo = preload("../contract_board.gd")
const Service = preload("../passenger_service.gd")
const L = W.L
const Yard = preload("../keel_book/rules.gd")
const BuildTrace = preload("build_trace.gd")
const SHIFTS := ["production", "repair", "replacement", "import", "export"]
const MATERIALS := ["founding", "market", "production", "delivery"]
# AccountFreight normally renews a manifest every five seconds. Allow one
# outstanding refresh, but never keep the last reply indefinitely.
const FRESH_MS := 10000
var _client: WeakRef
var _home: WeakRef
var _pilot: WeakRef
var _actor := ""
var _reading := {}
var _until := 0


func _discard() -> void:
	_reading = {}
	_until = 0


func release() -> void:
	var client = _client.get_ref() if _client else null
	if client and client.dispatch_reply.is_connected(_reply):
		client.dispatch_reply.disconnect(_reply)
	_client = null
	_home = null
	_pilot = null
	_actor = ""
	_discard()


static func _feed(h):
	var pc = h.get("computer") if h else null
	return pc.get("captain_freight") if pc else null


func listen(h) -> void:
	var feed = _feed(h)
	var client = feed.get("host") if feed else null
	if _home and _home.get_ref() == h and _client.get_ref() == client \
			and _pilot.get_ref() == h.store.pilot and _actor == h.store.pilot.actor:
		return
	release()
	if is_instance_valid(client):
		_home = weakref(h)
		_client = weakref(client)
		_pilot = weakref(h.store.pilot)
		_actor = h.store.pilot.actor
		# AccountFreight consumes its ticket first, including before the
		# very first chart is created. Attaching never renews its deadline.
		client.dispatch_reply.connect(_reply)
		_take(feed)


static func authorized(h, feed, pilot) -> bool:
	return pilot is Object and pilot.get("course") and feed and _feed(h) == feed and is_instance_valid(feed.host) \
		and feed.host.active and not feed.host.connecting and feed.account_enabled() \
		and feed.profile == h.profile and feed.account_id == pilot.actor and not pilot.actor.is_empty() \
		and feed.host.dispatch_player == pilot.actor and pilot.profile == h.profile and h.store.pilot == pilot \
		and pilot.active() and pilot.course.serial() == Yard.serial(pilot.actor) \
		and not feed.writing and not feed.busy and feed.site >= 0 and feed.site == h.computer.freight_port()


static func docked(berth: Dictionary, site: int) -> bool:
	return berth.has("departed") and berth.departed == null \
		and Yard.whole(berth.get("revision"), 0, Yard.MAX_TOTAL) and Yard.whole(berth.get("port")) \
		and berth.port == site


func _take(feed) -> void:
	_discard()
	if not feed is Object or not feed.has_method("valid_yard") or feed.yard_reading.is_empty() \
			or feed.yard_reading.pilot.get_ref() != _pilot.get_ref():
		return
	_reading = feed.yard_reading
	_until = _reading.until
	confirmed(_pilot.get_ref())


func _reply(_id: String, method: String, _data: Dictionary, _issue: String) -> void:
	if method == "manifest":
		_take(_feed(_home.get_ref()))


func confirmed(pilot) -> Dictionary:
	if _reading.is_empty():
		return {}
	var h = _home.get_ref()
	var feed = _feed(h)
	if not h or not feed is Object or not feed.has_method("valid_yard") \
			or Time.get_ticks_msec() >= _until or not pilot or pilot != _pilot.get_ref() \
			or pilot.actor != _actor or feed.host != _client.get_ref() or not feed.valid_yard(pilot, _reading):
		_discard()
		return {}
	return _reading.report


func refresh(pilot) -> void:
	var h = _home.get_ref() if _home else null
	var feed = _feed(h)
	if pilot and feed is Object and feed.has_method("refresh_yard") and feed.host == _client.get_ref() \
			and pilot == _pilot.get_ref() and pilot.actor == _actor:
		feed.refresh_yard(pilot)


# Only retain the figures used by the tour. No lots, names, receipts or serials
# from the wire go into the book. A pupil can visit before taking delivery.
static func yard_report(data: Dictionary, actor: String) -> Dictionary:
	var yard = data.get("nearshore")
	if actor.is_empty() or Yard.uuid(actor) != actor or not data.get("player_id") is String or data.player_id != actor \
			or not yard is Dictionary or not yard.get("epoch") is String or yard.epoch != HomePort.EPOCH \
			or not Yard.whole(yard.get("origin"), HomePort.HOME, HomePort.HOME) \
			or not yard.get("serial") is String or yard.serial != Yard.serial(actor) or not yard.get("booked") is bool \
			or not yard.get("stage") is String or not yard.get("owner") is String:
		return {}
	# Before the first reservation the manifest also calls the stage "reserved".
	var stage := Yard.STAGES.find(yard.stage)
	if stage < 1 or (not yard.booked and stage != 1) \
			or yard.owner != ("pilot" if yard.stage == "issued" else "yard"):
		return {}
	var fund = yard.get("fund")
	if not fund is Dictionary:
		return {}
	for key: String in ["opening", "cash", "income", "spent"]:
		if not Yard.whole(fund.get(key), 0, Yard.MAX_TOTAL):
			return {}
	if int(fund.cash) + int(fund.spent) != int(fund.opening) + int(fund.income):
		return {}
	for key: String in ["reserve", "wear", "repairs"]:
		if not Yard.whole(yard.get(key)):
			return {}
	var part := ""
	var material = yard.get("material")
	if yard.booked:
		if not material is Dictionary or not material.get("refit") is bool or not material.has("kind"):
			return {}
		if material.kind == null and material.refit:
			part = "refit"
		elif material.kind is String and material.kind in MATERIALS:
			part = material.kind
		else:
			return {}
	elif material != null:
		return {}
	# A bounded, newest-first log includes trade and repairs. Its length is
	# neither the number of completed production runs nor a live job status.
	var shifts = yard.get("shifts")
	if not shifts is Array or shifts.size() > 6:
		return {}
	var last := {}
	if not shifts.is_empty():
		var row = shifts[0]
		if not row is Dictionary or not row.get("kind") is String or row.kind not in SHIFTS \
				or not Yard.whole(row.get("units"), 1) \
				or not Yard.whole(row.get("credits"), 0, Yard.MAX_TOTAL):
			return {}
		last = {"kind":row.kind, "units":int(row.units), "credits":int(row.credits)}
	# An old or incomplete trace cannot discard an otherwise valid yard report.
	return {"booked":yard.booked, "stage":Yard.STAGES[stage], "part":part, "last":last,
		"build":BuildTrace.project(yard, stage) if yard.booked else null,
		"reserve":int(yard.reserve), "wear":int(yard.wear), "repairs":int(yard.repairs),
		"fund":{"cash":int(fund.cash), "income":int(fund.income), "spent":int(fund.spent)}}


static func interchange() -> int:
	return Line.other(HomePort.HOME, Line.ALDER)


static func _pair(source: int, dest: int) -> String:
	return W.contact(source) + "  →  " + W.contact(dest)


static func _job(data: Dictionary, name: String, icon: String, purpose: String, needs: String,
		reason: String, graduate: bool, credit := -1) -> Dictionary:
	var route := _pair(data.source, data.dest)
	var estimated: bool = credit >= 0 and credit != data.fee
	var pay := W.credits(credit if estimated else data.fee)
	var reward := Proceeds.Sheet.label("After loan payment ≈%s") % pay if estimated else Proceeds.Sheet.label("Reward · %s") % pay
	var access := reward if graduate else W.t("After graduation")
	var terms: Array[Dictionary] = [Card.entry(reward, Card.Paper.HEAD, 21, "work")]
	for part: String in needs.split("\n", false):
		terms.append(Card.entry(part, Card.Paper.INK, 20))
	for warning: String in reason.split("\n", false):
		terms.append(Card.entry(warning, Card.Paper.ROSE, 20))
	data["name"] = name
	data["purpose"] = purpose
	data["requirements"] = needs
	data["blocker"] = reason
	return {"key":data.kind + "/" + data.id, "kind":"offer", "title":name, "symbol":icon,
		"measure":route, "summary":purpose, "status":access, "price":("≈" if estimated else "+") + pay, "body":terms, "packet":data}


static func due(wait: int) -> String:
	return Card.t("Boarding") if wait == 0 else W.t("Boarding in %d:%02d") % [floori(wait / 60.0), wait % 60]


static func next_call(w) -> String:
	var visits: Array[Dictionary] = Places.timetable(HomePort.HOME, w.now, w.passage.get("plan", w.corridor))
	return due(visits[0].wait) if not visits.is_empty() else ""


static func ferry(w, ports: Dictionary) -> Dictionary:
	var home := HomePort.HOME
	var dest := interchange()
	if not ports.has(home) or not ports.has(dest):
		return {}
	var plan: String = w.passage.get("plan", w.corridor)
	var quote: Dictionary = Journey.quote(home, dest, w.now, plan)
	var calls: Array[Dictionary] = Places.timetable(home, w.now, plan)
	if quote.is_empty() or quote.legs.size() != 1 or calls.is_empty():
		return {}
	var leg: Dictionary = quote.legs[0]
	if leg.line != Line.ALDER or leg.origin != home or leg.dest != dest:
		return {}
	var ticket := Journey.t("Return ticket · %d cr   /   Transfers %d") % [quote.fare, 0]
	var when := due(leg.board - w.now)
	var timings := W.t("Sails in %s   ·   Flight %s   ·   Seats %d/%d") % [
		Journey.clock(leg.wait), Journey.clock(leg.flight), leg.free, leg.seats]
	var pier: String = Line.PIERS[leg.line]
	var name := W.place("alder")
	var message := Journey.t("Buy a return ticket at Pier %s") % pier
	if not w.passage.is_empty():
		message = Journey.t("You already have a ticket · Check at the pier")
	var body: Array[Dictionary] = [
		Card.entry(when, Card.Paper.HEAD, 21, "clock"),
		Card.entry(timings, Card.Paper.INK, 19),
		Card.entry(ticket, Card.Paper.HEAD, 19, "ticket"),
		Card.entry(message, Card.Paper.INK, 19)
	]
	var data := {"line":leg.line, "pier":pier, "source":home, "dest":dest, "name":Line.NAMES[leg.line],
		"run":leg.run, "board":leg.board, "leave":leg.leave, "arrive":leg.arrive, "free":leg.free, "seats":leg.seats,
		"fare":quote.fare}
	return {"key":"alder", "kind":"ferry", "title":name, "symbol":"ticket", "measure":_pair(home,dest),
		"summary":W.t("A public return trip. Board on foot and leave your ship and cargo at their berth."),
		"status":when, "price":W.t("Ticket %s") % W.credits(quote.fare), "body":body, "packet":data}


static func _lot(lot: Dictionary, graduate: bool, online: bool, credit := -1) -> Dictionary:
	var cargo := W.product(lot.cargo)
	var data := {"kind":"carrier" if lot.shared else "freight", "id":str(lot.id),
		"source":lot.source, "dest":lot.dest, "units":lot.units, "fee":lot.fee, "cargo":lot.cargo,
		"attempt":lot.get("attempt", 0)}
	if lot.has("collection"):
		data.book_at = lot.collection.origin
	return _job(data, "%s × %d" % [cargo, lot.units], "cargo",
			W.t("Load the shipment at %s and deliver it to %s.") % [W.contact(lot.source), W.contact(lot.dest)],
			"", "" if online else W.t("Cargo offline · Install the compression module on the lower deck."), graduate, credit)


static func _freight(ship, ports: Dictionary, out: Array, graduate: bool) -> void:
	var pc = ship.computer
	var w = ship.flight.avionics.world
	if not w.cargo_contract().is_empty():
		return
	if pc.use_shared_freight():
		# Never poll here. Only use a completed manifest for this exact pilot and berth.
		var feed = pc.captain_freight
		if not feed.ready_manifest or feed.busy or feed.writing or feed.profile != ship.profile \
				or feed.site != HomePort.HOME or pc.freight_port() != feed.site or not feed.active.is_empty() \
				or feed.service.get("status") == "active" or (not feed.account_id.is_empty() \
				and feed.account_id != ship.store.pilot.actor):
			return
		for offer: Dictionary in feed.offers:
			if offer.get("lot") != null or not offer.get("id") is String or offer.id.is_empty():
				continue
			var lot: Dictionary = pc.freight.network(offer)
			if lot.is_empty() or lot.stage != 0 or lot.fee <= 0 or lot.units <= 0 \
					or lot.dest == lot.source or not ports.has(lot.dest) or not ports.has(lot.source):
				continue
			if lot.source != feed.site and not (pc.Quay.collection(lot,feed.site) and pc.Quay.Forwarding.remote(w)):
				continue
			out.append(_lot(lot, graduate, w.devices.online()))
		return
	# Same order as the local desk. Omit NPC-only manifests, unbacked bids and
	# lots for which another ship has already taken custody.
	for outgoing: bool in [true, false]:
		for key: String in w.jobs:
			var job: Dictionary = w.jobs[key]
			if key != str(job.dest) or job.phase != "open" or job.owner != -1 \
					or job.has("manifest") or job.has("lines") or job.fee <= 0 or job.units <= 0 \
					or (job.source == HomePort.HOME) != outgoing or HomePort.HOME not in [job.source, job.dest] \
					or not ports.has(job.source) or not ports.has(job.dest) or job.source == job.dest:
				continue
			if not w.captain_quote(job, HomePort.HOME).funded \
					or Cargo.quantity(w.ports[str(job.source)], job.good) < job.units:
				continue
			var lot: Dictionary = pc.freight.local(job)
			out.append(_lot(lot, graduate, w.devices.online(), Proceeds.quote(pc, lot)))


static func _survey(a, ports: Dictionary, out: Array, graduate: bool) -> void:
	var w = a.world
	var book = w.survey
	if book.active >= 0:
		return
	for id: int in book.BRIEFS:
		var brief: Array = book.BRIEFS[id]
		var port: int = brief[0]
		if port != interchange() or not ports.has(port) or not ports.has(id) or book.reports.has(str(id)):
			continue
		var data := {"kind":"survey", "id":"sounding-" + str(id), "source":port, "dest":id,
			"fee":book.fee(id), "cells":Survey.REQUIRED, "recorded":book.surveyed(book.deferred.get(str(id), 0))}
		var needs := W.t("With sensors on, chart %d cells at %d–%d m. Return the chart to %s.") % [
			Survey.REQUIRED, int(Survey.MIN_ALT), int(Survey.MAX_ALT), W.contact(port)]
		if data.recorded > 0:
			needs += "\n" + W.t("Charted · %d / %d") % [data.recorded, Survey.REQUIRED]
		var blocked := PackedStringArray()
		if not a.enabled[2]:
			blocked.append(W.t("Power up the sensors on the bridge."))
		if not book.funded(id):
			blocked.append(Survey.Terms.t("Check back later"))
		out.append(_job(data, W.t(brief[1]), "scan", W.t(brief[2]), needs, "\n".join(blocked), graduate))


static func _seats(w, count: int) -> String:
	if w.passengers() + count > w.seat_limit:
		return L.t("Free %d seats first", "station") % count
	return ""


static func _station(a, port: int, ports: Dictionary, out: Array, graduate: bool, yard_only := false, pc = null) -> void:
	var w = a.world
	if not ports.has(port):
		return
	# Only an existing escrow is an advertised passenger contract. A candidate
	# alone can still be diverted to the public shuttle or lack funding.
	if not yard_only and w.fare_offers.has(str(port)):
		var hold: Dictionary = w.fare_offers[str(port)]
		var run := Service.Terms.quote(w, Service.candidate(w, port))
		if not run.is_empty() and hold.dest == run.dest and hold.fare == run.base_fare \
				and ports.has(run.dest) and not Service.rides_public(w, run):
			var data := {"kind":"charter", "id":run.id, "source":port, "dest":run.dest,
				"fee":run.fare, "seats":run.seats, "duration":run.duration}
			out.append(_job(data, W.t("Passenger charter"), "friends",
				W.t("Take the whole party to %s.") % W.contact(run.dest),
				W.t("Keep %d seats free. Flight time allowed · %s") % [run.seats, Journey.clock(run.duration)],
				_seats(w, run.seats), graduate))
	for job: Dictionary in w.orbital.offers(w, port):
		if yard_only and job.family != "mining":
			continue
		if job.port != port or job.target < 0 or job.target >= R.CONTACTS.size() or not Orders.TYPES.has(job.family):
			continue
		var offer := {"kind":"orbit", "id":job.id, "source":port, "dest":job.target,
			"family":job.family, "fee":job.fee, "seats":job.seats, "steps":job.steps.size(), "watch":job.slot}
		var needs := L.t("EVA suit + repair tool" if job.family == "power" else "EVA suit", "station")
		var blocked: String = _seats(w, job.seats) if a.enabled[2] else W.t("Power up the sensors on the bridge.")
		if job.family == "mining" and not w.devices.online(): blocked = OreWords.module_hint()
		var credit := -1
		if graduate and pc != null and blocked.is_empty() and w.get("finance") and w.finance.extra_enabled() and pc.freight_port() == port:
			credit = preload("../yard_finance/additional.gd").orbit_preview(pc, job).get("expected", -1)
		if job.family == "mining":
			out.append(_job(offer, OreWords.title(job), job.symbol, OreWords.goal(job),
					needs + "\n" + OreWords.tools(), blocked, graduate, credit))
			continue
		if job.seats > 0:
			needs += " · " + L.t("%d seats", "station") % job.seats
		if job.family == "assay":
			needs += " · %s × %d" % [L.t(job.steps[0].label, "station"), job.steps.size()]
		needs += "\n" + W.t("Use sensors. Return to %s for handover.") % W.contact(port)
		out.append(_job(offer, L.t(job.title, "dock"), job.symbol,
			L.t(Orders.TYPES[job.family][2].trim_suffix("."), "station"), needs, blocked, graduate, credit))


static func rows(ship, ports: Dictionary) -> Array:
	var a = ship.flight.avionics
	var graduate: bool = ship.store.pilot.course.graduated
	var out := []
	_freight(ship, ports, out, graduate)
	_survey(a, ports, out, graduate)
	# Offices at the two ends of the Alder connection and the next jump gate.
	for port: int in [HomePort.GATE, interchange(), R.GATE_CONTACT[R.CONTACTS[interchange()].sector]]:
		_station(a, port, ports, out, graduate, false, ship.computer)
	# Include only the yard's live ore offer at home.
	_station(a, HomePort.HOME, ports, out, graduate, true, ship.computer)
	if out.is_empty():
		out.append({"key":"empty", "kind":"empty", "title":W.t("No open jobs"), "symbol":"work",
			"measure":W.t("Check again next shift"), "status":W.t("Council"),
			"summary":W.t("Check your journal for work already taken. New offers depend on supplies and the next shift."),
			"price":"", "packet":{}})
	var sailing := ferry(a.world, ports)
	if not sailing.is_empty():
		out.push_front(sailing)
	return out
