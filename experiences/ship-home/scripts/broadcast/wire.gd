# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display adapter for the Director's three-line local bulletin. Never feed
## saved prose to the personal edition or derive facts by splitting a sentence.
const H = preload("harbour.gd")
const Watch = preload("../port_watch/watch.gd")
const R = Watch.R
const WATCH_NEWS := {
	"precision_dock": "Orchard bearing checked. Back on the pad by hand.",
	"damaged_return": "Alternate landing, no further hull damage",
	"blind_approach": "Both bearings checked. Docked on instruments",
	"fleet_recovery": "Clear of Prism and back on our own pad",
	"threat_intercepted": "Lookout back from patrol",
	"convoy_protected": "Both relief workers landed at Kiln",
	"crew_returned": "Both crew back, no fresh hull damage",
	"corridor_secured": "Garden checked. Crossing to Prism complete"
}
var live: Array = []


# A handling fee, purchase price or gap at unloading cannot be inferred from
# today's stock. Keep only the actual readings for these same in-memory rows.
func remember(w, entry: Dictionary, facts: Dictionary) -> void:
	if facts.is_empty():
		return
	if facts.kind == "pump" and facts.reason != "Fuel stop":
		for job: Dictionary in w.jobs.values():
			if job.owner == facts.ship and w.Board.freight_id(job) == facts.reason:
				facts.origin = job.source
				facts.dest = job.dest
				break
	live.append([entry, facts])
	if live.size() > w.HISTORY:
		live.pop_front()


static func port(site: int) -> String:
	return H.place(R.CONTACTS[site].name)


static func _live(w, f: Dictionary) -> String:
	match f.kind:
		"pump":
			var reason: String = H.t("Fuel stop") if f.reason == "Fuel stop" else f.reason
			if f.has("dest"):
				reason = H.t("Freight run · %s → %s") % [port(f.origin), port(f.dest)]
			return H.t("%s took on %d fuel for %d cr at %s.") % [
					R.CONTACTS[f.ship].name, f.units, f.cost, port(f.site)] + " · " + reason
		"freight":
			var line := H.t("%s unloaded %s at %s.") % [
					R.CONTACTS[f.ship].name, H.goods(w.GOODS[f.good]), port(f.site)]
			if f.paid:
				line += " " + H.t("Berth and unloading · %d cr") % f.paid
			return line
		"unload":
			var line := H.t("%s · Your delivery is in · %s") % [port(f.site), H.goods(w.GOODS[f.good])]
			if f.has("gap"):
				line += ". " + H.t("Still short · %d × %s") % [f.gap, H.goods(w.GOODS[f.missing])]
			elif f.has("ready"):
				line += ". " + H.t("We have the supplies for a shift.")
			return line
		"strike": return H.t("Ash Jackal hit the freighter’s drive. Escort needed on approach.")
		"distress":
			return H.t("%s calling for engine help near %s.") % [R.CONTACTS[f.ship].name, port(f.site)]
		"rescue":
			return H.t("%s · You helped the crew restart the drive." if f.player else
					"%s · Station crew got the drive running.") % R.CONTACTS[f.ship].name
	return ""


# For older bulletins require the original time, sector and complete caption
# as well as a matching record. A new receipt cannot relabel an earlier trip.
static func _shops(w, entry: Dictionary) -> String:
	for shop in [w.company, w.workshop]:
		var receipt: Dictionary = shop.book.get("receipt", {})
		if receipt.get("at", -1) != entry.at or R.CONTACTS[receipt.dest].sector != entry.sector:
			continue
		var mark: String = shop.business_name()
		var product: String = shop.product(w)
		var raw := "%s delivered %s × %d to %s." % [mark, product, receipt.units, R.CONTACTS[receipt.dest].name]
		if entry.text == raw:
			var sender := port(shop.book.home) if shop == w.workshop else mark
			return H.L.t("%s delivered %s × %d to %s.", "workrooms") % [
					sender, H.product(product), receipt.units, port(receipt.dest)]
	return ""


static func _freight(w, entry: Dictionary) -> String:
	for r: Dictionary in w.freight_receipts:
		if r.at != entry.at or R.CONTACTS[r.dest].sector != entry.sector:
			continue
		var place: String = R.CONTACTS[r.dest].name
		if r.carrier in w.RESPONDERS:
			var fuel := int(r.units) * int(w.Board.CANISTER)
			if r.good == w.Board.FUEL and entry.text == "Service tender delivered %d fuel to %s." % [fuel, place]:
				return H.t("%s · The tender brought %d units of fuel.") % [port(r.dest), fuel]
		elif r.carrier == w.CAPTAIN:
			var raw := "Captain delivered %s to %s." % [w.GOODS[r.good], place]
			var report := H.t("%s · Your delivery is in · %s") % [port(r.dest), H.goods(w.GOODS[r.good])]
			if entry.text == raw:
				return report
			if entry.text == raw + " Supplies ready for a shift.":
				return report + ". " + H.t("We have the supplies for a shift.")
		elif entry.text == "%s delivered %s to %s." % [R.CONTACTS[r.carrier].name, w.GOODS[r.good], place]:
			return H.t("%s unloaded %s at %s.") % [R.CONTACTS[r.carrier].name, H.goods(w.GOODS[r.good]), port(r.dest)]
	return ""


