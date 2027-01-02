# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The office buys a single chart, never individual cells. Version zero
## denotes the original flat fee, including charts still in the logbook.
const R = preload("../egregore_regions.gd")
const L = preload("../game_language.gd")
const LEGACY := 30
const V1 := 1
const VERSION := 2
const Haul = preload("../haul/tariff.gd")
const SIDE := 5
const REQUIRED := 20
const CELL_RADIUS := 0.17
const SURVEY_SPEED := 22.0 # ordinary thrust, no cruise burn during passes
const LEGACY_MAX := 1800
const FIELDS := ["v", "site", "target", "currency", "fee", "held", "paid"]

static func t(source: String) -> String:
	return L.t(source, "survey-pay")

static func distance(id: int, site: int) -> float:
	var center: Vector3 = R.CONTACTS[id].p + R.ISLAND_OFFSET
	return 2.0 * center.distance_to(R.CONTACTS[site].p)

static func cell_size(id: int) -> float:
	return float(R.ISLANDS[id][0]) * CELL_RADIUS


static func estimate(id: int, site: int) -> Dictionary:
	# Same raster as the flight instruments. Include the short entry and
	# exit margin at each pass and a semicircle to reach the next row.
	var lanes := ceili(float(REQUIRED) / SIDE)
	var track := (lanes * (SIDE + 0.3) + (lanes - 1) * PI * 0.5) * cell_size(id)
	var flight := 2.0 * Haul.CruiseLaw.seconds(distance(id, site) / 2.0)
	var burn := flight * Haul.CruiseLaw.FULL
	var risk := 2 * Haul.danger(R.CONTACTS[site].sector)
	var result := Haul.Work.commission(ceili(flight), 2 * Haul.BERTH_SECONDS,
			ceili(track / SURVEY_SPEED), 1, 0, Haul.Bill.fuel_price(0., burn), risk)
	result.burn = burn
	result.track = track
	return result


static func price(id: int, site: int, edition := VERSION) -> int:
	if edition == 0: return LEGACY
	if edition == V1:
		return mini(LEGACY_MAX, 600 + 50 * ceili(distance(id, site) / 3000.0))
	return estimate(id, site).fee

static func terms(id: int, site: int, legacy := false, paid := false) -> Dictionary:
	return {"v": 0 if legacy else VERSION, "site": site, "target": id, "currency": "cr",
		"fee": LEGACY if legacy else price(id, site), "held": 0, "paid": paid}

static func valid(row: Variant, id: int, site: int, active: bool, filed: bool) -> bool:
	if not row is Dictionary or row.size() != FIELDS.size() or not row.has_all(FIELDS):
		return false
	for field in ["v", "target", "site", "fee", "held"]:
		var n: Variant = row[field]
		if not (n is int or n is float) or not is_finite(n) or n < 0 or n > 2147483647 or int(n) != n:
			return false
	if int(row.v) not in [0, V1, VERSION] or not row.currency is String or row.currency != "cr" or row.target != id or row.site != site:
		return false
	var fee := price(id, site, int(row.v))
	if row.fee != fee or int(row.held) not in [0, fee] or not row.paid is bool or row.paid != filed:
		return false
	if filed:
		return row.held == 0
	# A deferred chart can have a released hold. An original active chart
	# may predate escrow and is still payable for its original 30 credits.
	return not active or row.held == fee or row.v == 0
