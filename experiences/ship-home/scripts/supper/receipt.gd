# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## This is a private event on the local campaign, not a workshop item,
## export, paid shift or extra meal in the captain's bag.
const Company = preload("company.gd")
const KEY := "return-flight/dinner"
const SITE := 1
const CATCH := ["fillet","greens","milk","game"]
const SERVED := ["fillet","greens","milk","game","bread"]
const SOUVENIR := "concourse"


static func dish_allowed(source: String, sku: String) -> bool:
	match source:
		"meals": return sku in SERVED
		"pantry": return sku in CATCH
		"house": return sku == "greens"
	return false


static func valid(row: Variant, now: int) -> bool:
	if not row is Dictionary: return false
	if row.is_empty(): return true
	if row.size() != 7 or row.get("version") != 1 or row.get("site") != SITE \
			or row.get("photo") != SOUVENIR or not Company.valid(row.get("people")):
		return false
	var at: Variant = row.get("at")
	return (at is int or at is float) and at >= 0 and at <= now and int(at) == at \
		and row.get("source") is String and row.get("sku") is String and dish_allowed(row.source,row.sku)


static func restore(row: Dictionary) -> Dictionary:
	if row.is_empty(): return {}
	return {"version":1, "site":SITE, "at":int(row.at), "source":row.source,
		"sku":row.sku, "people":row.people.duplicate(), "photo":SOUVENIR}


static func owner(h) -> bool:
	if not h or not h.store or h.profile.is_empty() or h.profile != h.store.owner or h.closing \
			or h.crew.bridge.guest or h.crew.seat or h.flight.remote_helm:
		return false
	var pilot = h.store.pilot
	var w = h.flight.avionics.world
	return is_instance_valid(pilot) and pilot.course.graduated and w.captain_duty != null \
		and w.captain_duty.get_ref() == pilot


static func invited(w) -> bool:
	var record = w.record
	return not record.dinner.is_empty() or record.search_party.has("return") \
		or record.memories.has("met") or record.totals.has("freight")


static func available(w, source: String, sku: String) -> int:
	if not dish_allowed(source,sku): return 0
	if source == "house":
		# The cook needs one unpledged basket in addition to the nursery's
		# resident reserve. The captain doesn't get a basket or a cooking fee.
		var district: Dictionary = w.districts.get(SITE,{})
		var port: Dictionary = w.ports.get(str(SITE),{})
		if district.get("id") != "nursery" or port.is_empty(): return 0
		return int(port.stock[0] - w.reserved_exports(SITE,0) > district.reserve)
	var stock: Dictionary = w.life.meals if source == "meals" else w.life.pantry
	return int(stock.get(sku,0))


static func quote(h, host: Node3D, source: String, sku: String) -> Dictionary:
	if not owner(h) or not h.supper.present(h,host): return {}
	var w = h.flight.avionics.world
	if not w.record.dinner.is_empty() or not invited(w): return {}
	var count := available(w,source,sku)
	if count <= 0: return {}
	return {"pilot":h.profile, "session":h.store.pilot.get_instance_id(), "region":w.get_instance_id(),
		"host":host.get_instance_id(), "people":Company.guests(w),
		"source":source, "sku":sku, "count":count}


# One confirmation, one save. No mutation on a changed guest list,
# displaced actor, stale line, vanished portion or disconnected player.
static func share(h, host: Node3D, shown: Dictionary) -> String:
	if not shown.get("source") is String or not shown.get("sku") is String \
			or not h.store.writable or not is_instance_valid(host):
		return "changed"
	if quote(h,host,shown.source,shown.sku) != shown:
		return "changed"
	var w = h.flight.avionics.world
	var row := {"version":1, "site":SITE, "at":w.now, "source":shown.source,
		"sku":shown.sku, "people":shown.people.duplicate(), "photo":SOUVENIR}
	if not valid(row,w.now): return "changed"
	var pin: String = h.store.tracked_job
	var cache: Dictionary = h.store.region_state
	var stock: Dictionary = w.life.meals if shown.source == "meals" else w.life.pantry
	var personal: bool = shown.source != "house"
	if personal:
		stock[shown.sku] -= 1
	else:
		w.ports[str(SITE)].stock[0] -= 1
	w.record.dinner = row
	if pin == KEY: h.store.tracked_job = ""
	if h.store.save(h.rows): return ""
	if personal:
		stock[shown.sku] += 1
	else:
		w.ports[str(SITE)].stock[0] += 1
	w.record.dinner = {}
	h.store.tracked_job = pin
	h.store.region_state = cache
	return "save"
