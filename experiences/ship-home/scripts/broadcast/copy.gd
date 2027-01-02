# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Presentation of a fresh Edition.build card for its pilot. Never authorize
## a link here. The caller retains the original card for Edition.resolve.
const Names = preload("names.gd")
const Harbour = preload("harbour.gd")
const Director = Names.Director
const Line = Director.Line
const Log = Names.Log
const Trial = Names.Trial
const Lang = Names.Lang
const SOURCES := {
	"delivery": "freight_receipts", "batch": "supply.lots", "rescue": "record.recent",
	"assistance": "record.recent", "mission": "orbital.receipts", "ferry": "public_line.service",
	"crew": "commuters", "linden": "corridor", "freight": "jobs", "pump": "ports",
	"shortage": "ports", "unfilled": "ports.freight_wait", "shipyard": "ports", "workshop": "ports",
	"settlement": "frontier.sites", "project": "frontier.yards", "harbour": "frontier.berths",
	"shift": "frontier.shifts"}
const EVENTS := ["delivery", "batch", "rescue", "assistance", "mission", "crew"]
const TRADE := ["freight", "pump", "shortage", "unfilled", "shipyard", "workshop"]


static func t(source: String) -> String:
	return Names.t(source)


static func message(reason: Variant) -> String:
	return Names.message(reason)


static func _error(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "title": message(reason), "subtitle": "",
			"ticker": "", "params": [], "reading": "", "stamp": "", "region": "",
			"channel": "", "scope": "", "time": "", "action": "", "actions": {}}


static func _matches(card: Dictionary) -> bool:
	if not card.get("kind") is String or not card.get("status") is String or not card.get("facts") is Dictionary:
		return false
	var kind: String = card.kind
	var status: String = card.status
	if not SOURCES.has(kind):
		return false
	var source: String = "duty" if kind == "crew" and status == "on_shift" else SOURCES[kind]
	var completed := kind == "shift" and status in ["served", "archived"]
	var event := kind in EVENTS or completed
	var trade := kind in TRADE or (kind == "shift" and not completed)
	return is_same(card.get("source"), source) and is_same(card.get("time"), "event" if event else "state") \
			and is_same(card.get("channel"), "trade" if trade else "news")


# Pass issue.at for the edition being shown. A state is a point observation.
# Only events have a confirmed occurrence time and can predate that edition.
static func build(card: Variant, now: Variant = null) -> Dictionary:
	if not card is Dictionary or not is_same(card.get("scope"), "pilot"):
		return _error("unavailable")
	if not _matches(card) or not Director.whole(card.get("region"), 0, Log.Atlas.size() - 1):
		return _error("invalid")
	var region := int(card.region)
	var site := Names.place(region, card.get("site"))
	var atlas: bool = Log.Atlas.sector_id(region) < 0
	if site.is_empty() or atlas != card.source.begins_with("frontier."):
		return _error("unavailable")
	if not Director.whole(card.get("at"), 0, Trial.FOREVER):
		return _error("invalid")
	var at := int(card.at)
	if now == null:
		now = at
	if not Director.whole(now, at, Trial.FOREVER) or int(now) - at > Names.Clips.AGE \
			or (card.time == "state" and now != at):
		return _error("changed")
	var details := _describe(card.kind, card.status, card.facts, int(card.site), at)
	if details.is_empty():
		return _error("invalid")
	var label := Harbour.place(site)
	var route := label
	var location := Names.spoken_place(label)
	# Only read the endpoint the selected template needs. An incoming
	# harbour request names the island the ferry is coming FROM.
	var endpoint: String = details.endpoint
	if not endpoint.is_empty():
		var other := Names.place(region, card.facts.get(endpoint))
		if other.is_empty() or other == site:
			return _error("invalid")
		var incoming: bool = endpoint == "origin" or (card.kind == "harbour" and card.status == "requested")
		var start := Harbour.place(other) if incoming else label
		var finish := label if incoming else Harbour.place(other)
		route = "%s → %s" % [start, finish]
		location = t("From %s to %s") % [Names.spoken_place(start), Names.spoken_place(finish)]
	var stamp := t("Observed at %s") % Names.clock(at)
	if card.time == "event":
		stamp = t("Event at %s") % Names.clock(at)
		if now > at:
			stamp += " · " + t("%d s ago") % (int(now) - at)
	var labels := Names.actions(card)
	var action: String = "" if labels.is_empty() else labels.keys()[0]
	var lead: String = details.lead if not details.lead.is_empty() else details.title
	return {"ok": true, "reason": "", "title": details.title, "subtitle": route,
			"ticker": label + " · " + lead, "params": details.params,
			"reading": Names.reading([location, details.title, details.speech]),
			"stamp": stamp, "region": Harbour.place(Names.region_name(region)), "time": card.time,
			"channel": t("Trade Network" if card.channel == "trade" else "Egregore News"),
			"scope": t("Personal edition"), "actions": labels, "action": action}


