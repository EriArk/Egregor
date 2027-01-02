# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Idra reads dispatch at the scales. Only the freight counter takes orders.
const Channel = preload("channel.gd")
const Deck = preload("../school_deck/inspection.gd")
const Board = preload("../school_map/board.gd")
const W = Board.W
const Identity = preload("../pilot_deeds/identity.gd")


static func t(source: String) -> String:
	return W.L.t(source,"quay-order")


static func _local_offer(pc, world) -> Dictionary:
	var lots: Array[Dictionary] = []
	for key: String in world.jobs:
		var job: Dictionary = world.jobs[key]
		if key != str(job.dest) or job.source != Channel.HOME or job.phase != "open" or job.owner != -1 \
				or job.has("manifest") or job.has("lines") or job.units <= 0 \
				or not world.captain_quote(job,Channel.HOME).funded:
			continue
		if job.good == world.Food.FOOD \
				and world.reserved_exports(job.source,job.good) > world.ports[str(job.source)].stock[job.good]:
			continue
		lots.append(pc.freight.local(job))
	# A matrix in the bag permits a quote. Fitting it and accepting are separate.
	return pc.freight.recommend(lots,true)


static func _ready_feed(h, pilot) -> bool:
	var pc = h.computer
	var feed = pc.captain_freight
	if not feed.ready_manifest or feed.busy or feed.profile != h.profile or feed.site != Channel.HOME:
		return false
	if pc.shared_dispatch.port > 0:
		return feed.port == pc.shared_dispatch.port and feed.account_id.is_empty()
	return Board.authorized(h,feed,pilot) and Board.docked(feed.berth,Channel.HOME) \
		and not feed.read_required and feed._movement_access() == feed.Trial.GENERAL


static func _owner(day) -> Array:
	var h = day.h
	var pilot = day.pilot
	var pc = h.computer
	if not pilot or not pilot.course.graduated or pilot != h.store.pilot or h.paused or pc.visible \
			or pc.access.local_only() or pc.visiting() or pc.freight_port() != Channel.HOME \
			or not day.deck.assigned_at_yard(pilot) or not Deck.order_matches(pilot,pilot.course.serial()):
		return []
	return Identity.local(h) if pilot.career.rank >= 0 else []


static func _local_desk(pc) -> bool:
	return pc.terminal < 0 and pc.access.device == "" and not pc.ship.crew.seat and pc.local_port() == Channel.HOME


static func read(day) -> Dictionary:
	var owner := _owner(day)
	if owner.is_empty():
		return {}
	var h = day.h
	var pilot = day.pilot
	var pc = h.computer
	var world = pilot.world
	var feed = pc.captain_freight
	var shared: bool = pc.use_shared_freight()
	if feed.writing or h.instruments.radio.pending != "" or (shared and not _ready_feed(h,pilot)):
		return {"reason":"pending"}
	if shared and feed.service.get("status") == "active":
		return {"reason":"service"}
	if world.trade_office.aboard():
		return {"reason":"supply"}
	var lot: Dictionary = pc.freight.manifest()
	if lot.is_empty():
		if shared and not feed.active.is_empty():
			return {"reason":"pending"}
		if not shared and (not feed.account_id.is_empty() or h.avatar_client.dispatch_enabled):
			return {"reason":"pending"}
		lot = pc.freight.shared_offer(true) if shared else _local_offer(pc,world)
		if lot.is_empty():
			# A shift needs neither a launch nor a cargo slot. Keep the board’s own terms.
			if _local_desk(pc):
				var job: Dictionary = pc.Quay.describe(pc)
				if job.op == "shift" and job.code != "pending":
					return {"reason":"shift","shift":job,"owner":owner,
							"hull":h.store.model,"serial":pilot.course.serial()}
			if h.flight.avionics.fuel < pc.freight.cost_to(Channel.GATE):
				return {"reason":"fuel"}
			if not world.devices.online() and not world.devices.blocked(h).is_empty():
				return {"reason":"hold"}
			return {"reason":"survey"}
		if lot.stage != 0 or pc.Quay.booking_site(lot,Channel.HOME) != Channel.HOME:
			return {}
	elif lot.stage not in [1,2]:
		return {}
	if lot.shared != shared or not lot.id is String or lot.id.is_empty() or lot.units <= 0 or lot.fee <= 0:
		return {}
	var target: int = lot.dest if lot.stage == 0 and lot.source == Channel.HOME else pc.freight.destination(lot)
	var cost: int = 0 if target == Channel.HOME else pc.freight.cost_to(target)
	if cost > 0:
		cost = pc.freight.departure_fuel(cost,pc.freight.estimate(lot))
	return {"owner":owner,"hull":h.store.model,"serial":pilot.course.serial(),"lot":lot.duplicate(true),
		"endpoint":pc.shared_dispatch.port,"revision":feed.berth.get("revision",-1) if shared else -1,
		"hold":world.devices.online(),"cost":cost,"fuel":floori(h.flight.avionics.fuel)}


static func has_survey(world) -> bool:
	var book = world.survey
	if book.active >= 0:
		return false
	var office := Board.interchange()
	for id: int in book.BRIEFS:
		if book.BRIEFS[id][0] == office and book.funded(id):
			return true
	return false


