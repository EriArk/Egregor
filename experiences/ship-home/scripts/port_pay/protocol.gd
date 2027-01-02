# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One immutable request per order. The SDK adds the current epoch. Never
## replay an order if that would silently change its original epoch.
const Money = preload("settlement.gd")
const Line = preload("../public_line.gd")
const Fleet = preload("../fleet.gd")
const Bill = preload("../ship_service/bill.gd")
const Channel = preload("../nearshore/channel.gd")
const R = preload("../egregore_regions.gd")
const VERSION := 2
const CURRENCY := "cr"
const BASE := ["pilot", "profile", "model", "operation_id", "purpose", "site", "dest",
	"amount", "price", "local", "split_v", "cursor", "epoch", "currency", "payment_version",
	"phase", "action"]
const PROOF := ["player_id", "operation_id", "payment_version", "phase", "refunded", "amount", "balance", "cursor"]

static func tagged(order: Dictionary) -> bool:
	# Never downgrade a damaged v2 record to an old one-step debit.
	for key in ["payment_version", "phase", "action", "epoch", "currency", "receipt", "route", "plan", "board_run", "sku"]:
		if order.has(key):
			return true
	return false

static func purpose(sku: String) -> String:
	if sku in Bill.KINDS:
		return "service"
	if sku in Fleet.SELLABLE:
		return "vessel"
	if sku in ["scanner", "economiser", "capacitor"]:
		return sku
	return "outfitting" if sku in Fleet.Rates.KITS else sku

static func begin(order: Dictionary, corridor: String) -> void:
	order.merge({"payment_version": VERSION, "epoch": Channel.EPOCH, "currency": CURRENCY,
		"phase": "new", "action": "hold"})
	if order.purpose == "ticket":
		order.plan = corridor if Line.network(order.site) != Line.network(order.dest) else ""
		order.route = Line.path_between(order.site, order.dest, order.plan)

static func request(order: Dictionary) -> Dictionary:
	return {"operation_id": order.operation_id, "epoch": order.epoch, "cursor": int(order.cursor),
		"payment_version": VERSION, "action": order.action, "purpose": purpose(order.purpose),
		"sku": order.purpose, "amount": int(order.amount), "price": int(order.price),
		"site": int(order.site), "dest": int(order.dest)}

static func proof(order: Dictionary, data: Variant) -> Dictionary:
	if not data is Dictionary or not data.has_all(PROOF) \
			or data.player_id != order.pilot or data.operation_id != order.operation_id \
			or not Money.whole(data.payment_version, VERSION, VERSION) \
			or data.phase not in ["held", "paid", "cancelled"] or not data.refunded is bool \
			or data.refunded != (data.phase == "cancelled") \
			or not Money.whole(data.amount, int(order.amount), int(order.amount)) \
			or not Money.whole(data.balance) or not Money.whole(data.cursor, int(order.cursor) + int(order.amount) + int(data.phase != "held")):
		return {}
	# Never preserve an arbitrary response object in the campaign.
	return {"payment_version": VERSION, "phase": data.phase, "refunded": data.refunded,
		"player_id": order.pilot, "operation_id": order.operation_id, "amount": int(data.amount),
		"balance": int(data.balance), "cursor": int(data.cursor)}

static func advance(order: Dictionary, receipt: Dictionary, action: String) -> Dictionary:
	var next := order.duplicate(true)
	next.phase = receipt.phase
	next.receipt = receipt.duplicate()
	next.action = action
	next.erase("board_run")
	return next

static func _fare(order: Dictionary) -> bool:
	if int(order.site) not in Line.PORTS or int(order.dest) not in Line.PORTS \
			or not order.get("plan") is String or not order.get("route") is Array:
		return false
	var crossing := Line.network(order.site) != Line.network(order.dest)
	if (crossing and not Line.PLANS.has(order.plan)) or (not crossing and order.plan != ""):
		return false
	var path := Line.path_between(order.site, order.dest, order.plan)
	if path.size() < 2 or path.size() != order.route.size() or order.price != 2 * Line.FARE * (path.size() - 1):
		return false
	for i in path.size():
		if not Money.whole(order.route[i], path[i], path[i]):
			return false
	return true

