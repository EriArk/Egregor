# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A detached reading of the campaign warehouse. The network counter owns
## its own bins, sealed inputs, shift quote and navigation.
const L = preload("../game_language.gd")
const Market = preload("market.gd")
const Paper = preload("../world_paper.gd")
const Traits = preload("../pilot_traits/effects.gd")


static func t(key: String) -> String:
	return L.t(key, "working-shift")


# Only the destination's outstanding share belongs here. Loading has already
# debited the origin. No promise, including a signed one, can feed Yard.tick.
static func _incoming(w, site: int, good: int, part: Dictionary) -> void:
	var job: Dictionary = w.jobs.get(str(site), {})
	if job.get("good") == good and not job.has("lines"):
		match job.phase:
			"open": part.requested = job.units
			"claimed": part.pickup = job.units
			"aboard":
				if w.ships.get(str(job.owner), {}).get("phase") == "distress":
					part.delayed = job.units
				else:
					part.transit = job.units
	var office: int = w.trade_office.incoming(site, good)
	if office > 0:
		match w.trade_office.order.phase:
			"aboard", "crossing": part.transit += office
			"blocked": part.delayed += office
			"reserved", "waiting", "quay": part.pickup += office
	var shops := [w.company]
	if w.get("workshop"): shops.append(w.workshop)
	for shop in shops:
		var company: int = shop.incoming(site, good, w.PORTS)
		if company > 0:
			var book: Dictionary = shop.book
			if book.flight.get("phase") == "unload":
				part.delayed += company
			elif book.order.stage in ["aboard", "transit"]:
				part.transit += company
			else:
				part.pickup += company
	for load_row: Dictionary in w.transit.loads:
		if load_row.dest == site and load_row.good == good:
			if load_row.leg < 0: part.pickup += load_row.units
			else: part.transit += load_row.units


static func read(w, site: int, recipe: Dictionary) -> Dictionary:
	var port: Dictionary = w.ports[str(site)]
	var held := Market.inputs(w, site)
	var inputs := []
	for good: int in recipe.inputs:
		var free: int = port.stock[good] - held[good]
		var part := {"good": w.GOODS[good], "required": recipe.inputs[good], "stock": port.stock[good],
			"reserved": held[good], "free": free, "missing": maxi(0, recipe.inputs[good] - free),
			"requested": 0, "pickup": 0, "transit": 0, "delayed": 0}
		_incoming(w, site, good, part)
		inputs.append(part)
	var slots: int = w.Yard.output_slots(port, w.MAX_STOCK, recipe)
	var ready: bool = slots > 0 and w.Yard.ready(port.stock, recipe, held)
	var melt := -1
	if w.Yard.cast_waiting(port): melt = maxi(0, port.melt.due - w.now)
	# A live batch keeps its own deadline. Estimate only the next start,
	# after the director expires crews and before it spends any wages.
	var turn := maxi(port.batch_due, w.now + 30 - w.now % 30)
	if melt >= 0 and not ready:
		turn = maxi(turn, ceili(float(port.melt.due) / 30.0) * 30)
	var crew: Dictionary = w.duty.get(str(site), {})
	var worker: Dictionary = w.transit.present(site)
	var boost := ""
	var staff := ""
	if not crew.is_empty():
		staff = t("%d on duty · %d s left") % [crew.seats, crew.until - w.now]
	elif not worker.is_empty():
		staff = t("Linden · %d s left") % (worker.until - w.now)
	if crew.get("until", 0) > turn:
		boost = "crew"
	elif site in w.Line.PORTS and worker.get("until", 0) > turn:
		if worker.paid or w.available_credits(site) >= w.Exchange.WAGE:
			boost = "linden"
		else:
			staff = t("Linden · awaiting pay")
	if boost.is_empty() and site == w.Line.Channel.HOME and w.harbour_works.prepared(port, turn, false):
		boost = "die"
	var shift := {"remaining": maxi(0, port.batch_due - w.now), "melt": melt,
		"assembly": port.get("melt", {}).get("kind") == "assembling", "ready": ready,
		"slots": slots, "base_cycle": recipe.cycle, "boost": boost, "staff": staff,
		"batches": port.batches}
	var reserved: int = w.reserved_exports(site, recipe.good)
	return {"inputs": inputs, "product": recipe.product, "stock": port.stock[recipe.good],
		"reserved": reserved, "free": port.stock[recipe.good] - reserved,
		"quantity": recipe["yield"], "capacity": w.MAX_STOCK, "local_shift": shift,
		"cycle": recipe.cycle if boost.is_empty() else maxi(30, recipe.cycle - 30)}