static func _story(title: String, params: Array = [], lead := "", speech := "", endpoint := "") -> Dictionary:
	return {"title": title, "params": params, "lead": lead, "speech": speech, "endpoint": endpoint}


static func _describe(kind: String, status: String, facts: Dictionary, site: int, at: int) -> Dictionary:
	match kind:
		"delivery", "batch": return _receipts(kind, status, facts, site, at)
		"rescue":
			if status == "ashore" and site == Director.Rescue.INFIRMARY and Director.whole(facts.get("people"), 2, 2):
				return _story(t("Two survivors reached the station"), [t("Escape pod rescue")])
		"assistance":
			if status == "restarted":
				return _story(t("The crew got the drive running again"), [t("You helped with the restart")])
		"mission":
			if status in Director.Orders.TYPES and Director.Orders.office(site,status):
				var titles := {"rescue": "Missing crew rescued", "recorder": "Flight log recovered",
						"power": "Power restored", "assay": "Mineral samples collected"}
				if titles.has(status):
					return _story(t(titles[status]), [t("Station contract paid") if Director.Orders.station(site) else t("The shipyard paid for the assay")])
		"ferry", "crew", "linden": return _transit(kind, status, facts, site, at)
		"freight", "pump", "unfilled", "shortage": return _trade(kind, status, facts, site, at)
		"shipyard", "workshop": return _production(kind, status, facts, site, at)
		"settlement", "project", "harbour": return _atlas(kind, status, facts)
		"shift": return _shift(status, facts, at)
	return {}


static func _receipts(kind: String, status: String, facts: Dictionary, site: int, at: int) -> Dictionary:
	var good := Names.good(facts.get("good"))
	if good.is_empty() or not Director.whole(facts.get("units"), 1, Director.RECEIPT_LIMIT * Director.LOT):
		return {}
	var units := int(facts.units)
	var amount := "%s ×%d" % [good, units]
	if kind == "batch":
		if status != "completed":
			return {}
		var recipe := Director.port_service(site)
		var output := good
		if recipe.get("good") == facts.good:
			output = Harbour.product(recipe.product)
		return _story(t("The new batch is ready"), ["%s ×%d" % [output, units], Harbour.t("This batch used your supplies")],
				t("New batch · %s") % amount, Names.reading([Harbour.t("This batch used your supplies"),
				Harbour.t("%s. The batch came to %d") % [output, units]]))
	if status != "received" or not Director.whole(facts.get("trips"), 1, mini(units, Director.RECEIPT_LIMIT)):
		return {}
	if not Director.whole(facts.get("first"), maxi(0, at - Names.Clips.AGE), at) \
			or not Director.whole(facts.get("last"), at, at):
		return {}
	var trips := int(facts.trips)
	if (trips == 1) != (facts.first == at) or units > trips * Director.LOT:
		return {}
	var rows := [amount, t("Trips · %d") % trips]
	if trips > 1:
		rows.append(t("First receipt · %s") % Names.clock(int(facts.first)))
		rows.append(t("Last receipt · %s") % Names.clock(at))
	return _story(t("Cargo checked in at the quay"), rows, t("Received · %s") % amount,
			t("%s. The quay took in %d in all") % [good, units], "origin")


static func _transit(kind: String, status: String, facts: Dictionary, site: int, at: int) -> Dictionary:
	if kind == "crew" and status == "on_shift":
		if not Director.whole(facts.get("people"), 1, Line.CAPACITY) \
				or not Director.whole(facts.get("until"), at + 1, at + Director.Service.SHIFT):
			return {}
		var crew := t("Workers · %d") % int(facts.people)
		return _story(t("Relief crew on duty"), [crew, t("Shift ends · %s") % Names.clock(int(facts.until))],
				"", t("There are %d on the team") % int(facts.people), "origin")
	if not Director.whole(facts.get("line"), 0, Line.NAMES.size() - 1):
		return {}
	var line := int(facts.line)
	if site not in Line.ROUTES[line]:
		return {}
	var name: String = Line.NAMES[line]
	if kind == "linden":
		if line != Line.LINK or status not in Line.PLANS:
			return {}
		var plan := t(Line.PLANS[status].title)
		return _story(t("Linden timetable"), [plan], name + " · " + plan, plan)
	var destination := Line.other(site, line)
	if line == Line.LINK or not Director.whole(facts.get("destination"), destination, destination):
		return {}
	if not Director.whole(facts.get("leave"), 0, at + Line.DWELL) \
			or not Director.whole(facts.get("arrive"), at + 1, at + Line.LEG):
		return {}
	var leave := int(facts.leave)
	var arrive := int(facts.arrive)
	if leave >= arrive:
		return {}
	var rows := [t("Departure · %s") % Names.clock(leave), t("Scheduled arrival · %s") % Names.clock(arrive)]
	if kind == "crew":
		if status != "aboard" or leave != at or not Director.whole(facts.get("people"), 1, Line.CAPACITY - 1):
			return {}
		rows.push_front(t("Workers · %d") % int(facts.people))
		return _story(t("%s has the next shift aboard") % name, rows, "", t("There are %d on the team") % int(facts.people), "destination")
	if status not in ["boarding", "crossing"] or (status == "boarding") != (leave > at):
		return {}
	var title := t("%s at the pier") % name if status == "boarding" else t("%s has left the pier") % name
	rows.push_front(Lang.t("Shuttle route", "ferries"))
	return _story(title, rows, "", "", "destination")


