# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A loose crate on a one-metre arc, already within reach, with clear sight.
## The nearshore stand never creates inventory, spends a right or mutates
## the career. The two readings use the same kit, angle and loose-cargo rule.
const Visit = preload("visit.gd")
const Traits = Visit.Traits
const SAMPLE := {"sku": "training_crate"}
const STEP := 5 # Tenths of a degree.
var before := 0
var now := 0
var readings := []
var angle := 0
var measured := false


static func available(visit: Visit) -> bool:
	return visit.mode in ["clinic", "capsules"] and visit.stabilized


func _init(visit: Visit) -> void:
	now = visit.applied
	# A multi-rank appointment is one comparison. A title or a reserved
	# procedure cannot advance the baseline to a body never worn.
	for record: Dictionary in visit.receipts:
		if record.kind == "general" and record.rank < now:
			before = maxi(before, record.rank)
	var old: float = visit.forecast({"kind": "general", "target": before}).carry
	var live: float = Traits.alignment(visit.pilot.career, SAMPLE, Traits.GRIP, visit.equipment)
	readings = [_reading(before, old, Traits.loaded_grip(old)), _reading(now, visit.body.carry, live)]
	# Put the handle between the two limits on first entry. At the first
	# visit use the same mark as the F → E exercise, without applying E.
	var edge: float = readings[1].degrees
	if now == 0:
		var second: float = visit.forecast({"kind": "general", "target": 1}).carry
		edge = _limit(Traits.loaded_grip(second))
	angle = roundi((readings[0].degrees + edge) * 5.0)


static func _limit(cutoff: float) -> float:
	return rad_to_deg(acos(clampf(cutoff, 0.0, 1.0)))


static func _reading(rank: int, carry: float, cutoff: float) -> Dictionary:
	return {"rank": rank, "carry": carry, "cutoff": cutoff, "degrees": _limit(cutoff)}


func adjust(direction: int) -> void:
	var next := clampi(angle + STEP * signi(direction), 0, 900)
	if next != angle:
		angle = next
		measured = false


func direction() -> Vector2:
	return Vector2.UP.rotated(deg_to_rad(angle * 0.1))


func caught(index: int) -> bool:
	return measured and Vector2.UP.dot(direction()) >= readings[index].cutoff
