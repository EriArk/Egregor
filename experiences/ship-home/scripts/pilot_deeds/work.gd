# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal tools, physical stores and paid receipts. These probes only read the
## transaction in progress. They never select a target, roll an item or advance AI.
const Receipts = preload("receipts.gd")
const Contracts = preload("contracts.gd")
const Serving = preload("../shore_income/kitchen/buyer.gd")
const RATION_SCORE := .75
const BATCH_SCORE := .90
const SCOPES := ["catch", "galley", "scan", "observation", "survey", "foundry",
		"fit", "sale", "drift", "cradle", "repair"]


static func sample(h, scope: String, subject: Variant) -> Dictionary:
	var a = h.flight.avionics
	var w = a.world
	var store = h.store
	match scope:
		"catch":
			var cast = h.fishing
			var fish: Dictionary = cast.specimen
			if cast.phase != cast.Phase.LANDED or cast.fight.distance >= 1.2 or not h.Catch.valid_stock([fish]) \
					or fish.place != "bag" or fish.site != h.visit_berth() \
					or fish.species != h.Catch.species_at(fish.site, cast.reach):
				return {}
			for kept: Dictionary in store.fish:
				if kept.id == fish.id:
					return {}
			return {"fish": fish.duplicate(), "size": store.fish.size(), "cuts": w.life.pantry.get("fillet", 0)}
		"galley":
			return _kitchen(h)
		"scan":
			var kit = h.kit
			if not subject is String or kit.slot != 1 or not kit.held or kit.locked != subject \
					or kit.progress <= 0 or kit.known(subject):
				return {}
			var id: String = "reedhare-prints" if h.hare.tracks.has(subject) else subject
			if store.field_scans.has(id) or store.observations.has(id):
				return {}
			var entry: Array = kit.Catalogue.entry(id)
			if not entry.is_empty() and (id != h.hare.SKU or store.hare_note.is_empty()):
				return {"id": id, "category": entry[0]}
		"observation":
			var desk = h.survey
			if desk.accepted(desk.choice) and desk.ready(desk.choice):
				if desk.choice == desk.HARE:
					return {"hare": store.hare_note}
				var item: Dictionary = desk.candidate()
				if not item.is_empty() and item.site == 1 and not store.observations.has(item.species):
					return {"fish": item.duplicate()}
		"survey":
			var chart = w.survey
			if chart.ready() and chart.active == subject and not chart.reports.has(str(chart.active)) \
					and Contracts.berth(h) == chart.BRIEFS[subject][0]:
				return {"mask": chart.mask, "cash": w.captain_credits, "port": Contracts.berth(h), "pay": chart.fee(subject)}
		"foundry", "fit", "sale":
			return _yard(h, scope, subject)
		"drift":
			var hold = store.drift
			var site: Dictionary = h.eva.task
			if h.eva.phase == h.eva.Phase.SPACE and site.get("key") == subject and subject is String \
					and site.get("sku") in store.Fleet.MINERALS and not site.get("ambient", false) \
					and hold.wait_for(site, w.now) == 0:
				return {"sku": site.sku, "count": hold.stock.get(site.sku, 0), "yielded": hold.amount(h, site),
						"sorted": w.devices.online("sorter"), "clock": w.now,
						"packed": hold.packing(h, site), "done": w.orbital.collected(),
						"order": w.orbital.job.get("id", "")}
		"cradle":
			if a.plant.fighter < 100.0 and not a.plant.deployed and store.drift.stock.get("spares", 0) > 0:
				return {"stock": store.drift.stock.spares, "fighter": a.plant.fighter}
		"repair":
			var eva = h.eva
			if subject is String and eva.task.get("id") == subject and not eva.calibrating \
					and (subject == "hull" or subject in a.plant.PARTS):
				var inside: bool = eva.phase == eva.Phase.WORK
				var cap: float = a.plant.FIELD_LIMIT if inside else 100.0
				var health: float = eva.health(subject)
				if health >= 0 and health < cap:
					return {"cap": cap, "old": health, "sector": a.sector, "inside": inside,
							"live": h.flight.mode == h.flight.Mode.FLYING and a.plant.bypass != subject}
	return {}


