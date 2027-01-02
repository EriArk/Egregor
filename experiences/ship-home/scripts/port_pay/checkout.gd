# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Durable intent is the retry queue. An attempt is only a session guard.
## No account decision is inferred from an SDK timeout or a missing page.
const P = preload("protocol.gd")
const Fare = preload("fare.gd")
const Shift = preload("shift.gd")
const Bill = P.Bill
const Identity = preload("manifest.gd")
const AGAIN_MS := 5000
var _attempt := {}

static func owns(wallet, order: Dictionary) -> bool:
	var h = wallet.pc.ship
	var pilot = h.store.pilot
	return h.store.writable and not h.crew.bridge.guest and not h.flight.remote_helm \
		and h.profile == order.profile and h.store.owner == order.profile \
		and Identity.owner(pilot, order.profile, order.pilot) and pilot.world == h.flight.avionics.world

static func _stamp(wallet, order: Dictionary, booked: bool) -> Dictionary:
	var h = wallet.pc.ship
	return {"home": h.get_instance_id(), "world": h.flight.avionics.world.get_instance_id(),
		"pilot": h.store.pilot.get_instance_id(), "host": wallet.pc.captain_freight.host.get_instance_id(),
		"order": order.duplicate(true), "booked": booked}

static func _current(wallet, order: Dictionary, booked: bool) -> bool:
	var w = wallet.pc.ship.flight.avionics.world
	if not wallet.linked() or not owns(wallet, order) or order.pilot != wallet.pc.captain_freight.account_id:
		return false
	if booked:
		return w.pending_debit.is_empty() and P.valid_ticket(w.passage, w.now) and Fare.active(w) == order
	return P.valid_pending(order) and w.pending_debit == order and w.valid_debit(order)

func send(wallet, order: Dictionary, booked: bool) -> bool:
	var feed = wallet.pc.captain_freight
	if not _current(wallet, order, booked) or feed.payment_version != P.VERSION:
		return false
	if order.phase == "paid" and not _deliverable(wallet, order):
		return false
	_attempt = _stamp(wallet, order, booked)
	wallet._unsent = ""
	feed._send("spend", P.request(order))
	return true

# Test the original offer before recording commit. A decided request must
# never switch to cancel on retry, even after a dock or price change.
static func _matches(wallet, order: Dictionary) -> bool:
	var pc = wallet.pc
	var h = pc.ship
	var kind: String = order.purpose
	if not h.store.pilot.course.graduated or h.store.model != order.model or wallet.blocked(kind, order.site, order.dest) != "":
		return false
	if kind in Bill.KINDS:
		return Bill.normalize(order.service_quote) == wallet.service_bill(kind, int(order.price))
	if not P.Fleet.Rates.matches_debit_price(order):
		return false
	if kind in P.Fleet.SELLABLE:
		return pc.captain_freight.vessels
	if P.purpose(kind) == "outfitting" and not pc.captain_freight.outfitting:
		return false
	return not pc.has_free_kit(kind)

static func _deliverable(wallet, order: Dictionary) -> bool:
	if order.purpose == "ticket":
		return not Fare.draft(wallet, order).is_empty()
	var h = wallet.pc.ship
	if h.store.model != order.model or wallet.blocked(order.purpose, order.site, order.dest) != "":
		return false
	if order.purpose not in Bill.KINDS:
		return P.Fleet.Rates.matches_debit_price(order)
	var quote: Dictionary = order.service_quote
	var a = h.flight.avionics
	if quote.has("fill") and Bill.reading(a.fuel) + int(quote.fill) > Bill.FULL:
		return false
	if quote.has("rack") and a.missiles > int(quote.rack):
		return false
	return true

# Apply only the metered fill, missiles and repairs in the paid order. New
# damage and fuel spent during the round trip do not increase that grant.
static func service(a, quote: Dictionary) -> void:
	if quote.has("fill"):
		a.fuel = (Bill.reading(a.fuel) + int(quote.fill)) / float(Bill.UNIT)
	if quote.has("rack"):
		a.missiles += Bill.MAGAZINE - int(quote.rack)
	if quote.has("parts"):
		var before := Bill.condition(a)
		a.repair_plant()
		var repaired: Array[float] = []
		for i in before.size():
			var missing := maxi(0, int(quote.parts[i]) - int(before[i]))
			repaired.append((Bill.UNDAMAGED - missing) / float(Bill.PART))
		a.hull = repaired[0]
		a.plant.fighter = repaired[1]
		for i in Bill.Plant.PARTS.size():
			a.plant.health[Bill.Plant.PARTS[i]] = repaired[i + 2]