static func _batch(w, entry: Dictionary) -> String:
	for key in w.supply.lots:
		var lot: Dictionary = w.supply.lots[key]
		if lot.carrier != w.CAPTAIN or lot.at > entry.at or R.CONTACTS[lot.dest].sector != entry.sector:
			continue
		for run: Dictionary in lot.runs:
			if run.done != entry.at or run.made < 1:
				continue
			var site := int(lot.dest)
			var product: String = w.port_service(site).get("product", w.districts.get(site, {}).get("product", ""))
			var raw := "%s made %d × %s with supplies you delivered." % [R.CONTACTS[site].name, run.made, product]
			if not product.is_empty() and entry.text == raw:
				return H.t("%s · Your shipment went into this batch · %d × %s") % [port(site), run.made, H.product(product)]
	return ""


static func _watch(w, entry: Dictionary) -> String:
	for key: String in Watch.Orders.LINES:
		if w.record.marks.get(Watch.Orders.PREFIX + key, -1) != entry.at:
			continue
		var order: Dictionary = Watch.Orders.LINES[key]
		var target: int = order.path.back()
		var source: int = R.JACKAL if order.has("quiet") else target
		if R.CONTACTS[source].sector != entry.sector or entry.text != Watch._bulletin(order, target):
			continue
		var headline := Watch.Orders.t(WATCH_NEWS.get(key, order.title))
		if order.path.front() == target:
			if order.has("quiet"):
				return Watch.Orders.t("%s · %s · Freight cover for %d s") % [port(target), headline, order.quiet]
			return port(target) + " · " + headline
		var args := [headline, port(order.path.front()), port(target)]
		if order.has("quiet"):
			return H.t("%s · %s → %s · Freight cover for %d s") % (args + [order.quiet])
		return H.t("%s · %s → %s") % args
	return ""


static func _workers(w, entry: Dictionary) -> String:
	var crew: Dictionary = w.commuters
	if not crew.is_empty() and R.CONTACTS[crew.origin].sector == entry.sector:
		var run: Dictionary = w.Line.service(entry.at)
		if run.leave == entry.at and run.number == crew.leg and run.origin == crew.origin and run.dest == crew.dest:
			var service: String = w.port_service(crew.dest).title
			if entry.text == "%s crew boarded Willow for %s." % [service, R.CONTACTS[crew.dest].name]:
				return H.t("Willow took the %s crew aboard for %s.") % [H.product(service), port(crew.dest)]
	for key in w.duty:
		var team: Dictionary = w.duty[key]
		if team.until - w.Service.SHIFT != entry.at or R.CONTACTS[int(key)].sector != entry.sector:
			continue
		if entry.text == "Willow delivered %d relief workers." % team.seats:
			return H.t("Willow brought the relief crew · %d workers") % team.seats
	for worker: Dictionary in w.transit.workers:
		if worker.until - w.Service.SHIFT != entry.at or R.CONTACTS[worker.dest].sector != entry.sector:
			continue
		var job: String = w.Exchange.job(w, worker.dest)
		if entry.text == "%s · a worker from %s arrived for the next shift." % [job, R.CONTACTS[worker.home].name]:
			return H.t("%s · A hand from %s arrived for the next shift.") % [H.product(job), port(worker.home)]
	return ""


static func _passage(w, entry: Dictionary) -> String:
	for ticket: Dictionary in w.deliveries:
		if ticket.family != "passengers" or ticket.at != entry.at or R.CONTACTS[int(ticket.dest)].sector != entry.sector:
			continue
		var origin := int(ticket.source)
		var slot: String = ticket.id.get_slice("-", 2)
		if not slot.is_valid_int() or slot.to_int() < 0 or slot.to_int() > int(entry.at / w.Service.SHIFT):
			continue
		var run: Dictionary = w.Service.departure(origin, slot.to_int() * w.Service.SHIFT)
		if run.get("id") != ticket.id or run.dest != ticket.dest or run.seats != ticket.units:
			continue
		var paid := int(ticket.get("paid", 0))
		var recipe: Dictionary = w.port_service(run.dest)
		var team: String = recipe.title + " crew" if not recipe.is_empty() else run.title
		var raw := "%s from %s · %d arrived %s." % [team, R.CONTACTS[origin].name, ticket.units, ticket.outcome]
		if paid:
			raw += " +%d credits." % paid
		if entry.text != raw:
			continue
		var group := H.t("Crew · %s") % H.product(recipe.title) if not recipe.is_empty() else H.L.t(team, "aboard-talk")
		var words := H.t("%s from %s · %d arrived on time." if ticket.outcome == "on time" else
				"%s from %s · %d arrived late.") % [group, port(origin), ticket.units]
		if paid:
			words += " +" + H.L.t("%d cr", "services-paper") % paid
		return words
	return ""


func display(w, entry: Dictionary) -> String:
	for pair: Array in live:
		if is_same(pair[0], entry):
			return _live(w, pair[1])
	for source: Callable in [_shops, _freight, _watch, _workers, _passage, _batch]:
		var words: String = source.call(w, entry)
		if not words.is_empty():
			return words
	return entry.text
