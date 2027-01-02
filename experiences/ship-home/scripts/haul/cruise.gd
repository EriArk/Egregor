# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared braking integral for the helm, estimates and the published tariff.
const R = preload("../egregore_regions.gd")
const END := 120.0
const BASE := 0.025
const THRUST := 0.065
const FULL := BASE + THRUST

static func seconds(span: float, power := 1.0, drift := 0.0) -> float:
	if span <= END:
		return 0.0
	var top: float = R.CRUISE_SPEED
	var output := maxf(0.01, power)
	var slow := minf(span, top * top / 28.0)
	var travel := (span - slow) / top + (sqrt(slow) - sqrt(END)) * 2.0 / sqrt(28.0)
	return travel / output + (top * output + drift) / 55.0 + 0.1

# A leg needs the helm's whole-unit departure threshold but consumes only
# burn. A dry stop must inherit at least *its own* threshold. Carry that
# constraint backwards without rounding each partial sum or buying a second
# reserve. Only a real pump can begin a new chain.
static func plan_departures(legs: Array) -> void:
	var onward := 0.0
	for i in range(legs.size() - 1, -1, -1):
		var leg: Dictionary = legs[i]
		onward = maxf(leg.need, leg.burn + onward)
		leg.minimum = ceili(onward) if i == 0 or leg.station else leg.need
		if leg.station:
			onward = 0.0


static func burn(throttle: float, saver: bool) -> float:
	return (BASE + THRUST * absf(throttle)) * (0.8 if saver else 1.0)