static func collect(h, scope: String, subject: Variant, old: Dictionary, out: Receipts) -> void:
	if old.is_empty():
		return
	var a = h.flight.avionics
	var w = a.world
	var store = h.store
	match scope:
		"catch":
			var fish: Dictionary = old.fish
			if h.fishing.phase != h.fishing.Phase.LANDED or h.fishing.specimen != fish \
					or fish.site != h.visit_berth():
				return
			var added: int = store.fish.size() - old.size
			var fillet: int = w.life.pantry.get("fillet", 0) - old.cuts
			if added == 1 and fillet == 0:
				var kept: Dictionary = store.fish.back().duplicate()
				if kept.get("destination", store.pilot.actor) != store.pilot.actor:
					return
				kept.erase("destination")
				if kept != fish or not h.Catch.valid_stock(store.fish):
					return
			elif added != 0 or fillet != 1:
				return
			out.earn("catch_recorded", fish.id)
			out.earn("species_identified", "fish/" + fish.species)
		"galley":
			_portion(h, old, out)
		"scan":
			if store.last_scan != old.id or h.kit.locked != subject:
				return
			if old.id == h.hare.SKU:
				if store.hare_note == "seen":
					out.earn("species_identified", "scan/" + old.id)
			elif store.field_scans.has(old.id):
				match old.category:
					"Wildlife", "Flora":
						out.earn("species_identified", "scan/" + old.id)
					"Minerals":
						out.earn("vein_assayed", "scan/" + old.id)
		"observation":
			if old.get("hare") == "seen" and store.hare_note == "filed" and not store.hare_started:
				out.earn("field_report", "neri/hare")
			elif old.has("fish"):
				var fish: Dictionary = old.fish
				if store.observations.get(fish.species) == {"id": fish.id, "species": fish.species,
						"site": fish.site, "place": "bag"}:
					out.earn("field_report", "neri/" + fish.species)
		"survey":
			var chart = w.survey
			if chart.active == -1 and chart.mask == 0 and chart.reports.get(str(subject)) == old.mask \
					and Contracts.berth(h) == old.port and chart.paid(subject) == old.pay \
					and w.captain_credits == old.cash + old.pay:
				var ref := "sounding/" + str(subject)
				out.earn("surface_survey", ref)
				out.earn("passage_published", ref)
				if chart.surveyed(old.mask) == chart.SIDE * chart.SIDE:
					out.earn("level_survey", ref)
		"foundry", "fit", "sale":
			_product(h, scope, subject, old, out)
		"drift":
			var hold = store.drift
			if w.now == old.clock and h.eva.task.get("key") == subject and old.yielded > 0 \
					and hold.deadlines.get(subject) == w.now + hold.GOODS[old.sku][1] \
					and hold.stock.get(old.sku, 0) == old.count + old.yielded - old.packed \
					and (old.packed == 0 or (w.orbital.job.get("id") == old.order \
					and w.orbital.collected() == old.done + old.packed)):
				# Cooldown expiry and a second extraction from this same vein
				# do not create another assay.
				var ref := "vein/" + str(subject).sha256_text().left(32)
				out.earn("vein_assayed", ref)
				if old.sorted and old.yielded > 1:
					out.earn("ore_sorted", ref)
		"cradle":
			if not a.plant.deployed and store.drift.stock.get("spares") == old.stock - 1 \
					and is_equal_approx(a.plant.fighter, minf(100.0, old.fighter + 25.0)) \
					and a.plant.fighter == 100.0:
				out.earn("tool_rebuilt", "kite/" + str(store.model))
		"repair":
			if h.eva.task.get("id") != subject or (h.eva.phase == h.eva.Phase.WORK) != old.inside or a.sector != old.sector \
					or not is_equal_approx(h.eva.health(subject), old.cap):
				return
			var ref := "repair/%s/%s" % [store.model, subject]
			if subject in [a.plant.PORT, a.plant.STARBOARD] and not old.inside:
				out.earn("dock_drive", ref)
			if old.live and old.old < a.plant.FIELD_LIMIT and old.inside:
				out.earn("load_repair", ref + "/" + str(old.sector))


