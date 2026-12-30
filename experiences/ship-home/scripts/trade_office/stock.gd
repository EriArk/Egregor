# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local depot readouts. A loaded canister has already left the supplier.
const Harbour = preload("../broadcast/harbour.gd")


static func t(key: String) -> String:
	return Harbour.L.t(key, "depot-stock")


static func allocation(w, site: int) -> String:
	var free: int = w.pump_stock(site)
	return Harbour.t("Free · %d / Set aside · %d") % [free, w.ports[str(site)].fuel - free]


static func radio(w, site: int) -> String:
	return t("Bulk fuel · %d cr/unit") % w.ports[str(site)].pump_price + " · " + allocation(w, site)


static func report(w, sector: int, site: int) -> Dictionary:
	var source: int = w.R.GATE_CONTACT[sector]
	var depot := site
	if site < 0 or site == source:
		# Keep the existing map target, the lowest tank in this region.
		depot = -1
		for id: int in w.PORTS:
			if id == source or w.R.CONTACTS[id].sector != sector:
				continue
			if depot < 0 or w.ports[str(id)].fuel < w.ports[str(depot)].fuel:
				depot = id
	var lines := PackedStringArray(["%s · %d/%d · %s" % [Harbour.place(w.R.CONTACTS[source].name),
			w.ports[str(source)].fuel, w.DEPOT_CAPACITY, allocation(w, source)]])
	var state := t("Supplied")
	if depot >= 0:
		var port: Dictionary = w.ports[str(depot)]
		lines.append(t("%s · %d/%d fuel · %d cr/unit") % [Harbour.place(w.R.CONTACTS[depot].name),
				w.pump_stock(depot), w.DEPOT_CAPACITY, port.pump_price])
		var job: Dictionary = w.jobs.get(str(depot), {})
		var phase: String = job.phase if job.get("good") == w.Board.FUEL else ""
		var board: int = job.units if phase in ["open", "claimed", "aboard"] else 0
		# incoming() counts only undelivered stops, even on a split run.
		var office: int = w.trade_office.incoming(depot, w.Board.FUEL)
		var count := board + office
		if count > 0:
			var aboard := board if phase == "aboard" else 0
			if w.trade_office.aboard():
				aboard += office
			state = Harbour.L.t("Carrier wanted", "broadcast") if phase == "open" else Harbour.L.t(
					"In transit" if aboard == count else "Awaiting pickup", "payday")
			var units: int = count * w.Board.CANISTER
			if aboard > 0 and aboard < count:
				lines.append(t("%d fuel incoming · %d aboard") % [units, aboard * w.Board.CANISTER])
			elif phase == "open" and office > 0:
				lines.append(t("%d fuel incoming · %d assigned") % [units, office * w.Board.CANISTER])
			else:
				lines.append(t("%d canister · %d fuel incoming" if count == 1 else
						"%d canisters · %d fuel incoming") % [count, units])
		elif port.fuel <= w.REORDER_FUEL:
			state = t("Awaiting supply")
			lines.append(t("Orders need spare fuel, funds and a delivery slot."))
	return {"name": t("Wholesale fuel"), "measure": state, "body": "\n".join(lines),
			"id": "fuel-supply", "fuel_target": depot if site == source and depot >= 0 else source}
