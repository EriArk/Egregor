# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Calculate both the proposal and the real dispatch from the same untreated
## meter sample. No persistent energy, weather step or equipment timer here.
const Grid = preload("../city_power/grid.gd")
const TUNED := .96
const INVERTER := 179.9


static func feed(raw: Dictionary, modes: Dictionary, docked: bool, arrivals: int) -> Dictionary:
	if modes.is_empty() or raw.is_empty():
		return raw
	var active: bool = raw.active
	var ordinary: bool = active and not raw.cast
	var shop := 0.
	var traffic := 0.
	var civic := 0.
	# The sorter handles two samples on a stock run. A plate casting skips
	# both hoppers. The empty roller train can coast between feeds.
	match modes.get("ore_sorted"):
		"idle": shop += 0. if ordinary else 3.
		"feed": shop += 7. if ordinary else 0.
	match modes.get("shaft_secured"):
		"travel": shop += 10. if ordinary else 0.
		"hoist": shop += 16. if raw.cast else 0.
	match modes.get("plant_restarted"):
		"jacket": shop += 0. if active else 5.
		"return": shop += 12. if active else 0.
	# Drive losses belong to the actual 19 kW shore load or the moving
	# 12 kW pallet motors. A parked carrier contributes no braking power.
	match modes.get("dock_drive"):
		"berth": shop += 6. if docked else 0.
		"air": traffic += 3. * maxi(0, arrivals)
	match modes.get("load_repair"):
		"yard": shop += 8. if active else 2.
		"rail": traffic += 2. + minf(10., maxf(0., raw.mobility_kw - 24. - 12. * arrivals) / 9.5)
	# Recover heat for wash water, or use the clean side of the exchanger
	# for jacket cooling. Rate against the incoming flow, no feedback loop.
	match modes.get("plant_commissioned"):
		"bath": civic += minf(9., raw.water_kw * .15)
		"coolant": shop += minf(17., raw.water_kw * .35) if active else 0.

	var charge: float = raw.charge_kw
	var draw: float = raw.draw_kw
	# Same DC energy difference and protected level, lower conversion losses.
	match modes.get("grid_restored"):
		"charge": charge *= Grid.EFF / TUNED
		"draw": draw = minf(INVERTER, draw * TUNED / Grid.EFF)

	var gain: float = shop + traffic + civic + (raw.charge_kw - charge) + (draw - raw.draw_kw)
	if gain <= 0.:
		return raw
	var bus := raw.duplicate()
	bus.industry_kw -= shop
	bus.mobility_kw -= traffic
	bus.community_kw -= civic
	bus.charge_kw = charge
	bus.draw_kw = draw
	# Displace standby first, then run the existing pump up to its rating.
	# Any remaining surplus still goes to the town's thermal store.
	var saved := minf(raw.reserve_kw, gain)
	var extra := minf(Grid.WATER_PLANT - raw.water_kw, gain - saved)
	bus.reserve_kw -= saved
	bus.reserve = bus.reserve_kw > .001
	bus.water_kw += extra
	bus.recovered_kw += gain - saved - extra
	bus.supply_kw += draw - raw.draw_kw - saved
	bus.load_kw += extra - shop - traffic - civic + charge - raw.charge_kw
	return bus


static func saved(raw: Dictionary, bus: Dictionary) -> float:
	return raw.reserve_kw - bus.reserve_kw + bus.water_kw - raw.water_kw \
			+ bus.recovered_kw - raw.recovered_kw