static func _shift_line(job: Dictionary) -> String:
	var terms: Dictionary = job.shift_offer
	if terms.get("id") == "dock-rig":
		var bench := t("Can you wire two connectors for the crane? The parts are on the bench.")
		return bench + " " + t("It pays %s.") % W.credits(terms.pay)
	var task := t("Can you check your ship’s readouts from here? Hull, missiles and fuel.")
	if job.code == "in_transit":
		task = t("The cargo’s on its way.") + " " + task
	if terms.get("emergency",false):
		return task + " " + terms.measure
	if terms.has("expected"):
		return task + " " + Board.Proceeds.Sheet.label("After loan payment ≈%s") % terms.measure
	return task + " " + t("It pays %s.") % terms.measure


static func line(h, shown: Dictionary) -> String:
	if shown.has("shift"):
		return _shift_line(shown.shift)
	var pay = h.training.trip.payday
	match shown.get("reason",""):
		"pending": return t("I’m still waiting to hear back from dispatch. Come ask me again in a bit.")
		"service": return t("Dispatch already has you down for a run. Have a look at your manifest for the details.")
		"supply": return h.flight.avionics.world.trade_office.hint()
		"hold": return t("Get a compression module and fit it in the hold.")
		"fuel": return t("Use the fuel splitter on the lower deck.")
		"survey": return t("I’ve got no short runs for you right now. Feel like surveying an island?")
	var lot: Dictionary = shown.lot
	var cargo := W.product(lot.cargo)
	if cargo == lot.cargo:
		cargo = W.L.t(pay.t(lot.cargo),"trade-office")
	var guide = h.computer.freight
	var task: String
	if lot.stage == 2:
		task = t("Unload here.") if lot.dest == Channel.HOME else t("Deliver to %s.") % W.contact(lot.dest)
	elif lot.stage == 1 and lot.source == Channel.HOME:
		task = t("Your cargo is reserved. Load it here for %s.") % W.contact(lot.dest)
	else:
		task = h.computer.brief.task({"shipment":lot})
		if lot.stage == 1:
			task = t("Reserved for you.") + " " + task
	var terms := t("On delivery you’ll get %s") % guide.captain_cash(lot)
	var risk: String = guide.route_risk(lot)
	if not risk.is_empty():
		terms += " · " + risk
	var action: String = t("Fit your matrix in the hold first.") if lot.stage < 2 and not shown.hold \
			else guide.departure_notice(shown.cost,shown.fuel)
	if not action.is_empty():
		terms += "\n" + action
	return "%s × %d. %s\n%s" % [cargo,lot.units,task,terms]


static func _journal(h, lot: Dictionary) -> bool:
	var book = h.menu.journal
	var entry: Dictionary = book.Entries.freight(h,lot)
	h._pause(true)
	h.menu.open_journal()
	if book.tab != book.ACTIVE:
		book.section(book.ACTIVE)
	book.select_job(entry.key)
	if not book.pages.is_empty() and book.pages[book.index].key == entry.key:
		return true
	h._pause(false)
	return false


static func open(day, shown: Dictionary) -> bool:
	if shown.has("shift"):
		var computer = day.h.computer
		if _owner(day) != shown.owner or not _local_desk(computer) or day.h.store.model != shown.hull \
				or day.pilot.course.serial() != shown.serial or not computer.Quay.current(computer,shown.shift):
			return false
		return _counter(day.h,shown)
	if not shown.has("lot") or read(day) != shown:
		return false
	var h = day.h
	var lot: Dictionary = shown.lot
	# Shared offers have read-only sheets on the island chart. An accepted
	# shipment has its own journal key, including the carrier attempt.
	if lot.shared and lot.stage == 0:
		var key := "carrier/" + str(lot.id)
		if not day.desk.open_map("work",key):
			return false
		var row: Dictionary = day.desk._map.layout()
		if row.get("kind") == "offer" and row.get("key") == key:
			return true
		day.desk.back()
		return false
	if lot.shared or Channel.HOME not in [lot.source,lot.dest]:
		return _journal(h,lot)
	return _counter(h,shown)


static func _matches(row: Dictionary, shown: Dictionary) -> bool:
	if shown.has("lot"):
		return row.get("shipment",{}) == shown.lot
	# All dock jobs share a row ID. Never substitute another task or wage.
	return row.get("id") == "quay-shift" and row.get("quay_op") == "shift" \
			and row.get("quay_scope") == shown.shift.scope and row.get("quay_terms") == shown.shift.shift_offer


static func _counter(h, shown: Dictionary) -> bool:
	var pc = h.computer
	h.walker.walking = false
	h.walker.attend(null)
	if shown.has("lot"):
		pc.warehouse_walk_in = true
		pc.open(pc.WAREHOUSE,0)
	else:
		pc.desk.selected = 0
		pc.open(pc.BOARD,0)
	if not pc.visible:
		h.walker.walking = true
		return false
	for i in pc.items.size():
		if _matches(pc.items[i],shown):
			pc.select(i)
			h.status.hide()
			pc.show_hints()
			h.get_viewport().disable_3d = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return true
	pc.close()
	return false
