# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Additional rows in the existing field counter and mission board.
const Orders = preload("orders.gd")
const Plan = Orders.Plan
const Copy = Orders.Copy


static func recall_note(w, flight) -> String:
	if w.Trip.Recall.keep_reed(w, flight):
		return Copy.t("Your ship can’t take the team. Reed still has three seats reserved for the trip back.")
	return Copy.t("The team will return on your ship.")


static func offers(pc, w) -> void:
	for kind in ["commission", "expedition"]:
		for choice in range(1, 2 if kind == "commission" else 3):
			var shown := Orders.quote(pc.ship, kind, choice)
			var e: Dictionary = shown.proposal
			var issue := Orders.problem(pc.ship, w, shown)
			var lead: bool = kind == "expedition"
			var plan := Copy.pair(e) if lead else Copy.assignment(e, 0)
			var task := Copy.t("The lab sets the first sample. Pick the control now and assign one sample to each researcher at camp.") if lead else Copy.t("Give the first sample to #1 before scanning the control.")
			var route := Copy.t("Pier 03 · Reed to Echo Orchard and back")
			var pay: String = Copy.t("+%d cr") % shown.fee
			var button := Copy.t("Lead this plan") if lead else Copy.t("Take commission")
			var id := "field-%s-%d" % [kind, choice]
			pc.expedition_row(Copy.title(e), Copy.pair(e) + "   /   " + pay,
					plan + "\n" + task + "\n" + route, id, "field-duty", button if issue == "" else issue, issue == "")
			pc.items.back().merge({"field_plan": shown, "field_button": button, "samples_needed": e.need, "field_title": Copy.title(e),
					"field_pair": Copy.pair(e), "field_pay": pay, "field_archive": e.archive.duplicate()})


# Navigation and the transport buttons keep their original leg numbers and handlers.
static func status(pc, w) -> bool:
	var e: Dictionary = w.expedition
	if not e.has("duty") or e.phase not in ["field", "lab"]:
		return false
	var assign := Plan.step(e) == "assign"
	for seat in ([0, 1] if assign else [-1]):
		var shown := Orders.instruction(pc.ship, seat)
		var issue := Orders.problem(pc.ship, w, shown) if not shown.is_empty() else ""
		var to := int(seat) if assign else Plan.receiver(e)
		var duty := Copy.assignment(e, to)
		var headline := Copy.action(e, seat, w.Trip.reward(e)) if assign else Copy.title(e)
		var body := duty + "\n" + Copy.hint(e)
		if e.duty.handed:
			body = Copy.badge(e, Plan.receiver(e)) + "   " + Copy.badge(e, 1 - Plan.receiver(e)) + "\n" + Copy.hint(e)
		var action := Copy.action(e, seat, w.Trip.reward(e))
		var op := "" if shown.is_empty() else "field-duty"
		pc.expedition_row(headline, duty, body, "field-peer" if seat == 1 else "field-status",
				op, action if issue == "" else issue, issue == "")
		pc.items.back().merge({"field_title": Copy.title(e), "field_plan": shown, "field_button": action, "field_pair": duty})
	return true


static func decorate(pc, e: Dictionary) -> void:
	if not e.has("duty"):
		return
	var row: Dictionary = pc.items.back()
	row.field_title = Copy.title(e)
	row.name = row.field_title
	row.measure = Copy.pair(e)
	row.body = Copy.hint(e)
	var w = pc.ship.flight.avionics.world
	match row.field_op:
		"wait", "board":
			var port: int = w.Trip.LAB if e.phase == "ready" else w.Trip.ISLAND
			var wait: int = w.Trip.wait_for_team(port, w.now)
			row.body += "\n" + Copy.t("The lab paid for all three seats.")
			if wait:
				row.body += " " + Copy.t("Boarding in %d s.") % wait
			row.cta = Copy.t("Wait for Reed") if wait else Copy.t("Board with team")
			if not row.available:
				row.cta = Copy.t("Meet at Pier 03")
		"load":
			row.cta = Copy.t("Embark team and case")
			if not w.devices.online() or w.seat_limit - w.passengers() < w.Trip.PEOPLE:
				row.available = false
				row.body += "\n" + Copy.t("Fit Cargo and free two seats.")
		"unload":
			row.cta = Copy.t("Disembark field team")