static func owed(wallet, order: Dictionary) -> String:
	var h = wallet.pc.ship
	if h.store.model != order.model or wallet.pc.freight_port() != order.site:
		return Shift.t("Paid · Return to %s with %s") % [Shift.Places.port_name(int(order.site)), P.Fleet.MODELS[order.model].title]
	if order.has("service_quote") and wallet.blocked(order.purpose, order.site, order.dest) == "":
		return Shift.t("Paid · Make room for the supplies")
	return Shift.t("Paid · Return to %s for your order") % Shift.Places.port_name(int(order.site))

static func _store(wallet, order: Dictionary, next: Dictionary) -> bool:
	var w = wallet.pc.ship.flight.avionics.world
	w.pending_debit = next
	if wallet._save():
		return true
	w.pending_debit = order
	return false

static func _held(wallet, order: Dictionary, receipt: Dictionary) -> String:
	if order.phase != "new":
		return Shift.t("Checking payment…")
	var action := "cancel"
	if order.purpose == "ticket":
		var ticket := Fare.draft(wallet, order)
		if not ticket.is_empty():
			return Fare.book(wallet, order, receipt, ticket)
	elif _matches(wallet, order):
		action = "commit"
	var intent := P.advance(order, receipt, action)
	if not _store(wallet, order, intent):
		return Shift.t("Could not save. Retrying.")
	wallet.retry_at = 0
	wallet.retry()
	return Shift.t("Checking payment…") if action == "commit" else Shift.t("Cancelling order…")

static func _paid(wallet, order: Dictionary, receipt: Dictionary) -> String:
	if not _deliverable(wallet, order):
		if order.phase != "paid" and not _store(wallet, order, P.advance(order, receipt, order.action)):
			return Shift.t("Could not save. Retrying.")
		return owed(wallet, order)
	if order.purpose == "ticket":
		return Fare.book(wallet, order, receipt, Fare.draft(wallet, order))
	return wallet._deliver(order, true)

func settle(wallet, order: Dictionary, booked: bool, data: Dictionary, issue: String) -> void:
	if _attempt.is_empty() or not _current(wallet, order, booked) or _attempt != _stamp(wallet, order, booked):
		return
	_attempt = {}
	wallet.retry_at = Time.get_ticks_msec() + AGAIN_MS
	var pc = wallet.pc
	# A refusal before a hold is distinct from an unconfirmed cancellation.
	# Never clear a prior hold, payment or changed operation on an error code.
	if issue != "":
		if not booked and order.phase == "new" and data.is_empty() \
				and issue in ["insufficient_credits", "credit_quote_changed", "ship_not_issued"]:
			wallet._declined = order.operation_id
			pc.payment_notice(Shift.t("Payment declined") if wallet._release(order, false) else Shift.t("Could not save. Retrying."))
		else:
			pc.payment_notice(Shift.t("Payment pending · Reconnect to continue"))
		return
	var receipt := P.proof(order, data)
	if not receipt.is_empty() and order.has("receipt"):
		# An observed hold must precede its terminal decision. Other purchases
		# may advance the shared cursor further between the two replies.
		var transition := int(order.phase == "held" and receipt.phase != "held")
		if receipt.cursor < int(order.receipt.cursor) + transition:
			receipt = {}
	if receipt.is_empty() or (order.phase == "paid" and receipt.phase != "paid"):
		pc.payment_notice(Shift.t("Checking payment…"))
		return
	wallet._confirmed_receipt(receipt)
	var note: String
	if booked:
		note = Fare.resolve(wallet, order, receipt)
	elif receipt.phase == "held":
		note = _held(wallet, order, receipt)
	elif receipt.phase == "cancelled":
		note = Shift.t("Order cancelled · %d cr returned") % int(order.price) if wallet._release(order, false) else Shift.t("Could not save. Retrying.")
	else:
		note = _paid(wallet, order, receipt)
	if note != "":
		pc.payment_notice(note)
