# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A local receipt belongs to one bakery visit. The regular port directory
## still owns freight access, including while there is nothing on the rack.
const L = preload("../game_language.gd")
const Chain = preload("connections.gd")
const Life = preload("../district_life.gd")
const SITE := Chain.TOWN
const ID := "bakery-loaf"


static func t(words: String) -> String:
	return L.t(words, "bread")


static func here(pc) -> bool:
	var h = pc.ship
	return pc.page == pc.LOCAL and pc.terminal == SITE and h.outside and pc.local_port() == SITE \
			and not pc.visiting() and pc.freight_port() == SITE and is_instance_valid(h.flight.atoll) \
			and h.flight.atoll.nearby(h.walker.global_position) == "bread_exchange"


static func stock_message(q: Dictionary) -> String:
	if q.ok:
		return t("Loaves left · %d") % q.free
	if q.reason == "household":
		return t("Set aside for local families")
	return t("Waiting for the next bake")


static func entry(pc, w) -> bool:
	if not here(pc):
		return false
	var q := Chain.loaf_quote(w)
	var title := t(Life.LOAF[1])
	var line := t("1 loaf · %d cr") % q.total if q.ok else t("Sold out")
	pc.items.append({"id": ID, "name": title, "measure": line, "body": stock_message(q),
			"symbol": "bag", "loaf": q, "pilot": pc.ship.profile, "region": w.get_instance_id(),
			"book": pc.ship.store.get_instance_id()})
	return true


static func blocked(pc, w, row: Dictionary) -> String:
	var h = pc.ship
	if not here(pc) or row.pilot != h.profile or row.region != w.get_instance_id() \
			or row.book != h.store.get_instance_id() or h.crew.bridge.guest:
		return t("Come back to the bakery as captain of your own ship.")
	if not h.store.writable:
		return t("Saving is unavailable.")
	if not w.pending_debit.is_empty():
		return t("Settle the last payment first.")
	if w.life.meals.get("bread", 0) >= Life.CAP:
		return t("Another loaf won’t fit in your bag.")
	if row.loaf.ok and w.captain_credits < row.loaf.total:
		return t("Short on local credits? Try a delivery.")
	return ""


static func button(pc, row: Dictionary) -> void:
	var w = pc.ship.flight.avionics.world
	var q: Dictionary = row.loaf
	var reason := blocked(pc, w, row)
	pc.action.text = t("Buy one · %d cr") % q.total if q.ok else t("Check the shelf")
	pc.action.disabled = reason != ""
	pc.action.show()
	pc.notice.text = reason


static func buy(pc, row: Dictionary) -> Dictionary:
	var h = pc.ship
	var w = h.flight.avionics.world
	var reason := blocked(pc, w, row)
	if not pc.visible or pc.items.is_empty() or pc.index < 0 or pc.index >= pc.items.size() \
			or not is_same(pc.items[pc.index], row):
		return {"ok": false, "note": t("Check the shelf")}
	if reason != "" or not row.loaf.ok:
		return {"ok": false, "note": reason}
	# The local sale changes just this port, one pocket and local credits.
	# Roll back those exact records even if a refused save can't be reloaded.
	var port: Dictionary = w.ports[str(SITE)]
	if not port.has_all(["connections", "bakery"]):
		return {"ok": false, "note": t("Check the shelf")}
	var original := {"connections": port.connections.duplicate(true), "bakery": port.bakery.duplicate(true),
			"credits": port.credits}
	var balance: int = w.captain_credits
	var meals: Dictionary = w.life.meals
	var old: int = meals.get("bread", 0)
	var present := meals.has("bread")
	var result := Chain.buy_loaf(w, row.loaf, Life.CAP - old)
	if not result.ok:
		return {"ok": false, "note": t("New batch. Check the price again.")}
	meals.bread = old + 1
	if not h.store.save(h.rows):
		for key in original:
			port[key] = original[key]
		w.captain_credits = balance
		if present: meals.bread = old
		else: meals.erase("bread")
		return {"ok": false, "note": t("Couldn’t save. You weren’t charged.")}
	return {"ok": true, "note": t("Loaf in your bag · Paid %d cr") % result.total, "receipt": result}


static func activate(pc, row: Dictionary) -> void:
	var result := buy(pc, row)
	pc.refresh()
	var where: int = pc.items.find_custom(func(item): return item.id == ID)
	if where >= 0:
		pc.select(where)
	if result.note != "":
		pc.notice.text = result.note
