# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A gate can help an exporting district cover the carriage of its next
## production inputs. This is a transfer of existing regional takings inside
## the sale, never a bonus to a hauler or a charge against the buyer's quote.


static func _carriage(w, site: int, kind: int) -> int:
	# Price one replacement on the least expensive domestic producer route.
	# Don't pay more for an empty shelf, a detour or an expensive carrier.
	var best := 0
	for origin: int in w.PORTS:
		if origin == site or w.PORTS[origin][0] != kind: continue
		if w.R.CONTACTS[origin].sector != w.R.CONTACTS[site].sector: continue
		var rate: int = w.freight_quote(1, w.distance_between(origin, site))
		if best == 0 or rate < best: best = rate
	return best


static func on_sale(w, job: Dictionary) -> int:
	var site: int = job.source
	var info: Dictionary = w.districts.get(site, {})
	if info.is_empty() or job.good != info.output or not w.port_service(site).is_empty():
		return 0
	var seller: Dictionary = w.ports[str(site)]
	var short: int = w.CONTINUITY_FLOAT - seller.credits
	if short <= 0: return 0
	var gate: int = w.fuel_platform(site)
	# A gate buying directly has already considered supplier_premium.
	if gate == job.dest or gate == site or w.fuel_platform(job.dest) != gate: return 0
	var excess: int = w.new_work_budget(gate) - w.STATION_FLOAT
	if excess <= 0: return 0
	var freight := _carriage(w, site, info.need)
	if freight == 0: return 0
	# Scale by actual sales and the district's normal yield. Goods value
	# includes the scarcity and continuity premiums already paid by the buyer.
	var inputs: int = job.units * w.League.shift_cost(info)
	@warning_ignore("integer_division")
	var landed: int = inputs * (w.GOODS_BASE_PRICE[info.need] + freight) / info.units
	@warning_ignore("integer_division")
	var ceiling: int = inputs * freight / info.units
	var share := mini(mini(excess, short), mini(ceiling, landed - int(job.goods_value)))
	if share <= 0: return 0
	w.ports[str(gate)].credits -= share
	seller.credits += share
	return share