static func _stage(s: Dictionary) -> String:
	if s.remaining > 0:
		return t("Assembly · %d s left" if s.assembly else "Batch · %d s left") % s.remaining
	if s.melt >= 0: return mould(s.melt)
	if s.slots == 0: return t("Free up space")
	return t("Ready to start" if s.ready else "Missing materials")


static func mould(seconds: int) -> String:
	return t("Melting · %d s left") % seconds if seconds > 0 else t("Alloy ready")


static func _pace(line: Dictionary) -> String:
	var s: Dictionary = line.local_shift
	if s.boost.is_empty(): return t("Next batch · %d s") % line.cycle
	var effect: String = {"crew": "Relief crew", "linden": "Linden crew", "die": "Fitted die"}[s.boost]
	return t(effect) + "  ·  " + t("Next batch · %d → %d s") % [s.base_cycle, line.cycle]


static func draw(panel, line: Dictionary) -> void:
	var s: Dictionary = line.local_shift
	panel.heading(_stage(s), "work", Paper.SUN, panel.HONEY)
	var parts: Array = line.inputs
	var rows := {"stock": "On hand", "reserved": "Reserved", "free": "Free", "missing": "Short"}
	var routes := {"requested": "Open order", "pickup": "For pickup", "transit": "In transit", "delayed": "Delayed"}
	for key: String in routes:
		if parts.any(func(part): return part[key] > 0): rows[key] = routes[key]
	# One or two materials share the same scale. Keep a fixed output box,
	# two lines for the shift or notices and the original action hit area.
	var width := 276.0 / parts.size()
	var pitch := minf(32.0, 182.0 / rows.size())
	var top := 202.0 + (182.0 - pitch * rows.size()) * 0.5
	var book = Traits.current(panel.pc.ship)
	Paper.print_at(panel, Vector2(782, top), t("Per batch"), 120, 18, Paper.MUTED)
	for i in parts.size():
		var part: Dictionary = parts[i]
		var x := 905.0 + width * (i + 0.5)
		panel.centered(x, top, t(str(part.good).capitalize()) + " ×%d" % part.required, width - 4, 19, Paper.HEAD)
	var y := top
	for key: String in rows:
		y += pitch
		if key == "free": Paper.pill(panel, Rect2(780, y - pitch * 0.5 - 6, 401, pitch), Paper.SOFT)
		Paper.print_at(panel, Vector2(788, y), t(rows[key]), 115, 18, Paper.HEAD if key == "free" else Paper.DARK)
		for i in parts.size():
			var part: Dictionary = parts[i]
			var x := 905.0 + width * (i + 0.5)
			var amount: int = part[key]
			var ink := Paper.DARK
			if key == "missing" and amount > 0: ink = panel.RUST
			elif key == "free":
				ink = panel.HONEY if Traits.stock_warning(book, part.free, part.required) else Paper.HEAD
			elif routes.has(key): ink = panel.OCEAN
			var empty := amount == 0 and routes.has(key)
			panel.centered(x, y, "–" if empty else str(amount), width - 4, 20, Paper.MUTED if empty else ink)
	Paper.card(panel, Rect2(780, 398, 401, 70), Paper.SOFT, 16, false)
	Paper.print_at(panel, Vector2(792, 422), "+%d   %s" % [line.quantity, t(panel.caption(line.product))], 377, 21, Paper.HEAD)
	Paper.print_at(panel, Vector2(792, 448), "%s %d/%d" % [t("Stock"), line.stock, line.capacity], 121, 18, Paper.DARK)
	panel.centered(981, 448, "%s %d" % [t("Reserved"), line.reserved], 121, 18, Paper.DARK)
	Paper.print_at(panel, Vector2(1048, 448), "%s %d" % [t("Free"), line.free], 121, 18, Paper.HEAD, 2)
	panel.meter(Rect2(794, 455, 373, 6), line.stock, line.capacity, Paper.SEA)
	if not panel.message.is_empty():
		panel.freight_note()
		return
	Paper.print_at(panel, Vector2(780, 492), _pace(line), 401, 19, Paper.HEAD)
	var note := t("Batches finished · %d") % s.batches
	if s.remaining > 0 and s.melt >= 0: note = mould(s.melt)
	elif s.assembly or s.melt >= 0: note = t("Assembly materials already taken")
	elif not s.staff.is_empty(): note = s.staff
	Paper.print_at(panel, Vector2(780, 518), note, 401, 18, Paper.MUTED)