static func _kitchen(h) -> Dictionary:
	var g = h.galley
	if not g.local or g.takeaway(g.selected) or g.practice or g.served or g.step != g.Step.RESULT \
			or g.cook_player != h.profile or g.score.is_empty() or g.score.size() != g.recipe.steps.size():
		return {}
	for value: float in g.score:
		if not is_finite(value) or value < 0.0 or value > 1.0:
			return {}
	var id: String = g.special[0]
	var w = h.flight.avionics.world
	var team: Dictionary = w.expedition
	return {"id": id, "raw": g.life.pantry.get(id, 0), "ready": g.life.meals.get(id, 0),
			"grade": g.average(g.score), "cash": w.captain_credits, "order": Serving.witness(g),
			"trip": w.Trip.team_id(team) if team.get("phase") in ["out", "field", "packed", "back"] else ""}


static func _portion(h, old: Dictionary, out: Receipts) -> void:
	var now := _kitchen(h)
	if now.is_empty() or now.id != old.id or old.raw <= 0 or now.raw != old.raw - 1 \
			or now.grade != old.grade or now.trip != old.trip:
		return
	if Serving.delivered(old, now):
		out.earn("meal_fulfilled", "galley/" + old.id)
		return
	if now.ready != old.ready + 1 or now.cash != old.cash:
		return
	if not old.trip.is_empty() and old.grade >= RATION_SCORE:
		out.earn("ration_prepared", old.trip + "/" + old.id)
	if old.ready > 0 and old.grade >= BATCH_SCORE:
		out.earn("batch_certified", "galley/" + old.id)


static func _yard(h, scope: String, subject: Variant) -> Dictionary:
	var site := Contracts.berth(h)
	var a = h.flight.avionics
	var w = a.world
	if site < 0 or not w.is_yard(site) or not w.devices.online():
		return {}
	var port: Dictionary = w.ports[str(site)]
	var hold = h.store.drift
	var stock: Dictionary = hold.stock
	match scope:
		"fit":
			if subject in hold.YardParts.FITTINGS and subject not in a.installed and subject not in a.fittings:
				var needs: Dictionary = hold.YardParts.FITTINGS[subject].parts
				var left := {}
				for sku: String in needs:
					if stock.get(sku, 0) < needs[sku]:
						return {}
					left[sku] = stock[sku] - needs[sku]
				return {"site": site, "left": left}
		"foundry":
			if port.get("melt", {}).get("kind") == "spare" and port.melt.due <= w.now:
				return {"site": site, "due": port.melt.due, "spares": stock.get("spares", 0)}
		"sale":
			if subject in hold.YardParts.NAMES:
				var quote: Dictionary = hold.YardParts.lot(h.computer, subject)
				if quote.cr > 0 and quote.units > 0 and quote.units <= stock.get(subject, 0):
					return {"site": site, "units": quote.units, "before": stock[subject],
							"market": port.stock[2], "paid": w.captain_credits + quote.cr, "left": port.credits - quote.cr}
	return {}


static func _product(h, scope: String, subject: Variant, old: Dictionary, out: Receipts) -> void:
	if Contracts.berth(h) != old.site:
		return
	var a = h.flight.avionics
	var w = a.world
	var port: Dictionary = w.ports[str(old.site)]
	var stock: Dictionary = h.store.drift.stock
	match scope:
		"fit":
			if subject not in a.installed or subject not in a.fittings:
				return
			for sku: String in old.left:
				if stock.get(sku) != old.left[sku]:
					return
			out.earn("part_finished", "fit/" + subject)
			out.earn("plant_commissioned", "fit/" + subject)
		"foundry":
			if not port.has("melt") and stock.get("spares") == old.spares + 1:
				# The saved crucible identifies one outstanding order per yard.
				var ref := "cast/%d/%d" % [old.site, old.due]
				out.earn("order_milled", ref)
				out.earn("part_finished", ref)
		"sale":
			if stock.get(subject) == old.before - old.units and port.stock[2] == old.market + old.units \
					and port.credits == old.left and w.captain_credits == old.paid:
				var ref := "yard/%d/%s" % [old.site, subject]
				out.earn("workshop_supplied", ref)
				if old.units > 1:
					out.earn("batch_verified", ref)
