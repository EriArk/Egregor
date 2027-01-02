# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Adapter for the existing lounge, review paper and single-save transaction.
const Terms = preload("terms.gd")
const Income = Terms.Income
const Deeds = preload("../pilot_deeds/deeds.gd")
const Language = preload("../game_language.gd")


static func t(source: String) -> String:
	return Language.t(source, "passenger-trust")


static func label(op: String) -> String:
	match op:
		"sign": return t("Sign for later")
		"pickup": return t("Board group")
		"cancelled": return t("Return by agreement")
		"abandoned": return t("Abandon charter")
	return ""


static func hint(op: String) -> String:
	match op:
		"sign": return Income.t("The clock starts when you sign. Board here later.")
		"pickup": return t("We’re all here. The whole group travels at the agreed fare.")
		"cancelled": return t("Dispatch will take the group back. Trust stays the same.")
		"abandoned": return t("Cancel now and lose up to 3 trust on this line. You can still fly the group out.")
	return Income.t("Late arrivals lower trust. Your pay stays the same.")


static func _add(pc, w, run: Dictionary, op: String) -> void:
	var route: String = w.R.CONTACTS[run.origin].name + " → " + w.R.CONTACTS[run.dest].name
	var price := Income.t("Group fare · %d cr") % run.fare
	var detail := hint(op)
	if op == "sign":
		detail += " " + t("Once the shift ends or the trip is overdue, cancelling costs up to 3 trust.")
	elif op in ["cancelled", "abandoned"]:
		detail += " " + t("The destination port gets its %d cr back.") % run.fare
	pc.add_entry(label(op), price, route + "\n" + price + "\n" + detail, "passenger-" + op)
	# ServicesPaper includes data in its comparison while a decision is open.
	# Do not store a running countdown or a reference to a live book.
	var data := {"trip": run.duplicate(), "op": op, "pilot": pc.ship.store.pilot.get_instance_id(),
			"world": w.get_instance_id()}
	pc.items.back().merge({"trip": run.duplicate(), "line_action": op, "data": data})


# Only a timetable change has a known time. Another buyer is not promised.
static func departures(w, port: int) -> Dictionary:
	var next := ceili((w.Service.SHIFT - w.now % w.Service.SHIFT) / 60.0)
	var change := Income.t("Schedule update in %d min.") % next
	var none := {"measure": Income.t("No group waiting"), "body": change}
	if w.commuters.get("origin") == port:
		var dest: String = w.R.CONTACTS[int(w.commuters.dest)].name
		return {"measure": Income.t("Group in transit"), "body": Income.t("Willow has left for %s.") % dest}
	var plan: Dictionary = w.Service.departure(port, w.now)
	if plan.is_empty() or w.departures.get(str(port), -1) >= plan.slot:
		return none
	var team: Dictionary = w.Service.candidate(w, port)
	var name: String = w.R.CONTACTS[plan.dest].name
	if w.Service.rides_public(w, team):
		return {"measure": Income.t("Willow takes the group"),
				"body": Income.t("Pier 02 · %s. The group has seats on Willow.") % name}
	if not team.is_empty():
		if w.Service.fare(team) == 0 or Terms.quote(w, team).is_empty():
			return none
		return {"measure": Income.t("Waiting for payment"), "body": Income.t("%s can’t pay for this trip yet.") % name}
	if w.port_service(plan.dest).is_empty():
		return none
	var why := "%s needs more work before it calls a crew."
	if w.duty.has(str(int(plan.dest))):
		why = "%s has enough staff on duty."
	elif w.Service.shift_en_route(w, plan.dest) or w.Service.Reading.competing(w, port, plan.dest):
		why = "The crew for %s is already booked."
	return {"measure": Income.t("No shift requested"), "body": Income.t(why) % name}


static func wait_button(pc, row: Dictionary) -> void:
	row.shift_offer = pc.wallet.port_shift_available()
	pc.action.text = Income.t("Paid port shift" if row.shift_offer else "Check departures")


static func wait_action(pc, row: Dictionary) -> void:
	if row.get("shift_offer", false) and pc.wallet.port_shift_available() and pc.wallet.open_port_shift():
		return
	pc.refresh()


static func rows(pc, w, port: int, run: Dictionary) -> void:
	if port < 0 or pc.visiting() or pc.local_port() != port:
		return
	if not run.is_empty():
		w.Service.Reading.watch(pc, w, run)
		if Terms.can_sign(w, run) and Terms.at_counter(pc.ship, port):
			_add(pc, w, run, "sign")
		return
	var held := Terms.waiting(w, port)
	if held.is_empty() or Terms.Identity.local(pc.ship).is_empty():
		return
	_add(pc, w, held, "pickup")
	if Terms.at_counter(pc.ship, port) and Terms.confirmed(pc.ship, port):
		_add(pc, w, held, Terms.outcome(w, held))


