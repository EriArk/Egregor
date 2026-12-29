# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One current Atlas address. None of these probes enumerate the Atlas, create
## a plan, move a marker or grant rights in a settlement.
const Receipts = preload("receipts.gd")
const SCOPES := ["island", "study", "water", "shift", "lighter", "ferry", "exchange", "ward"]


static func _here(h, id: int) -> bool:
	var v = h.frontier
	var trip = h.flight.expedition
	var book = h.store.frontier
	if id < 24 or id >= book.LIMIT or not v.active or not v.visiting or v.ship != h \
			or v.id != id or not book.available(h) or not trip.plan \
			or trip.region != trip.plan.id or id != book.site(trip.region, trip.selected) \
			or trip.selected < 0 or trip.selected >= trip.plan.echoes.size():
		return false
	var entry: Dictionary = trip.plan.echoes[trip.selected]
	return entry.key == v.entry.key and entry.kind == v.entry.kind


static func sample(h, scope: String, subject: Variant) -> Dictionary:
	var id: int = h.frontier.id
	if not _here(h, id):
		return {}
	var book = h.store.frontier
	var v = h.frontier
	var entry: Dictionary = v.entry
	if scope == "ward":
		if not subject is int or entry.kind != "island" or not book.Council.Watch.allowed(h.store.pilot.career, subject):
			return {}
		return _ward(h, id, subject)
	if scope == "shift":
		if not subject is int or subject < 0 or subject > 2 or entry.kind != "island":
			return {}
		var state := _shift(h, id, subject)
		if not state.is_empty():
			state.site = id
		return state
	if not subject is int or subject != id:
		return {}
	match scope:
		"study":
			if entry.kind in ["relic", "tear", "knot"] and v.shore.relic:
				return {"value": book.studies.get(id, 0), "live": v.shore.relic.progress}
		"ferry":
			if entry.kind == "station":
				var b = book.berths
				return {"regular": b.line(id), "landing": b.incoming(id), "lights": b.lit(id)}
		"water":
			var region: int = h.flight.expedition.region
			var net = book.water.routes.get(region)
			if net and net.role(id) != "":
				var run = book.water.run_for(region)
				var stock: Dictionary = h.store.drift.stock
				return {"mask": run.clues, "fixed": run.fixed, "access": run.access, "samples": run.samples,
					"stamped": run.stamped, "supply": run.supplied, "place": net.role(id), "region": region,
					"ice": stock.get("ice", 0), "relay": stock.get("relay", 0), "ore": stock.get("titanium", 0)}
		"lighter":
			if entry.kind == "island":
				var crane = v.waterfront.drive
				return {"phase": book.moorings.phase(id), "secured": v.waterfront.can_land(v, id),
					"manual": not crane.auto_drive, "stroke": crane.progress}
		"exchange":
			if entry.kind in ["station", "island"]:
				var hold = h.store.drift
				var amounts := {}
				for good: String in book.Hold.GOODS:
					amounts[good] = hold.stock.get(good, 0)
				return {"due": hold.deadlines.get(book.key(id), 0), "amounts": amounts}
		"island":
			if entry.kind == "island":
				var p = book.passengers
				return {"site": book.state(id), "tide": book.tides.phase(id), "spring": book.springs.value(id),
					"track": book.album.includes(id), "meal": book.suppers.records.get(id, 0),
					"yard": book.yards.phase(id), "order": book.yards.order,
					"guest": p.records.get(id, -1), "from_id": p.origin, "to": p.target, "arrived": p.arrived}
	return {}


static func collect(h, scope: String, subject: Variant, old: Dictionary, out: Receipts) -> void:
	if old.is_empty():
		return
	var now := sample(h, scope, subject)
	if now.is_empty() or now == old:
		return
	var id: int = h.frontier.id
	var ref := "atlas/%d" % id
	var book = h.store.frontier
	var entry: Dictionary = h.frontier.entry
	match scope:
		"study":
			_study(h.frontier.shore.relic, entry, old, now, ref, out)
		"water":
			_water(h, old, now, out)
		"shift":
			_served(h, id, subject, old, now, out)
		"ward":
			_commissioned(h, id, subject, old, now, out)
		"lighter":
			if old.phase == book.Moorings.EXPECTED and now.phase == book.Moorings.LANDED \
					and old.secured and old.manual and is_equal_approx(old.stroke, 1.0):
				out.earn("special_cargo", ref + "/crane")
			if old.phase == book.Moorings.LANDED and now.phase == book.Moorings.OPEN:
				out.earn("outlet_opened", ref + "/quay")
		"ferry":
			if old.lights == 3 and old.landing >= 24 and old.landing != old.regular \
					and now.regular == old.landing and now.landing == -1 and now.lights == 0 \
					and book.berths.linked(now.regular) == id:
				# The route, never the previous route, is its identity. A→B→A
				# cannot generate new lines, even after the last one was replaced.
				var route := ref + "/to/%d" % now.regular
				out.earn("line_opened", route)
				out.earn("landing_lit", ref)
				if old.regular >= 24:
					out.earn("passage_revised", ref + "/approach")
		"exchange":
			_exchange(h, old, now, ref, out)
		"island":
			_island(h, id, old, now, ref, out)


