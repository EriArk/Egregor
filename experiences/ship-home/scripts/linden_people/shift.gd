# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A view of one commuter. The exchange alone decides boarding, work and pay.
const Exchange = preload("../transit_exchange.gd")
const Court = preload("../meridian_plan.gd")
const ARCHIVE := 19
const CHANGE := 15
const PERIOD := 20.
# West of the counter, between the front of the bookcases and the public queue.
const STACKS := Court.RECORDS + Vector3(-2.90, .011, -3.30)
const DESK := Court.RECORDS + Vector3(-2.90, .011, -1.12)


static func at(w, site: int) -> Dictionary:
	var transit = w.get("transit")
	if not transit is Exchange or w.get("corridor") not in Exchange.Line.PLANS:
		return {}
	var row: Dictionary = transit.present(ARCHIVE) if site == ARCHIVE else transit.assigned(ARCHIVE)
	if row.is_empty() or row.site != site or row.leg != -1 or Exchange.role(w, ARCHIVE) != "Archivist":
		return {}
	if site == ARCHIVE and row.until > w.now and row.until <= w.now + Exchange.Service.SHIFT:
		return row
	# ready is the earliest possible connection. A full boat can leave us here.
	if site == CHANGE and row.until in [0, -1] and row.home == 1:
		return row
	return {}


static func position_at(t: float) -> Vector3:
	var outward := clampf((t - 4.5) / 3.2, 0., 1.)
	var homeward := clampf((t - 12.7) / 3.2, 0., 1.)
	return STACKS.lerp(DESK, outward - homeward)


static func facing(t: float) -> float:
	# Turn with the folder, check its spine in the light, then face the shelves.
	return PI * (1. - smoothstep(3.4, 4.5, t)) + 1.26 * smoothstep(7.7, 8.7, t) \
			+ (PI - 1.26) * smoothstep(11.6, 12.7, t)
