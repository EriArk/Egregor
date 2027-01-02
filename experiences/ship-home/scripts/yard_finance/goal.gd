# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A read-only view of the single pin already saved by Checkout. Never add the
## advertised fee or a receipt to the wallet. A delivery may already be net.
const Words = preload("words.gd")
const Sale = Words.Sale
const Price = Words.Price


static func t(key: String) -> String:
	return Price.L.t(key, "yard-goal")


static func view(pc, sku := "") -> Dictionary:
	if not pc or not pc.get("ship") or not pc.get("wallet"):
		return {}
	var h = pc.ship
	var a = h.flight.avionics
	var book: Sale.Ledger = a.world.get("finance")
	if not book:
		return {}
	var goal := book.goal()
	if goal.is_empty() or goal.hull != h.store.model or (sku != "" and goal.sku != sku):
		return {}
	if h.profile == "" or h.profile != h.store.owner or not h.store.writable \
			or h.crew.bridge.guest or h.flight.remote_helm or pc.visiting() \
			or pc.wallet.pending() or pc.captain_freight.writing or pc.workshop.busy:
		return {}
	var part := Price.L.t(Words.Parts.FITTINGS[goal.sku].name, "devices")
	if goal.sku in a.installed or pc.has_free_kit(goal.sku):
		return {"part": part, "status": Words.t("Goal reached"), "balance": ""}
	# Same signed empty return and current tank as the existing delivery notice.
	var funds := book.target(a.world.captain_credits, pc.wallet.total(), Sale.reserve(pc))
	if funds.is_empty():
		return {}
	var status := Words.t("Enough for the return trip")
	if not funds.can_return:
		status = t("Short %s for fuel" if funds.can_pay else "%s to go") % Price.money(funds.shortfall)
	var total := Price.money(funds.available)
	var balance := t("Total %s · Fuel covered") % total
	if funds.reserve > 0:
		var after := maxi(0, funds.available - funds.reserve)
		balance = t("Total %s · After fuel %s") % [total, Price.money(after)]
	return {"part": part, "status": status, "balance": balance}


# Same unpin button, including its accessible name. No extra focus or input.
static func pin(pc, sku: String, action: String) -> String:
	var current := view(pc, sku)
	return action if current.is_empty() else action + " · " + current.status


# The existing left-page heading fits between the two paging arrows.
# Do not turn the pin into a job, route, history row or selectable control.
static func journal(page, heading: String) -> bool:
	var current := view(page.ship.get("computer"))
	if current.is_empty():
		return false
	page.text(Vector2(207, 137), heading, 19, page.PLUM, 329, HORIZONTAL_ALIGNMENT_CENTER)
	page.text(Vector2(207, 162), current.part + " · " + current.status, 18, page.TEAL, 329, HORIZONTAL_ALIGNMENT_CENTER)
	return true