static func button(pc, row: Dictionary) -> void:
	var w = pc.ship.flight.avionics.world
	var op: String = row.line_action
	pc.action.text = label(op)
	pc.action.disabled = op in ["sign", "pickup"] and row.trip.seats > w.seat_limit - w.passengers()
	if pc.confirmation.has("passenger"):
		pc.notice.text = row.body


static func _local(pc, w, row: Dictionary) -> bool:
	var h = pc.ship
	var site: int = row.trip.origin
	if not pc.visible or pc.page != pc.LOUNGE or pc.index < 0 or pc.index >= pc.items.size() \
			or pc.items[pc.index] != row or pc.visiting() or site != pc.freight_port() or site != pc.local_port() \
			or h.flight.remote_helm or h.crew.bridge.guest or not h.store.recall.is_empty() \
			or not h.store.writable or h.profile != h.store.owner:
		return false
	if h.store.pilot and (Terms.Identity.local(h).is_empty() or Terms.Duty.current(w) != h.store.pilot.career):
		return false
	if not h.store.pilot and w.get("captain_duty") != null:
		return false
	if not row.has("line_action"):
		return row.id == "passenger-board" and row.get("advert") == row.trip.id
	var op: String = row.line_action
	if not h.store.pilot or row.id != "passenger-" + op or row.data.world != w.get_instance_id() \
			or row.data.pilot != h.store.pilot.get_instance_id() or row.data.op != op or row.data.trip != row.trip:
		return false
	if op == "pickup":
		return Terms.waiting(w, site) == row.trip
	if not Terms.at_counter(h, site):
		return false
	if op == "sign":
		return Terms.can_sign(w, row.trip) and Terms.quote(w, w.Service.candidate(w, site)) == row.trip
	return Terms.confirmed(h, site) and Terms.waiting(w, site) == row.trip and Terms.outcome(w, row.trip) == op


# Plain sign/board have no registry fact. Deeds still guards the active
# identity and rolls back the store's cached snapshots on write failure.
static func commit(pc, row: Dictionary) -> bool:
	var h = pc.ship
	var w = h.flight.avionics.world
	if not _local(pc, w, row):
		return false
	var op: String = row.get("line_action", "board")
	var run: Dictionary = row.trip
	var returning := op in ["cancelled", "abandoned"]
	if op in ["board", "pickup"]:
		if not pc.confirmation.is_empty():
			return false
	elif pc.confirmation.get("passenger") != row.data:
		return false
	var deed = Deeds.watch(h, "passenger", run.id if returning else null)
	if returning and not deed.watching():
		return false
	# Changes are confined to this buyer and its competing offers, this
	# departure and a possible new cabin party. Leave all other ledgers live.
	var buyer: Dictionary = w.ports[str(int(run.dest))]
	var credits: int = buyer.credits
	var offers: Dictionary = w.fare_offers.duplicate(true)
	var departures: Dictionary = w.departures.duplicate()
	# With no pilot, Deeds delegates straight to the legacy store.
	var legacy := [] if h.store.pilot else [h.store.region_state, h.store.systems]
	var changed := false
	match op:
		"board": changed = w.Service.board(w, run.origin, row.advert, run)
		"sign": changed = Terms.accept(w, run.origin, run.id, run, true)
		"pickup": changed = Terms.pickup(w, run.origin, run)
		"cancelled", "abandoned": changed = Terms.release(h, run.origin, run, op)
	if not changed:
		return false
	# The shared tracker auto-clears a paid arrival via deliveries. A
	# dispatch return has no delivery and must release only its own pin.
	var unpin: bool = returning and h.store.get("tracked_job") == "party/" + run.id
	if unpin:
		h.store.tracked_job = ""
	if pc.save_order(-1, deed):
		return true
	if not legacy.is_empty():
		h.store.region_state = legacy[0]
		h.store.systems = legacy[1]
	if unpin:
		h.store.tracked_job = "party/" + run.id
	buyer.credits = credits
	w.fare_offers = offers
	w.departures = departures
	if op in ["board", "pickup"]:
		w.guest_parties.erase(run.id)
	# The restored offer is a fresh dictionary. Keep the same reader after
	# a failed save, including a decision spanning the timetable boundary.
	if op in ["board", "sign"]:
		w.Service.Reading.watch(pc, w, run)
	return false


static func act(pc, row: Dictionary) -> void:
	var h = pc.ship
	var w = h.flight.avionics.world
	var op: String = row.get("line_action", "board")
	if op in ["sign", "cancelled", "abandoned"] and pc.confirmation.is_empty() and _local(pc, w, row):
		pc.confirmation = {"passenger": row.data.duplicate(true)}
		pc.draw_selection()
		return
	var ok := commit(pc, row)
	pc.confirmation.clear()
	pc.refresh()
	if ok:
		var target: String = "passenger-pickup" if op == "sign" else "passenger-run-" + row.trip.id
		var index: int = pc.items.find_custom(func(item): return item.id == target)
		if index >= 0:
			pc.select(index)
	else:
		pc.notice.text = h.store.error if not h.store.error.is_empty() else t("Terms changed. Check the departure board again.")
