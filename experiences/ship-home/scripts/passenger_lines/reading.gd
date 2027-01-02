# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single local counter can keep its published group while it is being
## read. Its deposit is already in fare_offers. No second money store.
const KEY := &"passenger_counter"


static func watch(pc, w, run: Dictionary) -> void:
	var hold: Dictionary = w.fare_offers.get(str(int(run.origin)), {})
	if not hold.has("window") or hold.window != run.slot:
		return
	var h = pc.ship
	w.set_meta(KEY, {"desk": weakref(pc), "id": run.id, "origin": run.origin, "hold": hold,
			"owner": h.profile, "pilot": h.store.pilot.get_instance_id() if h.store.pilot else 0})


static func active(w, origin: int) -> bool:
	if not w.has_meta(KEY):
		return false
	var view: Dictionary = w.get_meta(KEY)
	if origin != view.origin or not is_same(w.fare_offers.get(str(origin)), view.hold):
		return false
	var pc = view.desk.get_ref()
	if not pc or not pc.visible or pc.page != pc.LOUNGE or pc.visiting() or pc.local_port() != origin:
		return false
	var h = pc.ship
	if h.flight.avionics.world != w or h.profile != view.owner or h.store.owner != view.owner \
			or not h.store.writable or h.flight.remote_helm or h.crew.bridge.guest \
			or (h.store.pilot.get_instance_id() if h.store.pilot else 0) != view.pilot:
		return false
	# refresh() rebuilds the same list from an empty array.
	return pc.items.is_empty() or (pc.index >= 0 and pc.index < pc.items.size() \
			and pc.items[pc.index].get("trip", {}).get("id") == view.id)


static func competing(w, origin: int, destination: int) -> bool:
	if not w.has_meta(KEY):
		return false
	var view: Dictionary = w.get_meta(KEY)
	return view.origin != origin and view.hold.dest == destination and active(w, view.origin)


static func refund(w, key: String) -> void:
	var hold: Dictionary = w.fare_offers.get(key, {})
	if hold.is_empty() or hold.has("slot"):
		return
	w.ports[str(int(hold.dest))].credits += int(hold.fare)
	w.fare_offers.erase(key)


# A closed page, a restored world and a departure since taken by the pilot
# must not be mistaken for the original, still unread group.
static func expire(w) -> void:
	if w.has_meta(KEY):
		var view: Dictionary = w.get_meta(KEY)
		if not active(w, view.origin):
			w.remove_meta(KEY)
			var key := str(int(view.origin))
			if is_same(w.fare_offers.get(key), view.hold):
				refund(w, key)
	var current := floori(float(w.now) / w.Service.SHIFT)
	for key: String in w.fare_offers.keys():
		var hold: Dictionary = w.fare_offers[key]
		if hold.has("window") and hold.window < current and not active(w, int(key)):
			refund(w, key)