static func _trade(kind: String, status: String, facts: Dictionary, site: int, at: int) -> Dictionary:
	if kind in ["pump", "freight"] and not is_same(facts.get("currency"), "cr"):
		return {}
	if kind == "pump":
		if status != "stock" or not Director.whole(facts.get("units"), 0, Director.DEPOT_CAPACITY) \
				or not Director.whole(facts.get("unit_price"), 1, 2_147_483_647):
			return {}
		var price := int(facts.unit_price)
		var stock := int(facts.units)
		var title := t("Fuel on sale") if stock > 0 else t("No fuel left for sale")
		var quote := t("Fuel · %s per unit") % Names.credits(price)
		return _story(title, [quote, t("For sale · %d units") % stock], quote if stock > 0 else title,
				t("Price per unit in local credits, %d. Still for sale, %d") % [price, stock])
	var good := Names.good(facts.get("good"))
	if good.is_empty():
		return {}
	if kind == "freight":
		if status not in ["open", "claimed", "aboard"] or not Director.whole(facts.get("units"), 1, Director.LOT):
			return {}
		if not Director.whole(facts.get("fee"), 1, 2_147_483_647) \
				or not Director.whole(facts.get("goods_value"), 0, 2_147_483_647 - int(facts.fee)):
			return {}
		if not Director.whole(facts.get("born"), 0, at) or int(facts.goods_value) % int(facts.units) != 0:
			return {}
		var titles := {"open": "Carrier wanted", "claimed": "Your load is set aside", "aboard": "Your cargo is aboard"}
		var fee := int(facts.fee)
		var amount := "%s ×%d" % [good, int(facts.units)]
		var pay := t("Paid on delivery · %s") % Names.credits(fee)
		var rows := [amount, pay, t("Whole lot value · %s") % Names.credits(int(facts.goods_value)),
				t("Posted · %s") % Names.clock(int(facts.born))]
		var rate := Lang.t("Carrier fee", "payday") + " · " + Names.credits(fee)
		return _story(t(titles[status]), rows, rate if status == "open" else "",
				t("%s. Units to haul, %d. Delivery pays %d in local credits") % [good, int(facts.units), fee], "origin")
	if facts.good == Director.Board.FUEL:
		return {}
	if kind == "shortage":
		if status != "next_batch" or not Director.whole(facts.get("required"), 1, Director.MAX_STOCK) \
				or not Director.whole(facts.get("available"), 0, int(facts.required) - 1):
			return {}
		var available := int(facts.available)
		var required := int(facts.required)
		var missing := Log.Ticket.t("Shortfall · %d") % (required - available)
		var title := t("Next shift short of supplies")
		if Director.port_service(site).is_empty() and Director.districts.has(site):
			title = Harbour.t("Short of a full shift’s supplies")
		return _story(title, [good, t("Free to use · %d") % available,
				t("Required · %d") % required, missing], good + " · " + missing,
				t("%s. We have %d to work with and need %d") % [good, available, required])
	var reasons := {"storage": "Too little room at the receiving end", "supply": "No port has stock to spare",
			"budget": "The port can’t cover goods and freight", "busy": "All carriers are busy",
			"fuel": "No way to fuel the trip", "margin": "The run won’t pay at current rates"}
	if not reasons.has(status) or not Director.whole(facts.get("since"), 0, at - Director.Service.SHIFT):
		return {}
	var reason := t(reasons[status])
	return _story(t("Still waiting for freight"), [good, reason, t("Waiting since · %s") % Names.clock(int(facts.since))],
			reason, Names.reading([good, reason]))


