# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The ferry remains responsible for the timetable, actual boarding and
## each leg's fare. An account hold is not permission to ride.
const P = preload("protocol.gd")
const Line = P.Line
const Shift = preload("shift.gd")

static func protected(w) -> bool:
	if not "passage" in w:
		return false
	var pending: Dictionary = w.pending_debit
	return (pending.get("purpose") == "ticket" and P.tagged(pending)) \
		or P.tagged(w.passage.get("payment", {}))

static func active(w) -> Dictionary:
	if not "passage" in w:
		return {}
	var payment: Dictionary = w.passage.get("payment", {})
	return payment if P.tagged(payment) and payment.get("action", "") != "" else {}

static func draft(wallet, order: Dictionary) -> Dictionary:
	var h = wallet.pc.ship
	var w = h.flight.avionics.world
	if order.model != h.store.model or wallet.blocked("ticket", order.site, order.dest) != "" \
			or not w.passage.is_empty() or (order.plan != "" and order.plan != w.corridor):
		return {}
	# Price the exact trip on a scratch till. The account share never
	# passes through the local purse while the seat is only reserved.
	var desk := {"passage": {}, "captain_credits": int(order.price), "corridor": w.corridor}
	if not Line.buy(desk, order.site, order.dest) or desk.captain_credits != 0:
		return {}
	if desk.passage.get("plan", "") != order.plan or Line.escrow(desk.passage) != order.price:
		return {}
	return desk.passage

static func book(wallet, order: Dictionary, receipt: Dictionary, ticket: Dictionary) -> String:
	var h = wallet.pc.ship
	var w = h.flight.avionics.world
	var shore: int = h.store.shore_berth
	ticket.payment = P.advance(order, receipt, "")
	if not P.valid_ticket(ticket, w.now):
		return wallet.PENDING
	var inflow := int(order.amount) if receipt.phase == "paid" else 0
	w.pending_debit = {}
	w.passage = ticket
	w.bank_inflow += inflow
	h.store.shore_berth = -1
	if not wallet._save():
		w.pending_debit = order
		w.passage = {}
		w.bank_inflow -= inflow
		h.store.shore_berth = shore
		return Shift.t("Could not save. Retrying.")
	return reserved(ticket)

static func reserved(ticket: Dictionary) -> String:
	var pier: String = Line.PIERS[Line.route(ticket)]
	if ticket.payment.phase == "paid":
		return Shift.t("Ticket paid · Board at pier %s") % pier
	return Shift.t("Seat reserved · Board at pier %s") % pier

static func _at_run(h, ticket: Dictionary, site: int, number: int) -> bool:
	if not h.outside or not h.store.recall.is_empty() or h.passage_site() != site \
			or h.visit_berth() != h.flight.berth or not h.ferry \
			or h.ferry.line_id != Line.route(ticket) or not h.at_ferry_gate():
		return false
	# Use the native gate test on copies. Nothing rides or pays for a leg
	# until Home records the real boarding after a confirmed payment.
	var shadow := {"now": h.flight.avionics.world.now, "passage": ticket.duplicate(true),
		"ports": {str(site): {"credits": 0}}}
	return Line.board(shadow, site, number)

# Home calls this before its own transaction. Empty means proceed normally.
static func action(wallet, op: String, site: int, number: int) -> String:
	var h = wallet.pc.ship
	var w = h.flight.avionics.world
	var ticket: Dictionary = w.passage
	var order: Dictionary = ticket.get("payment", {})
	if op not in ["board", "cancel"] or not P.tagged(order):
		return ""
	if not P.valid_ticket(ticket, w.now) or not wallet.Checkout.owns(wallet, order) \
			or not h.outside or h.passage_site() != site or not h.store.recall.is_empty():
		return Shift.t("Check your ticket and pier.")
	if order.phase == "paid":
		if op == "cancel":
			return Shift.t("Ticket paid. Use it on your next crossing.")
		if ticket.phase == "booked" and not _at_run(h, ticket, site, number):
			return reserved(ticket)
		return ""
	if order.action != "" or not w.pending_debit.is_empty():
		return Shift.t("Checking your ticket…")
	if order.site != site or (op == "board" and not _at_run(h, ticket, site, number)):
		return Shift.t("Check your ticket and pier.")
	var intent := order.duplicate(true)
	intent.action = "commit" if op == "board" else "cancel"
	if op == "board":
		intent.board_run = number
	ticket.payment = intent
	if not wallet._save():
		ticket.payment = order
		return Shift.t("Could not save. Try again.")
	wallet.retry_at = 0
	wallet.retry()
	return Shift.t("Checking your ticket…")

static func resolve(wallet, order: Dictionary, receipt: Dictionary) -> String:
	var h = wallet.pc.ship
	var w = h.flight.avionics.world
	var ticket: Dictionary = w.passage
	if not P.valid_ticket(ticket, w.now) or ticket.payment != order or order.phase != "held" \
			or ticket.phase != "booked" or receipt.phase == "held":
		return Shift.t("Checking your ticket…")
	if receipt.phase == "cancelled":
		# Even a losing commit may report cancellation. The server has
		# already released its share. Only restore the actual local stake.
		w.captain_credits += int(order.local)
		w.passage = {}
		if not wallet._save():
			w.captain_credits -= int(order.local)
			w.passage = ticket
			return Shift.t("Could not save. Retrying.")
		return Shift.t("Ticket cancelled · %d cr returned") % int(order.price)
	# A lost cancel race is a paid ticket, never local change. Save it
	# before boarding so a failed second save leaves a usable ticket.
	ticket.payment = P.advance(order, receipt, "")
	w.bank_inflow += int(order.amount)
	if not wallet._save():
		ticket.payment = order
		w.bank_inflow -= int(order.amount)
		return Shift.t("Could not save. Retrying.")
	if order.action == "commit" and wallet.Checkout.owns(wallet, order) \
			and w.passage == ticket and _at_run(h, ticket, order.site, order.board_run):
		var note: String = h.passage_action("board", order.board_run, order.site)
		if Line.travelling(w.passage):
			return note
	return reserved(ticket)