# The final walk ends at the home office. A cancellation also clears pending,
# but cannot produce even one of the new service words.
static func _ward(h, id: int, job: int) -> Dictionary:
	var v = h.frontier
	var book = h.store.frontier
	var logbook = book.council
	var watch = book.Council.Watch
	var clock: int = h.flight.avionics.world.now
	if h.paused or not v.confirm or v.contact != "town" or v.nearby() != "town" \
			or not logbook.valid_for(h.store.pilot, clock) or not book.Yards.valid_site(book, book.sites, id):
		return {}
	var local: int = logbook.word(id)
	var order: Dictionary = logbook.pending
	var peer := -1
	if not order.is_empty():
		if order.home != id or order.job != job or order.step + 1 != watch.ROUTES[job].size() \
				or watch.goal(order) != id or watch.contact(order) != v.contact or watch.has(local, job) \
				or not v.ward.walk or not v.ward.walk.done() or not v.ward.walk.matches(v) \
				or not watch.backed(job, order.here, order.there) \
				or order.here & ~watch.reports(book, id, local, order.started):
			return {}
		peer = order.peer
	elif job in watch.TWIN:
		peer = watch.peer(id, local, job)
	var remote: int = logbook.word(peer)
	if job in watch.TWIN:
		if not logbook.pair(book, id, peer):
			return {}
		if not order.is_empty() and (watch.has(remote, job) \
				or order.there & ~watch.reports(book, peer, remote, order.started)):
			return {}
	elif peer != -1:
		return {}
	return {"site": id, "order": order.duplicate(true), "peer": peer, "words": Vector2i(local, remote),
			"last": logbook.last, "clock": clock, "owner": logbook.owner}


static func _commissioned(h, id: int, job: int, old: Dictionary, now: Dictionary, out: Receipts) -> void:
	var order: Dictionary = old.order
	var watch = h.store.frontier.Council.Watch
	if order.is_empty() or not now.order.is_empty() or old.site != id or old.peer != now.peer \
			or now.last != old.clock or now.clock != old.clock or old.owner != now.owner \
			or now.words != watch.installed(order, old.words.x, old.words.y) \
			or not watch.improved(h.frontier.entry, order.here, old.words.x, now.words.x):
		return
	var ref := "ward/%d" % id
	if job in watch.TWIN:
		var partner: Dictionary = h.flight.expedition.plan.echoes[old.peer % 6]
		if not watch.improved(partner, order.there, old.words.y, now.words.y):
			return
		# The two ends of one service are one proof, in either direction.
		ref = "ward/%d/%d" % [mini(id, old.peer), maxi(id, old.peer)]
	out.earn(watch.EVENTS[job], ref)


static func _study(relic, entry: Dictionary, old: Dictionary, now: Dictionary, ref: String, out: Receipts) -> void:
	# The physical device publishes its progress AFTER this write. During the
	# write it must still show the old value, and its own validator must agree.
	if old.value != old.live or now.live != old.live or old.value <= 0 or old.value == 63 \
			or now.value != 63 or not relic.valid(entry, old.value):
		return
	if entry.kind in ["tear", "knot"]:
		var limit: Vector2i = relic.trail.limits
		if Vector2i(old.value & 3, old.value >> 2) != limit:
			return
		out.earn("anomaly_verified", ref)
		out.earn("local_law", ref)
		return
	match entry.style:
		"excavation":
			if old.value != 3:
				return
			out.earn("local_law", ref)
		"canopy", "reef":
			var missing: int = ((1 << entry.decks) - 1) ^ old.value
			if missing == 0 or (missing & (missing - 1)) != 0:
				return
			out.earn("habitat_revived", ref)
		"archive", "orrery":
			if old.value + 1 != relic.trail.circuit.size():
				return
			out.earn("grid_restored", ref)
		_:
			return
	out.earn("ruin_study", ref)
	if entry.decks > 1:
		out.earn("level_survey", ref)


