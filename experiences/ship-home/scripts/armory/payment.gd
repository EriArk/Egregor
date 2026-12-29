# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the money order survives a closed counter. The pilot must still be
## looking at the same offer to exchange the confirmed credits for equipment.
const Rules = preload("../keel_book/rules.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const Binding = preload("../kit_folio/binding.gd")
const Commission = Binding.Commission
const Duty = preload("../registry/duty.gd")
const Loadout = Binding.Loadout
const Lang = Binding.Language
const KIND := "armory"
const FIELDS := ["purpose", "site", "dest", "price", "amount", "cursor", "pilot", "operation_id"]
const DECLINED := ["insufficient_credits", "credit_quote_changed", "payment_changed",
		"unsupported_method", "ship_not_issued"]
const CHANGED := "Balance changed · Review the price again."
const RETRY := "Payment pending · Reconnecting to dispatch."
const UNSAVED := "Save failed · Payment pending"
const RETAINED := {
	"en":"Order changed · %d cr kept in wallet",
	"ru":"Заказ изменился · %d кр. осталось в кошельке",
	"zh_Hans":"订单已变更 · %d 信用点已留在钱包中",
	"es":"Pedido modificado · %d cr en la cartera",
	"pt_BR":"Pedido alterado · %d cr na carteira",
	"ja":"注文変更 · %d Cr はウォレットに残りました"
}
const AFTER_ISSUE := {
	"en":"Account credits for gear unlock after you receive your ship.",
	"ru":"Снаряжение можно оплатить со счёта после получения корабля.",
	"zh_Hans":"领取飞船后才能用账户信用点购买装备。",
	"es":"Podrás pagar el equipo con tu cuenta cuando recibas la nave.",
	"pt_BR":"Use créditos da conta para equipamento após receber sua nave.",
	"ja":"船の受領後はアカウントのクレジットで装備を購入できます。"
}
signal resolved(ok: bool, note: String)

var _live := {}
var _attempt := {}
var _declined := {}
var _reserving := false


# The SDK uses a random payment ID. The local arms-… quote, engraving and
# inventory never travel with it. JSON restores whole numbers as floats.
static func valid_debit(order: Variant) -> bool:
	return Rules.exact(order, FIELDS) and order.purpose == KIND \
			and Rules.whole(order.site, Rules.HOME, Rules.HOME) and Rules.whole(order.dest, -1, -1) \
			and Rules.whole(order.price, 1, 500) and Rules.whole(order.amount, 1, int(order.price)) \
			and Rules.whole(order.cursor, 0, Rules.MAX_TOTAL - int(order.amount)) \
			and order.pilot is String and not order.pilot.is_empty() and Rules.uuid(order.pilot) == order.pilot \
			and order.operation_id is String and Rules.valid_key(order.operation_id)


func cancel() -> void:
	_live = {}


func hint(wallet) -> String:
	var feed = wallet.pc.captain_freight
	if wallet.pending():
		return Lang.t(wallet.PENDING, "devices")
	if wallet.linked() and feed.ready_manifest and feed.spending and not feed.outfitting \
			and not Identity.local(wallet.pc.ship).is_empty() and feed.account_id == wallet.pc.ship.store.pilot.actor:
		return AFTER_ISSUE.get(Lang.current(), AFTER_ISSUE.en)
	return ""


func available(wallet) -> int:
	var h = wallet.pc.ship
	if Identity.local(h).is_empty():
		return 0
	var feed = wallet.pc.captain_freight
	# A trainee can see the account balance and pay for passage before
	# dispatch opens outfitting. Local earnings remain usable independently.
	if wallet.linked() and feed.account_id == h.store.pilot.actor and feed.outfitting \
			and Rules.whole(feed.balance, 0, Rules.MAX_TOTAL) \
			and Rules.whole(feed.exchange_quote.get("cursor"), 0, Rules.MAX_TOTAL):
		return wallet.total()
	return h.store.pilot.world.captain_credits


# The book pauses Home but the SDK keeps receiving. Let the normal poller
# read its next manifest without starting any flight, berth or office work.
func poll(wallet) -> void:
	if not wallet.linked():
		cancel()
		return
	if not _live.is_empty() and (not _live.guard.is_valid() or not _live.guard.call()):
		cancel()
	var h = wallet.pc.ship
	var feed = wallet.pc.captain_freight
	if wallet.pending():
		if h.flight.avionics.world.pending_debit.get("purpose") == KIND:
			wallet.retry()
	elif feed.read_required and Time.get_ticks_msec() >= feed.next_poll and not feed.writing \
			and feed.ticket.is_empty() and feed.host.pending.is_empty() \
			and not Identity.local(h).is_empty() and feed.account_id == h.store.pilot.actor:
		feed.poll(h.profile, 0, feed.site)


static func _access(p, offer: Dictionary) -> String:
	var kind: Variant = offer.get("kind")
	if kind not in Commission.SERVICES:
		return ""
	var why := Duty.why(p.world, kind)
	if why != "":
		return why
	if Duty.current(p.world) != p.career or p.world.captain_duty.get_ref() != p:
		return Binding.t("The counter is closed. Try again later.")
	return ""


static func _draft(h, offer: Dictionary) -> Loadout:
	var p = h.store.pilot
	if p.gear.in_range() or not Rules.whole(offer.get("price"), 0, 500):
		return null
	var draft := Loadout.new()
	if not draft.restore(p.gear.snapshot(), p.actor) or offer.get("id") in draft.wall():
		return null
	# fulfill re-quotes the exact instance, its next order, options, materials,
	# magazine/condition and capacity. Never publish a UI-supplied object.
	var receipt := Commission.fulfill(draft, offer) if offer.get("kind") in Commission.SERVICES else draft.fulfill(offer)
	if receipt.is_empty():
		return null
	for sku: String in offer.materials:
		if not Rules.whole(h.store.drift.stock.get(sku), int(offer.materials[sku]), Rules.LIMIT):
			return null
	return draft


# Empty means the local transaction committed. A non-empty note releases
# the book's input ticket immediately, including during a network request.
func buy(wallet, offer: Dictionary, at_counter: Callable) -> String:
	var h = wallet.pc.ship
	var stamp := Identity.local(h)
	if stamp.is_empty() or not at_counter.is_valid() or not at_counter.call():
		return Binding.t("The counter is closed. Try again later.")
	if wallet.pending():
		return Lang.t(wallet.PENDING, "devices")
	var why := _access(h.store.pilot, offer)
	if why != "":
		return why
	var draft := _draft(h, offer)
	if not draft:
		return Binding.t("Gear changed. Check it before retrying.")
	var p = h.store.pilot
	var w = p.world
	var cost := int(offer.price)
	var shortfall := maxi(0, cost - w.captain_credits)
	if shortfall == 0:
		return "" if _commit(h, 0, draft, offer) else Lang.t("Save failed · No payment taken", "devices")
	var credits := available(wallet)
	if credits < cost:
		return Binding.t("Short by %d cr.") % (cost - credits)
	var feed = wallet.pc.captain_freight
	# Never queue an unsent purchase behind another request while Start
	# pauses normal manifest polling. Wait for a fresh confirmation instead.
	if feed.writing or not feed.ticket.is_empty() or not feed.host.pending.is_empty():
		return Lang.t("Checking balance…", "devices")
	if w.bank_inflow > Rules.LIMIT - shortfall:
		return Lang.t(CHANGED, "devices")
	var order := {"purpose":KIND, "site":Rules.HOME, "dest":-1, "price":cost, "amount":shortfall}
	_live = {"stamp":stamp, "offer":offer.duplicate(true), "guard":at_counter,
			"gear":p.gear.get_instance_id(), "session":p.gear.session(), "hand":p.gear.hand(),
			"before":Binding._stable(p.gear.snapshot()), "ship":h.store.model}
	var cached: Dictionary = h.store.region_state
	_reserving = true
	var note: String = wallet._start_debit(order)
	_reserving = false
	if note != wallet.PENDING:
		cancel()
		if Identity.local(h) == stamp:
			h.store.region_state = cached
		return Lang.t(note, "devices")
	if _attempt.get("order") != order:
		# A save listener occupied the transport or detached the pilot before
		# the first send. Never turn an unsent order into a late debit.
		cancel()
		_declined[order.operation_id] = "unsent"
		if Identity.local(h) == stamp and w.pending_debit == order and _discard(h, order):
			return Lang.t("Checking balance…", "devices")
		return Lang.t(UNSAVED, "devices")
	return Lang.t(note, "devices")


func _current(h, order: Dictionary, stamp: Array) -> Loadout:
	if _live.is_empty() or _live.order != order or _live.stamp != stamp or _live.offer.price != order.price:
		return null
	var p = h.store.pilot
	var gear: Loadout = p.gear
	if not _live.guard.is_valid() or not _live.guard.call() or _live.ship != h.store.model \
			or _live.gear != gear.get_instance_id() or _live.session != gear.session() \
			or _live.hand != gear.hand() or _live.before != Binding._stable(gear.snapshot()) \
			or p.world.captain_credits + int(order.amount) != int(order.price):
		return null
	return _draft(h, _live.offer)


# The caller's transport already matches the SDK ticket. Also bind the
# attempt to the exact active profile/world, including errors with no body.
static func _owner(wallet, order: Dictionary) -> Array:
	if not valid_debit(order) or not wallet.linked() or wallet.pc.captain_freight.account_id != order.pilot:
		return []
	var stamp := Identity.local(wallet.pc.ship)
	if stamp.is_empty() or stamp[0] != order.pilot or wallet.pc.ship.store.pilot.world.pending_debit != order:
		return []
	return stamp


func before_send(wallet, order: Dictionary) -> bool:
	var stamp := _owner(wallet, order)
	if stamp.is_empty():
		cancel()
		return false
	if _declined.has(order.operation_id):
		# A failed local acknowledgement of a refusal must never turn into
		# a new charge (notably if the ship gets issued in the meantime).
		wallet.retry_at = Time.get_ticks_msec() + 5000
		_clear_refusal(wallet, order)
		return false
	if _reserving:
		if _live.is_empty() or _live.stamp != stamp or not _live.guard.is_valid() or not _live.guard.call():
			return false
		_live.order = order.duplicate()
		# A save listener can change the acting pilot or the hold between
		# reservation and first send. Retries settle the existing obligation.
		if _live.offer.kind in Commission.SERVICES:
			var h = wallet.pc.ship
			if _access(h.store.pilot, _live.offer) != "" or not _current(h, order, stamp):
				return false
	_attempt = {"stamp":stamp, "order":order.duplicate()}
	return true


func _discard(h, order: Dictionary) -> bool:
	var w = h.store.pilot.world
	var cached: Dictionary = h.store.region_state
	w.pending_debit = {}
	if not h.store.save(h.rows):
		w.pending_debit = order
		h.store.region_state = cached
		return false
	_declined.erase(order.operation_id)
	return true


func _clear_refusal(wallet, order: Dictionary) -> void:
	var issue: String = _declined[order.operation_id]
	var note := Lang.t(CHANGED, "devices")
	if issue == "ship_not_issued":
		note = AFTER_ISSUE.get(Lang.current(), AFTER_ISSUE.en)
	if not _discard(wallet.pc.ship, order):
		note = Lang.t(UNSAVED, "devices")
	_notice(wallet, false, note)


static func _receipt(order: Dictionary, data: Dictionary) -> bool:
	# Replaying the same receipt can return a later cursor/balance.
	return data.get("player_id") == order.pilot and data.get("operation_id") == order.operation_id \
			and Rules.whole(data.get("amount"), int(order.amount), int(order.amount)) \
			and Rules.whole(data.get("balance"), 0, Rules.MAX_TOTAL) \
			and Rules.whole(data.get("cursor"), int(order.cursor) + int(order.amount), Rules.MAX_TOTAL)


func settle(wallet, order: Dictionary, data: Dictionary, issue: String) -> void:
	# A delayed callback for an earlier debit cannot cancel a newer attempt.
	if _attempt.get("order") != order:
		return
	var stamp := _owner(wallet, order)
	if stamp.is_empty():
		# A write lock may have arrived while dispatch was answering. Even
		# then a matched refusal is final. Do not touch the inactive save.
		if issue in DECLINED and wallet.linked() \
				and wallet.pc.captain_freight.account_id == order.pilot:
			_declined[order.operation_id] = issue
		cancel()
		_attempt = {}
		return
	if _attempt.get("stamp") != stamp:
		return
	_attempt = {}
	wallet.retry_at = Time.get_ticks_msec() + 5000
	if issue in DECLINED:
		cancel()
		_declined[order.operation_id] = issue
		_clear_refusal(wallet, order)
		return
	if not issue.is_empty() or not _receipt(order, data):
		_notice(wallet, false, Lang.t(RETRY, "devices"))
		return
	wallet.pc.captain_freight.balance = int(data.balance)
	var h = wallet.pc.ship
	var draft := _current(h, order, stamp)
	var paid := int(order.amount)
	if not draft:
		cancel()
	if not _commit(h, paid, draft, _live.get("offer", {})):
		_notice(wallet, false, Lang.t(UNSAVED, "devices"))
		return
	cancel()
	if draft:
		_notice(wallet, true, Binding.t("Saved.") + " · −" + Lang.t("%d cr", "passage") % int(order.price))
	else:
		_notice(wallet, false, RETAINED.get(Lang.current(), RETAINED.en) % paid)


func _notice(wallet, ok: bool, note: String) -> void:
	wallet.pc.payment_notice(note)
	resolved.emit(ok, note)


# The loadout, complete price into the port till, salvage and removal of
# the pending order cross one save boundary. With no live delivery only
# the confirmed shortfall enters the regional money supply.
static func _commit(h, paid: int, draft: Loadout, offer: Dictionary) -> bool:
	var p = h.store.pilot
	var w = p.world
	if w.bank_inflow > Rules.LIMIT - paid:
		return false
	var old: Dictionary = w.pending_debit
	var cached: Dictionary = h.store.region_state
	var credits: int = w.captain_credits
	var till: Dictionary = w.ports[str(Rules.HOME)]
	var balance: int = till.credits
	var stock: Dictionary = h.store.drift.stock
	w.pending_debit = {}
	w.bank_inflow += paid
	w.captain_credits += paid
	if draft:
		for sku: String in offer.materials:
			stock[sku] -= int(offer.materials[sku])
		w.undo_local_payment(Rules.HOME, int(offer.price))
		if p._publish(p.course, p.career, draft, p.anchor):
			return true
		for sku: String in offer.materials:
			stock[sku] += int(offer.materials[sku])
	elif h.store.save(h.rows):
		return true
	w.bank_inflow -= paid
	w.captain_credits = credits
	till.credits = balance
	w.pending_debit = old
	h.store.region_state = cached
	return false