static func _production(kind: String, status: String, facts: Dictionary, site: int, at: int) -> Dictionary:
	var good := Names.good(facts.get("good"))
	if good.is_empty() or status not in ["working", "storage"]:
		return {}
	if not Director.whole(facts.get("stock"), 0, Director.MAX_STOCK + Director.LOT) \
			or not Director.whole(facts.get("batches"), 0, at):
		return {}
	var recipe := Director.port_service(site)
	var known: bool = recipe.get("good") == facts.good and (kind == "shipyard") == Director.is_yard(site)
	var output := Harbour.product(recipe.product) if known else good
	var rows := [output, t("In stock · %d") % int(facts.stock), t("Completed batches · %d") % int(facts.batches)]
	var yard := kind == "shipyard"
	var title := t("Shipyard at work") if yard else t("Workshop at work")
	if status == "working":
		if not Director.whole(facts.get("due"), at + 1, Trial.FOREVER + Director.Service.SHIFT):
			return {}
		if known:
			title = Harbour.work(recipe, title)
		rows.append(t("Batch due · %s") % Names.clock(int(facts.due)))
	else:
		title = t("Yard waiting for storage space") if yard else t("Workshop waiting for space")
		rows.append(t("Clear space for a full batch"))
	return _story(title, rows, "", output if status == "working" else Harbour.t("The next batch needs more room"))


static func _atlas(kind: String, status: String, facts: Dictionary) -> Dictionary:
	if kind == "settlement":
		if not Director.whole(facts.get("step"), 4, 8):
			return {}
		var step := int(facts.step)
		if status == "trade_post" and step == 8:
			return _story(Log.t("Trade post"), [Log.t("Freight line open")], "", Log.t("Freight line open"))
		if status == "camp" and step < 8:
			var count := (step & 1) + ((step >> 1) & 1)
			var next := Log.t("Open the freight line") if step == 7 else Log.t("Align both relays")
			return _story(Log.t("Field camp"), [t("Relays aligned · %d/2") % count, next], "", next)
	elif kind == "project":
		match status:
			"requested": return _story(t("Workshop part on order"), [t("Awaiting pickup at the station")])
			"in_transit": return _story(t("Workshop part aboard"), [t("Deliver to the workshop")])
			"delivered", "sponsored":
				var title := t("Workshop part delivered") if status == "delivered" else t("Courier paid")
				return _story(title, [Log.Yards.t("Start the machinery")])
			"open", "chartered":
				var method := t("Personal delivery") if status == "open" else t("Courier delivery")
				return _story(Log.Yards.t("Workshop open for trade"), [method])
	elif kind == "harbour":
		if status == "regular":
			return _story(t("Regular ferry service"), [Log.Berths.t("Shipyard")], "", "", "destination")
		if status == "requested" and Director.whole(facts.get("lights"), 0, 3):
			var lights := int(facts.lights)
			var title := t("Ferry awaiting acceptance") if lights == 3 else t("Ferry approach pending")
			return _story(title, [t("Signal lights · %d/3") % lights, Log.Berths.t("Signal desk")], "", "", "destination")
	return {}


static func _shift(status: String, facts: Dictionary, at: int) -> Dictionary:
	if not Director.whole(facts.get("slot"), 0, Trial.Needs.Roles.size() - 1) \
			or not Director.whole(facts.get("need"), 1, 127):
		return {}
	if not Director.whole(facts.get("accepted"), 0, at):
		return {}
	var slot := int(facts.slot)
	var role := Names.role(slot)
	if role.is_empty():
		return {}
	var rows := [role, t("Requested · %d") % int(facts.need), t("Signed · %s") % Names.clock(int(facts.accepted))]
	var title := ""
	var speech := role
	match status:
		"pledged":
			title = Log.Ticket.t("Waiting for supplies")
			rows.append(Log.Ticket.t("Check the materials"))
		"travelling": title = t("Worker on the ferry")
		"working": title = t("Shift under way")
		"ready", "expired":
			if not Director.whole(facts.get("produced"), 1, 127):
				return {}
			if status == "expired" and slot != Trial.Needs.CHART:
				return {}
			title = t("Chart out of date") if status == "expired" else t("Ready for handover")
			rows.append(t("Produced · %d") % int(facts.produced))
			speech = t("%s. Output this shift, %d") % [role, int(facts.produced)]
		"served":
			if not Director.whole(facts.get("supplied"), 1, int(facts.need)):
				return {}
			title = t(["Servings shared", "Coastal chart posted", "Saplings planted"][slot])
			rows.append(t("Supplied · %d") % int(facts.supplied))
			speech = t("%s, quantity supplied %d") % [role, int(facts.supplied)]
		"archived":
			if slot != Trial.Needs.CHART:
				return {}
			title = t("Old chart archived")
		_: return {}
	return _story(title, rows, role + " · " + title, speech)