static func _island(h, id: int, old: Dictionary, now: Dictionary, ref: String, out: Receipts) -> void:
	var book = h.store.frontier
	var entry: Dictionary = h.frontier.entry
	var biome: String = entry.habitat.biome
	# Discovery requires a real first field reading. It shares ONE source
	# across the bay, the underground pair and the settlement survey.
	if (old.site == 0 and now.site in [1, 2]) or (old.spring == 0 and now.spring in [1, 2]) \
			or (old.tide == book.Tides.UNSEEN and now.tide == book.Tides.HEARD) or (not old.track and now.track):
		out.earn("island_discovery", ref)
	if old.site in [1, 2] and now.site == 3:
		out.earn("surface_survey", ref)
		out.earn("site_surveyed", ref)
	if old.site == 7 and now.site == 8:
		# Both new camp surveys were completed. The trade-post exchange
		# now replaces the two tents in FrontierQuay (stage 1 -> 2).
		out.earn("camp_rebuilt", ref)
		out.earn("outpost_connected", ref)
	if old.spring in [0, 2] and now.spring == (old.spring | 1):
		out.earn("vein_assayed", ref)
	if old.spring in [1, 2] and now.spring == book.Springs.BOTH:
		out.earn("level_survey", ref)
	if old.tide == book.Tides.HEARD and now.tide in [book.Tides.GATHERED, book.Tides.NURSERY]:
		out.earn("species_identified", "tide/" + biome)
		if now.tide == book.Tides.NURSERY:
			out.earn("spawning_restored", ref)
	if not old.track and now.track:
		out.earn("field_report", "habitat/" + biome)
	if old.meal in [2, 3, 4] and now.meal == old.meal + 3 \
			and old.meal - 2 == book.Suppers.Recipe.favourite(id, biome):
		out.earn("meal_fulfilled", ref)
	if old.meal in [5, 6, 7] and now.meal == old.meal + 3:
		# The hosts have told the pilot the district's history by the toast.
		out.earn("oral_history", "supper/" + biome + "/" + str(entry.get("district", "camp")))
	if old.yard == book.Yards.IN_TRANSIT and old.order == id and now.yard == book.Yards.DELIVERED and now.order == -1:
		out.earn("workshop_supplied", ref)
		if not entry.has("district") and now.site == 8:
			out.earn("camp_supplied", ref + "/kit")
	var delivered: bool = old.yard == book.Yards.DELIVERED and now.yard == book.Yards.OPEN
	var courier: bool = old.yard == book.Yards.SPONSORED and now.yard == book.Yards.CHARTERED
	if delivered or courier:
		var family: String = book.Yards.family(entry.get("district", book.Yards.Survey.COLONIES[biome]))
		if family == "derrick":
			# One repair at this Atlas address, whoever brought the drum.
			# Do not count the same pressure test as a second engineering job.
			if h.frontier.get("commission") and h.frontier.commission.claim_drive_repair(id):
				out.earn("dock_drive", ref)
		elif delivered:
			out.earn("plant_commissioned", ref)
			if family in ["mill", "kiln"]:
				out.earn("plant_restarted", ref)
			elif family == "conservatory":
				out.earn("nursery_restored", ref)
			elif family == "condenser":
				out.earn("utilities_restored", ref)
	if old.to == id and old.arrived and old.from_id >= 24 and old.from_id != id and old.guest == -1 \
			and now.guest == old.from_id and now.to == -1 and not now.arrived:
		out.earn("transfer_kept", ref + "/guest")
		if book.Passengers.outside(old.from_id, id):
			out.earn("group_guided", ref + "/garden")
		out.earn("outlet_opened", ref + "/guest")


static func _exchange(h, old: Dictionary, now: Dictionary, ref: String, out: Receipts) -> void:
	var clock: int = h.flight.avionics.world.now
	if old.due > clock or now.due <= clock:
		return
	var sent := ""
	var received := ""
	for good: String in old.amounts:
		var delta: int = now.amounts[good] - old.amounts[good]
		if delta == -1 and sent.is_empty():
			sent = good
		elif delta == 1 and received.is_empty():
			received = good
		elif delta != 0:
			return
	if not sent.is_empty() and not received.is_empty():
		# No continuing credit for farming the same exchange after its cooldown.
		out.earn("market_supply", ref + "/" + sent + "/" + received)


