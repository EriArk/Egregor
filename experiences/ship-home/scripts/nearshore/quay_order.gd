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
				or world.available_credits(job.dest,true) < world.purchase_total(job):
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


static func read(day) -> Dictionary:
	var h = day.h
	var pilot = day.pilot
	var pc = h.computer
	if not pilot or not pilot.course.graduated or pilot != h.store.pilot or h.paused or pc.visible \
			or pc.access.local_only() or pc.visiting() or pc.freight_port() != Channel.HOME \
			or not day.deck.assigned_at_yard(pilot) or not Deck.order_matches(pilot,pilot.course.serial()):
		return {}
	var owner := Identity.local(h)
	if owner.is_empty() or pilot.career.rank < 0:
		return {}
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
			if h.flight.avionics.fuel < pc.freight.cost_to(Channel.GATE):
				return {"reason":"fuel"}
			if not world.devices.online() and not world.devices.blocked(h).is_empty():
				return {"reason":"hold"}
			return {"reason":"survey"}
		if lot.stage != 0 or lot.source != Channel.HOME:
			return {}
	elif lot.stage not in [1,2]:
		return {}
	if lot.shared != shared or not lot.id is String or lot.id.is_empty() or lot.units <= 0 or lot.fee <= 0:
		return {}
	var target: int = lot.dest if lot.stage == 0 else pc.freight.destination(lot)
	var cost: int = 0 if target == Channel.HOME else pc.freight.cost_to(target)
	return {"owner":owner,"hull":h.store.model,"serial":pilot.course.serial(),"lot":lot.duplicate(true),
		"endpoint":pc.shared_dispatch.port,"revision":feed.berth.get("revision",-1) if shared else -1,
		"hold":world.devices.online(),"cost":cost,"fuel":floori(h.flight.avionics.fuel)}


static func line(h, shown: Dictionary) -> String:
	var pay = h.training.trip.payday
	match shown.get("reason",""):
		"pending": return t("I’m still waiting to hear back from dispatch. Come ask me again in a bit.")
		"service": return t("Dispatch already has you down for a run. Have a look at your manifest for the details.")
		"supply": return h.flight.avionics.world.trade_office.hint()
		"hold": return t("You’ll need a compression module to take freight. How about surveying an island? You can do that without one.")
		"fuel": return t("Fuel running low? Try the fuel splitter down on the lower deck.")
		"survey": return t("I’ve got no short runs for you right now. Feel like surveying an island?")
	var lot: Dictionary = shown.lot
	var cargo := W.product(lot.cargo)
	if cargo == lot.cargo:
		cargo = W.L.t(pay.t(lot.cargo),"trade-office")
	var label := "%s × %d" % [cargo,lot.units]
	if lot.stage != 0:
		var note: String = pay.route_note(lot)
		var stop: int = h.computer.freight.destination(lot)
		if stop != Channel.HOME:
			note = note.replace(W.R.CONTACTS[stop].name,W.contact(stop))
		if lot.stage == 1 and not shown.hold:
			note = t("That lot’s booked in your name. Fit a compression module in the hold before you load it.")
		return label + ". " + note
	var request: String
	if pay.name_for(lot.dest).is_empty():
		request = t("They’re stocking up at the depot in %s. Is that on your way?") % W.contact(lot.dest)
	else:
		# Payday names a specific use only for a verified production input.
		request = t("Bound for %s?") % W.contact(lot.dest) + " " + pay.forecast(lot,true).get_slice("\n",0)
	var terms := t("They’ll pay %s on delivery. You’ll need %d fuel. You’ve got %d in the tank.") % [W.credits(lot.fee),shown.cost,shown.fuel]
	if not shown.hold:
		terms += " " + t("Fit your matrix in the hold first.")
	return request + "\n" + label + ". " + terms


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
	var pc = h.computer
	h.walker.walking = false
	h.walker.attend(null)
	pc.warehouse_walk_in = true
	pc.open(pc.WAREHOUSE,0)
	if not pc.visible:
		h.walker.walking = true
		return false
	for i in pc.items.size():
		if pc.items[i].get("shipment",{}) == lot:
			pc.select(i)
			h.status.hide()
			pc.show_hints()
			h.get_viewport().disable_3d = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return true
	pc.close()
	return false
