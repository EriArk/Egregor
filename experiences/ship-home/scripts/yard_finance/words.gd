# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short player-facing outcomes. The internal cost breakdown stays off the desk.
const Price = preload("../yard_pricing/labels.gd")
const Parts = preload("../yard_catalog.gd")
const Sale = preload("checkout.gd")


static func t(source: String) -> String:
	return Price.L.t(source, "yard-finance")


static func benefit(model: Dictionary) -> String:
	return t("%d ore per deposit · Sell up to %d at once") % [model.yield_ore, model.lot]


static func progress(funds: Dictionary) -> String:
	if funds.is_empty():
		return ""
	if funds.reserve == 0:
		return t("Enough to buy") if funds.can_pay else Price.t("Short %s") % Price.money(funds.missing)
	if funds.can_return:
		return t("Enough for the return trip")
	return t("Need %s more with the return trip") % Price.money(funds.shortfall)


static func target(book, cash: int, available: int, reserve: int) -> String:
	var goal: Dictionary = book.goal()
	var funds: Dictionary = book.target(cash, available, reserve)
	if funds.is_empty():
		return ""
	var part: String = Price.L.t(Parts.FITTINGS[goal.sku].name, "devices")
	return part + " · " + progress(funds)


static func goal_status(pc) -> String:
	var a = pc.ship.flight.avionics
	var book: Sale.Ledger = a.world.get("finance")
	if not book or pc.wallet.pending():
		return ""
	var goal := book.goal()
	if goal.is_empty() or goal.hull != pc.ship.store.model:
		return ""
	if goal.sku in a.installed or pc.has_free_kit(goal.sku):
		return t("Goal reached")
	return target(book, a.world.captain_credits, pc.wallet.total(), Sale.reserve(pc))


# Optional delivery-result caption. Call after a successful local save only.
static func arrival(pc, row: Dictionary) -> String:
	var world = pc.ship.flight.avionics.world
	if not world.get("finance") or world.deliveries.is_empty() or not is_same(world.deliveries.back(), row):
		return ""
	var book: Sale.Ledger = world.finance
	if row.get("statement", {}).get("withheld", 0) > 0 and book.remaining() == 0 \
			and book.contract().get("last", {}).get("source") == row.get("id"):
		return paid(book)
	return goal_status(pc)


static func cash_left(funds: Dictionary) -> String:
	if not funds.can_return:
		return progress(funds)
	return Price.t("Left %s") % Price.money(funds.left)


static func loan_summary(view: Dictionary) -> String:
	return t("%s now · %s total") % [Price.money(view.terms.down), Price.money(view.total)] + "\n" \
			+ t("Repay %s · 25%% of net freight earnings") % Price.money(view.debt) + "\n" \
			+ t("Only Bison is pledged. Pay it off here anytime.")


static func payment(amount: int) -> String:
	return t("Pay %s") % Price.money(amount)


static func paid(book) -> String:
	if book.remaining() <= 0:
		return t("Paid off · Bison released")
	return t("Bison · %s left to pay") % Price.money(book.remaining())

# Opt-in applies prospectively. The original freight instruction never changes.
static func instruction(enable: bool, review: bool) -> String:
	var caption := t("25% of profits from new orbital jobs and dock checks") if enable \
			else t("Stop payments from orbital jobs and dock checks?")
	if review:
		caption += "\n" + (t("Keep fuel and costs covered. Stop anytime.") if enable \
				else t("Freight stays at 25% of profit."))
	return caption


static func automatic(book) -> String:
	var estimate: Dictionary = book.estimate(book.remaining(), true)
	if estimate.is_empty() or estimate.payment <= 0:
		return t("25% of freight profit · Pay early anytime")
	return t("About %s per freight run") % Price.money(estimate.payment)