static func _water(h, old: Dictionary, now: Dictionary, out: Receipts) -> void:
	var clock: int = h.flight.avionics.world.now
	var book = h.store.frontier
	var run = book.water.records.get(now.region)
	if not run or now.region != old.region or now.place != old.place:
		return
	var ref := "copper/%d" % now.region
	if old.mask != now.mask and (now.mask & old.mask) == old.mask and run.understood():
		out.earn("fault_traced", ref)
	if now.place == "mine" and old.stamped and not now.stamped and now.supply == clock \
			and old.supply < now.supply and old.ice == now.ice + 1 and old.relay == now.relay + 1:
		out.earn("aid_delivered", ref)
	if now.place == "drive" and old.fixed < 0 and now.fixed == clock and run.understood() \
			and h.frontier.hydro.solved(book.water.routes[now.region]):
		out.earn("utilities_restored", ref)
		out.earn("load_repair" if old.supply >= 0 and clock - old.supply < run.SUPPLY else "plant_commissioned", ref)
	if now.place == "mine" and old.access == run.Access.NONE and now.access != run.Access.NONE \
			and run.complete() and run.carries(clock):
		out.earn("shaft_secured", ref)
		if now.access == run.Access.SURVEY:
			out.earn("study_replicated", ref)
	if now.place == "mine" and now.samples == old.samples + 1 and now.ore == old.ore + 1 \
			and now.access == run.Access.CREW and run.complete() and run.carries(clock):
		out.earn("ore_sorted", ref + "/" + str(now.samples))


static func _shift(h, id: int, slot: int) -> Dictionary:
	var book = h.store.frontier
	var jobs = book.shifts
	var row: Array = jobs.records.get(id * 3 + slot, [])
	if row.is_empty():
		return {"phase": -1}
	var card: Dictionary = jobs.offer(book, id, slot, h.flight.avionics.world.now)
	if card.is_empty():
		return {}
	return {"phase": card.phase, "actor": card.actor, "pick": card.pick, "delegated": card.delegated,
			"started": card.started_at, "delivered": card.delivered_at, "resumed": row[1] >= 0,
			"bill": card.statement, "archive": card.archive_only, "links": card.profile.links}


static func _served(h, id: int, slot: int, old: Dictionary, now: Dictionary, out: Receipts) -> void:
	var jobs = h.store.frontier.shifts
	var trial = jobs.Trial
	var ref := "shift/%d/%d" % [id, slot]
	if old.site != id or now.site != id or old.phase != trial.READY or now.phase != trial.SERVED or old.delivered != -1 \
			or now.delivered != h.flight.avionics.world.now or old.actor != now.actor \
			or old.started != now.started or old.bill.supplied != 0 or now.archive:
		return
	var bill: Dictionary = now.bill
	if not bill.here or bill.wage <= 0 or bill.supplied <= 0 or bill.supplied > bill.produced \
			or bill.supplied != bill.need - bill.remaining or old.bill.produced != bill.produced:
		return
	# The worker made the product. Credit the pilot only for the commission,
	# delivery, posting the sheet or planting the actual supplied seedlings.
	out.earn("shift_finished", ref)
	if now.resumed and bill.remaining == 0:
		out.earn("enterprise_recovered", ref)
		if slot == jobs.Needs.BREAD:
			out.earn("kitchen_reopened", ref)
	if slot == jobs.Needs.CHART and bill.current:
		out.earn("passage_published", ref)
	elif slot == jobs.Needs.PLANTS:
		out.earn("nursery_restored" if now.links & jobs.Needs.TIDAL else "habitat_revived", ref)
	if now.delegated:
		return
	out.earn("crew_assigned", ref)
	# At most 18 indexed lookups in this region. Independent counters may
	# finish in either order. Retired or merely time-ready jobs never qualify.
	var region := id - id % 6
	for other in range(region, region + 6):
		for desk in 3:
			if id == other and slot == desk:
				continue
			var row: Array = jobs.records.get(other * 3 + desk, [])
			if row.is_empty() or row[2] < 0 or not trial.signed_off(row[0]) or trial.delegated(row[0]):
				continue
			if other == id:
				if desk == jobs.Needs.CHART:
					var prior := _shift(h, id, desk)
					if prior.get("archive", true) or not prior.bill.current:
						continue
				out.earn("shifts_balanced", "shift/" + str(id))
			elif slot != jobs.Needs.CHART and desk != jobs.Needs.CHART:
				out.earn("sites_supplied", "shift/region/" + str(region))