static func valid_order(order: Variant) -> bool:
	if not order is Dictionary or not order.has_all(BASE) or Money.escrow(order) < 0 \
			or not Money.whole(order.payment_version, VERSION, VERSION) or order.currency != CURRENCY \
			or order.epoch != Channel.EPOCH or order.model not in Fleet.MODELS \
			or not order.pilot is String or order.pilot.is_empty() \
			or not order.operation_id is String or order.operation_id.length() != 32 \
			or not order.operation_id.is_valid_hex_number() or order.operation_id != order.operation_id.to_lower() \
			or not order.purpose is String \
			or not Money.whole(order.site) or int(order.site) not in R.PORT_CONTACT \
			or not Money.whole(order.dest, -1) or not Money.whole(order.cursor, 0, Money.MAX_SAFE - int(order.amount) - 1):
		return false
	var fields := BASE.size()
	if order.purpose == "ticket":
		if not _fare(order):
			return false
		fields += 2
	elif order.dest != -1:
		return false
	elif order.purpose in Bill.KINDS:
		if not R.services_hulls(int(order.site)) or not Bill.valid(order.get("service_quote"), order.purpose, int(order.price)) \
				or order.service_quote.model != order.model:
			return false
		fields += 1
	elif not R.CONTACTS[int(order.site)].get("shipyard", false) or not order.has("yard_quote") \
			or not Fleet.Rates.matches_debit_price(order) or order.model == order.purpose:
		return false
	else:
		fields += 1
	if order.phase == "new":
		return order.action == "hold" and order.size() == fields
	if order.phase not in ["held", "paid"] or not order.get("receipt") is Dictionary \
			or order.receipt.size() != PROOF.size() or order.receipt.get("phase") != order.phase \
			or proof(order, order.receipt).is_empty():
		return false
	if order.has("board_run"):
		if order.purpose != "ticket" or order.phase != "held" or order.action != "commit" \
				or not Money.whole(order.board_run, 0, 2147483647):
			return false
		fields += 1
	return order.size() == fields + 1 and order.action in ["", "hold", "commit", "cancel"]

static func valid_pending(order: Variant) -> bool:
	if not valid_order(order) or order.has("board_run"):
		return false
	if order.phase == "new":
		return true
	if order.phase == "paid":
		# Still owed locally. Replay the original intent for a fresh proof.
		return order.action in ["hold", "commit", "cancel"]
	return order.action == "cancel" or (order.action == "commit" and order.purpose != "ticket")

static func valid_ticket(ticket: Dictionary, now: int) -> bool:
	var order: Variant = ticket.get("payment")
	if not valid_order(order) or order.purpose != "ticket" or not Line.valid(ticket, now) \
			or order.site != ticket.home or order.dest != ticket.get("dest") or order.plan != ticket.get("plan", ""):
		return false
	if order.phase == "paid":
		return order.action == ""
	if order.phase != "held" or ticket.phase != "booked" or Line.escrow(ticket) != order.price:
		return false
	if order.action == "commit":
		if not order.has("board_run"):
			return false
		var line := Line.route(ticket)
		var start := int(order.board_run) * Line.period(line, order.plan)
		return start <= now and Line.service(start, line, order.plan).origin == order.site
	return order.action in ["", "cancel"]

# A held ticket is priced in full by Line.escrow, but its account share is
# still outside the region until paid. Never spend it or count it twice.
static func external_hold(ticket: Dictionary) -> int:
	var order: Dictionary = ticket.get("payment", {})
	if order.get("payment_version") == VERSION and order.get("phase") == "held":
		return int(order.amount)
	return 0

# Call after validating the native passage, expedition, keel and legacy
# orders. The pending and booked forms of one order must never coexist.
static func valid_world(v: Dictionary) -> bool:
	var pending: Dictionary = v.get("pending_debit", {})
	var ticket: Dictionary = v.get("passage", {})
	var original: Dictionary = ticket.get("payment", {})
	var debit := tagged(pending)
	var fare := tagged(original)
	var prior: Dictionary = v.get("expedition", {}).get("prior", {})
	if prior.has("payment") and (not prior.payment is Dictionary or tagged(prior.payment)):
		return false
	if not debit and not fare:
		return true
	if not v.has("keel_book") or not v.keel_book.get("pilot") is Dictionary:
		return false
	var actor: Variant = v.keel_book.pilot.get("id")
	if debit and (not valid_pending(pending) or pending.pilot != actor):
		return false
	if debit and pending.purpose == "ticket" and not ticket.is_empty():
		return false
	if fare:
		if not valid_ticket(ticket, int(v.now)) or original.pilot != actor:
			return false
		if not pending.is_empty() and (original.action != "" or pending.operation_id == original.operation_id):
			return false
		if debit and pending.profile != original.profile:
			return false
		if original.phase == "paid" and int(original.amount) > int(v.get("bank_inflow", 0)):
			return false
	var incoming := int(pending.get("amount", 0)) if not pending.get("refund", false) else 0
	return int(v.get("bank_inflow", 0)) + incoming + external_hold(ticket) <= Money.MAX_INFLOW

static func normalize(order: Dictionary) -> void:
	if not tagged(order):
		return
	for key in ["payment_version", "split_v", "site", "dest", "amount", "price", "local", "cursor", "board_run"]:
		if order.has(key):
			order[key] = int(order[key])
	if order.has("receipt"):
		for key in ["payment_version", "amount", "balance", "cursor"]:
			order.receipt[key] = int(order.receipt[key])
	if order.has("route"):
		for i in order.route.size():
			order.route[i] = int(order.route[i])
