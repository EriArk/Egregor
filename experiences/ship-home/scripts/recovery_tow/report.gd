# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Localized facts only. The rescue service does not own the manifest or
## settle a mission, a policy or a wallet transaction.
const L = preload("../game_language.gd")
const Bill = preload("../ship_service/bill.gd")
const Plant = Bill.Plant


static func t(source: String) -> String:
	return L.t(source, "recovery-tow")


static func place(a, id: int) -> String:
	var name: String = a.CATALOG[id].name
	var domain := "pilot-card" if name == "Threshold Isle" else "school-map"
	return L.t(L.t(name, domain), "insets-paper")


static func contact(a, id: Variant) -> bool:
	return Bill._count(id, a.CATALOG.size() - 1) and int(id) in a.Regions.BERTH_CONTACT


static func record(a, port: int, wreck: bool) -> Dictionary:
	var h = a.f.get_parent()
	var ashore: bool = h != null and not h.rover.berthed()
	var lot: Dictionary = h.computer.freight.manifest() if h else {}
	var stage: int = lot.get("stage", 0)
	var next: int = -1
	if stage in [1, 2]:
		next = h.computer.freight.destination(lot)
	elif not a.world.orbital.job.is_empty():
		next = a.world.orbital.destination()
	return {"port": port, "wreck": wreck, "parts": Bill.condition(a),
		"tank": Bill.reading(a.fuel), "rack": a.missiles, "passengers": a.world.passengers(),
		"parked": ashore, "stage": stage, "next": next}


static func read(a, raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.size() != 9 or not contact(a, raw.get("port")) \
			or not raw.get("wreck") is bool or not raw.get("parked") is bool \
			or not Bill._count(raw.get("tank"), Bill.FULL) or not Bill._count(raw.get("rack"), Bill.MAGAZINE) \
			or not Bill._count(raw.get("passengers"), 100) or not Bill._count(raw.get("stage"), 2) \
			or (raw.get("next") != -1 and not Bill._count(raw.get("next"), a.CATALOG.size()-1)) \
			or not raw.get("parts") is Array or raw.parts.size() != Plant.PARTS.size() + 2:
		return {}
	for level in raw.parts:
		if not Bill._count(level, Bill.UNDAMAGED):
			return {}
	return raw.duplicate(true)


static func current(a, row: Dictionary) -> bool:
	# A stowed Kite can regain up to 25% passively, independently of service.
	if a.missiles != row.rack or Bill.reading(a.fuel) != row.tank:
		return false
	var parts := Bill.condition(a)
	for i in parts.size():
		if i == 1 and parts[i] <= 25 * Bill.PART:
			continue
		if parts[i] != row.parts[i]:
			return false
	return true


static func service(a) -> String:
	var h = a.f.get_parent()
	var path := L.t("Ship service", "dock")
	if not a.world.devices.online("fuel-loop"):
		return t("Lower deck · Fit the fuel board")
	if h and h.computer.wallet.pending():
		return L.t("Payment pending", "passage") + " · " + path
	if h and h.store.writable and h.computer.wallet.needs_shift():
		return path + " → " + L.t("Dock shift", "ship-service")
	return path + " → " + L.t("Refuel" if a.fuel < 1.0 else "Repair", "services-paper")


static func lines(a, row: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	if row.is_empty():
		return result
	var cause := t("Hull breach") if row.wreck else t("No cruise fuel")
	result.append(cause + " · " + t("Station tow to %s") % place(a, row.port))
	var hull := roundi(row.parts[0] / float(Bill.PART))
	result.append("%s %d%% · %s" % [L.t("Hull", "helm"), hull, service(a)])
	var faults := PackedStringArray()
	for i in Plant.PARTS.size():
		var value := int(row.parts[i+2])
		if value < Bill.UNDAMAGED:
			faults.append("%s %d%%" % [L.t(Plant.TITLES[i], "devices"), floori(value / float(Bill.PART))])
	if not a.enabled[0]:
		faults.append(L.t("Power thrusters in Engineering", "landing"))
	if a.world.devices.launch_blocker() != "":
		faults.append(t("Lower deck · Fit missing boards"))
	while not faults.is_empty():
		result.append(" · ".join(faults.slice(0, 2)))
		faults = faults.slice(2)
	var stage := int(row.stage)
	var hold := t("Hold unchanged")
	if stage in [1, 2]:
		hold = L.t("Freight secured aboard." if stage == 2 else "Consignment reserved.", "port-freight")
	var people := L.t("Passengers aboard · %d", "captain-notes") % row.passengers
	result.append(people + " · " + hold)
	var kite := t("Kite in bay · %d%%") % floori(row.parts[1] / float(Bill.PART))
	result.append(kite + " · " + (t("Buggy ashore") if row.parked else t("Buggy in bay")))
	# Older saves use tow_heard as a line index. Keep the contract at its original offset.
	result.append(t("Fuel %.1f · Missiles %d") % [row.tank / float(Bill.UNIT), row.rack])
	if row.next >= 0:
		var action := t("Resume contract at %s")
		if stage in [1, 2]:
			action = L.t("Deliver to %s" if stage == 2 else "Collect at %s", "dock")
		result.append(action % place(a, row.next))
	return result
