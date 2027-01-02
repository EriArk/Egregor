# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Station EVA commissions. The orbital/v1 seed still identifies the incident.
## Increase REVISION for any future change to these terms, not to the seed.
const Haul = preload("../haul/tariff.gd")
const G = preload("../drift_generator.gd")
const V2 := 2
const REVISION := 3
# Frozen v2 contracts only. Never apply a new quote on handover or load.
const V2_WORK := {
	"rescue": [4400, 45, 6],
	"recorder": [85, 24, 3],
	"power": [160, 32, 5],
	"assay": [125, 28, 4]
}


# Only these editions have a split station / transport fund receipt.
static func has_escrow(revision: Variant) -> bool:
	return Haul.Fund.whole(revision, V2, REVISION)


# Walk the generated room tree via the common corridor. In particular a
# change of deck must go through a shaft, never straight across the hull.
static func _walk(route: Dictionary, start: Vector3i, goal: Vector3i) -> float:
	var path := {start:0.0}
	var length := 0.0
	while start != Vector3i.ZERO:
		var parent: Vector3i = route[start]
		length += (Vector3(start - parent) * G.STEP).length()
		start = parent
		path[start] = length
	length = 0.0
	while not path.has(goal):
		var parent: Vector3i = route[goal]
		length += (Vector3(goal - parent) * G.STEP).length()
		goal = parent
	return length + float(path[goal])


static func outside(order: Dictionary) -> float:
	var metres := 0.0
	if order.family == "assay":
		var last := Vector3.ZERO
		for mark: Dictionary in order.steps:
			metres += last.distance_to(mark.point)
			last = mark.point
		return metres + last.length()
	var route: Dictionary = Haul.R.CONTACTS[order.target].plan.route
	var cell := Vector3i.ZERO
	metres = 2.0 * G.ENTRY.length()
	for mark: Dictionary in order.steps:
		metres += _walk(route, cell, mark.cell)
		cell = mark.cell
		var centre := G.ENTRY + Vector3(cell) * G.STEP
		metres += 2.0 * centre.distance_to(mark.point)
	return metres + _walk(route, cell, Vector3i.ZERO)


# Seconds at the equipment or per survivor, excluding the actual walk.
const ON_SITE := {"rescue":45, "recorder":24, "power":32, "assay":28}


static func estimate(order: Dictionary, study := false) -> Dictionary:
	var flight := 2.0 * Haul.CruiseLaw.seconds(order.distance)
	var burn := flight * Haul.CruiseLaw.FULL
	var risk := 2 * Haul.danger(Haul.R.CONTACTS[order.port].sector)
	var rescue: bool = order.family == "rescue"
	var actions: int = order.seats if rescue else order.steps.size()
	var field := Haul.Work.AIRLOCK_SECONDS + ceili(outside(order) / Haul.Work.EVA_SPEED)
	field += int(ON_SITE[order.family]) * actions
	# A radio distress call requires opening a hatch or restoring life
	# support before the final evacuation. Count the latter per seat.
	if rescue:
		field += ON_SITE.power * (order.steps.size() - 1)
	# Data recovery requires one specialty. Engineering and mineral work
	# also involve a tool. Ordered signal investigations include analysis.
	var specialties := 2 if order.family in ["power","assay"] else 1
	if study: specialties += 1
	var result := Haul.Work.commission(ceili(flight), 2 * Haul.BERTH_SECONDS,
			field, specialties, field, Haul.Bill.fuel_price(0.,burn), risk, rescue)
	result.burn = burn
	return result


static func price(order: Dictionary, revision := REVISION) -> int:
	if revision == REVISION: return estimate(order).fee
	return _v2_price(order)


static func _v2_price(order: Dictionary) -> int:
	var flight := 2.0 * Haul.CruiseLaw.seconds(order.distance)
	var fuel := Haul.Bill.fuel_price(0.0, flight * Haul.CruiseLaw.FULL)
	var risk := 2 * Haul.danger(Haul.R.CONTACTS[order.port].sector)
	# Budget the marked route, not the player's actual detours. Nominal EVA
	# speed is 6 m/s. Include both airlock cycles, approach and return.
	var leg := Vector3.ZERO
	var metres := 0.0
	for mark: Dictionary in order.steps:
		metres += leg.distance_to(mark.point)
		leg = mark.point
	metres += leg.length()
	var spec: Array = V2_WORK[order.family]
	var outside: int = 40 + ceili(metres / 6.0) + int(spec[1]) * order.steps.size()
	var seconds: int = ceili(flight) + 2 * Haul.BERTH_SECONDS + outside
	var time_pay := ceili(seconds * 1.5 * int(spec[2]))
	var gear := int(spec[0]) + 550 * int(order.seats)
	return 25 * ceili((time_pay + gear + risk + fuel) / 25.0)
