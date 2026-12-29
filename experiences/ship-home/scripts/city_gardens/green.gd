# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A through avenue, two turns onto the running loop and a sheltered reading
## garden inside it. The surface and the worker's no-sow mask share this plan.
const District = preload("../nearshore/district.gd")
const LEVEL: float = District.LOTS["green"][1]
const LOT: Rect2 = District.LOTS["green"][0]
const HUB := Vector2(107., 39.)
const AXES := Vector2(13.6, 10.)
const HALF_TRACK := 1.76
const AVENUE_X: float = District.JUNCTIONS["parkwalk"].x
const HALF_WALK := 2.5
# Keep the lift column, lever and swept tram corridor completely open.
const STOP := Vector2(AVENUE_X, District.JUNCTIONS["trampark"].z)
const LEVER := STOP + Vector2(1.65, 0.)
const WEST := Vector2(LOT.position.x, District.ENTRIES["green"].z)
const SOUTH := Vector2(AVENUE_X, LOT.end.y)
const LANDING_RADIUS := 2.9
const TRAM := Rect2(82.4, 27.4, 9.2, 28.6)
const ENTRY := Rect2(72., 29.95, 27., 4.10)
const RETURN := Rect2(89.5, 43.95, 8.9, 3.1)
# XZ, mature height, species. The avenue, both public turns, and the
# perimeter strip are clear even at full crown spread.
const SPECIMENS := [
	[Vector2(107., 39.), 10.8, "cascade"],
	[Vector2(78.1, 26.), 5.5, "bloom"],
	[Vector2(78.1, 40.), 7.5, "fan"],
	[Vector2(76.5, 47.5), 6.9, "spire"],
	[Vector2(79.3, 49.), 8.4, "spire"],
	[Vector2(80.7, 46.9), 5.9, "spire"],
	[Vector2(94.6, 25.7), 4.8, "bloom"],
	[Vector2(95.3, 51.4), 5.6, "bloom"],
	[Vector2(100.6, 52.6), 4.4, "bloom"],
	[Vector2(117.7, 51.6), 7.2, "fan"],
	[Vector2(123.8, 49.2), 6.7, "spire"],
	[Vector2(124.9, 45.9), 5.6, "spire"],
	[Vector2(121.9, 27.6), 8.3, "fan"]]
# The outer seams double as long seats. Leave openings between their ends.
const BEDS := [[.13, 2.21], [PI + .13, PI + 2.21]]
const RIM := 6.38

static func avenue() -> Rect2:
	return Rect2(AVENUE_X - HALF_WALK, LOT.position.y, 2. * HALF_WALK, LOT.size.y)

static func track(p: Vector2, gap: float) -> bool:
	var d := (p - HUB).abs()
	var far := AXES + Vector2.ONE * (HALF_TRACK + gap)
	var near := AXES - Vector2.ONE * (HALF_TRACK + gap + .12)
	return (d / far).length_squared() <= 1. and (d / near).length_squared() >= 1.

static func bed(p: Vector2, gap: float) -> bool:
	var d := p - HUB
	if d.length() <= 1.55 + gap:
		return true
	if d.length() < 4.1 - gap or d.length() > RIM + gap:
		return false
	var a := fposmod(d.angle(), PI)
	var margin := gap / 3.7
	return a <= 2.21 + margin and a >= .13 - margin or a > PI + .13 - margin

static func clear(p: Vector2, walk: Rect2, gap: float) -> bool:
	# Paving may carry its round support landing into either entrance.
	if minf(p.distance_to(WEST), p.distance_to(SOUTH)) < LANDING_RADIUS + gap:
		return false
	if p.distance_to(STOP) < 1.35 + gap or p.distance_to(LEVER) < .46 + gap:
		return false
	if walk.grow(gap).has_point(p) or ENTRY.grow(gap).has_point(p) or RETURN.grow(gap).has_point(p):
		return false
	if track(p, gap) or bed(p, gap):
		return false
	for row: Array in SPECIMENS:
		if p.distance_squared_to(row[0]) < (.47 + gap) * (.47 + gap):
			return false
	return true
