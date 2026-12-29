# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal effects at the point of use. Never keep a Career across a Profile
## transaction: publish, rollback, remote reconciliation and load can replace it.
const Career = preload("../registry/career.gd")
const Profile = preload("../nearshore/profile.gd")
const BASE_MANA := 40.0 # ShipWalker._ready. Shield and armor belong to the suit.
const GRIP := 0.18 # Minimum forward component for a loose EVA hold.


static func _profile(ship: Object) -> Profile:
	if not is_instance_valid(ship):
		return null
	var store: Object = ship.get("store") as Object
	if not is_instance_valid(store) or not store.get("writable"):
		return null
	var pilot := store.get("pilot") as Profile
	if not pilot or not pilot.career or pilot.actor.is_empty() or pilot.actor != pilot.career.owner:
		return null
	# The SDK profile key need not be the canonical UUID of the actor.
	if pilot.profile != store.get("owner") or pilot.profile != ship.get("profile"):
		return null
	return pilot


## Only in Home._load_profile just after successful load_home/open. The save
## owner will bind the world after the suit, so active() is still false here.
static func loaded(ship: Object) -> Career:
	var pilot := _profile(ship)
	if not pilot or pilot.world != null:
		return null
	return pilot.career if Profile.identity(ship.get("avatar_client"), pilot.profile) == pilot.actor else null


## Day.owns also gates *writes* during crew visits. Keep only the local
## character's perception and handling, never a remote or unbound profile.
static func current(ship: Object) -> Career:
	var pilot := _profile(ship)
	if not pilot:
		return null
	if pilot.active():
		return pilot.career
	if not pilot.world or not pilot.authorized.is_valid() or not pilot.commit.is_valid():
		return null
	var day: Object = ship.get("day") as Object
	var flight: Object = ship.get("flight") as Object
	if not is_instance_valid(day) or day.get("pilot") != pilot or not is_instance_valid(flight):
		return null
	var crew: Object = ship.get("crew") as Object
	var bridge: Object = null
	if is_instance_valid(crew):
		bridge = crew.get("bridge") as Object
	if not flight.get("remote_helm") and not (is_instance_valid(bridge) and bridge.get("guest")):
		return null
	var avionics: Object = flight.get("avionics") as Object
	if not is_instance_valid(avionics) or avionics.get("world") != pilot.world:
		return null
	if Profile.identity(ship.get("avatar_client"), pilot.profile) != pilot.actor:
		return null
	return pilot.career


## Only the local operator's hand belongs in the manual control path. A
## captain simulating a borrowed helm does not steer on the visitor's behalf.
static func helm(flight: Node) -> Career:
	if not is_instance_valid(flight) or flight.get("remote_helm"):
		return null
	var ship := flight.get_parent()
	var pilot := _profile(ship)
	if not pilot or not pilot.active() or ship.get("flight") != flight:
		return null
	var walker: Object = ship.get("walker") as Object
	return pilot.career if is_instance_valid(walker) and walker.get("seated") else null


static func value(book: Career, id: String, effect: String, base: float) -> float:
	return book.adjust(id, effect, base) if book else base


## E.g. the smallest visible *signal* decreases, so its detection distance
## grows. Pass a radius before squaring, or a duration before taking its rate.
static func inverse(book: Career, id: String, effect: String, base: float) -> float:
	return base / book.modifier(id, effect) if book else base


static func ground(book: Career) -> Dictionary:
	var factors := {}
	for key: String in Career.Catalog.FACTORS.ground:
		factors[key] = value(book, "ground", key, 1.0)
	return factors


## Equipment is an additive contribution from the CURRENT item definitions.
## Never pass the worn actor's resulting maxima or the previous result here.
static func body(book: Career, equipment: Dictionary = {}) -> Dictionary:
	var caps := book.power() if book else Career.Catalog.body(0)
	caps.max_mana = value(book, "magic", "reserve", BASE_MANA)
	for key: String in caps:
		var extra: Variant = equipment.get(key)
		if (extra is float or extra is int) and is_finite(float(extra)):
			var total := float(caps[key]) + float(extra)
			if is_finite(total):
				caps[key] = maxf(0.0 if key in ["max_energy", "max_mana"] else 1.0, total)
	return caps


## The sole mutating bridge. configure() refills every pool, including shield.
## Raising capacity must not undo wounds, spent energy, mana cost or defeat.
static func sync(vitals: Object, book: Career, equipment: Dictionary = {}) -> bool:
	if not is_instance_valid(vitals):
		return false
	var caps := body(book, equipment)
	var changed := false
	for key: String in ["health", "energy", "mana"]:
		var limit := "max_" + key
		var maximum: float = caps[limit]
		var amount: float = vitals.get(key)
		var remaining := clampf(amount, 0.0, maximum) if is_finite(amount) else 0.0
		if vitals.get(limit) != maximum or remaining != amount:
			vitals.set(limit, maximum)
			vitals.set(key, remaining)
			changed = true
	if changed:
		vitals.emit_signal("changed")
	return changed


## Load and balance affect handling, not payload, armor, speed or jump arcs.
static func loaded_grip(carry: float, base: float = GRIP) -> float:
	return base * (float(Career.Catalog.BODY.carry[0]) / maxf(1.0, carry))


static func strain(book: Career, base: float, equipment: Dictionary = {}) -> float:
	if equipment.is_empty() and (not book or book.applied == 0):
		return base
	return loaded_grip(body(book, equipment).carry, base)


static func stagger(book: Career, base: float, equipment: Dictionary = {}) -> float:
	if equipment.is_empty() and (not book or book.applied == 0):
		return base
	return base * (float(Career.Catalog.BODY.poise[0]) / float(body(book, equipment).poise))


## Suppress fine hand error, retaining direction, a real zero and full throw.
## Helm intent remains the player's. The flight model and autopilot are intact.
static func steer(book: Career, stick: Vector2, approach: bool, tracking: bool) -> Vector2:
	if not book or stick == Vector2.ZERO or stick.length_squared() >= 1.0:
		return stick
	var gain := 1.0
	if tracking:
		gain = book.modifier("space", "track_error")
	elif approach:
		gain = book.modifier("pilot", "approach_sway")
	return stick if gain == 1.0 else stick * lerpf(gain, 1.0, stick.length())


## Keep the hit and its debounce timer independent of the perceived afterimage.
static func afterimage(book: Career, remaining: float, duration: float) -> float:
	if duration <= 0.0:
		return 0.0
	if not book or not book.has("space", "flash_time"):
		return remaining / duration
	var span := book.adjust("space", "flash_time", duration)
	return clampf(1.0 - (duration - remaining) / span, 0.0, 1.0)


## The same recognition threshold works for a measured cycle on a stand and
## a drive diagnostic. No invented faults, repairs or heat readings.
static func irregular(book: Career, measured: float, nominal: float, tolerance: float) -> bool:
	if not is_finite(measured) or not is_finite(nominal) or not is_finite(tolerance) or tolerance <= 0.0:
		return false
	return absf(measured - nominal) >= value(book, "engineering", "rhythm", tolerance)


## Machinery reports the faster drive as plant.rpm. Split its shared sound
## only for an operator who recognises a real difference after spin-up.
## The console and the two spatial sources read the same measured signature.
static func slower_rotor(book: Career, measured: float, fastest: float, field_limit: float) -> bool:
	if not book or not book.has("engineering", "rhythm") or measured < 0.0 or measured >= fastest:
		return false
	return irregular(book, measured, fastest, fastest * (1.0 - field_limit / 100.0))


## Internal sockets ask for fine handling. Holding the exterior beam while
## moving is a different operation. The two improvements never multiply.
static func repair_hold(book: Career, seconds: float, inside: bool, speed: float) -> float:
	if inside:
		return value(book, "engineering", "grip_error", seconds)
	if speed > 0.0:
		return value(book, "engineering", "vibration_error", seconds)
	return seconds


## Correct a deviation before scoring it. Do not round-trip through the
## centre before the procedure, even at floating point boundary values.
static func correct(book: Career, id: String, effect: String, reading: float, centre: float) -> float:
	if not book or not book.has(id, effect):
		return reading
	return centre + book.adjust(id, effect, reading - centre)


## A live EVA pickup and a rescue pod have different handling requirements.
## Never extend reach, bypass ray tests, unlock a job or change a stock limit.
static func alignment(book: Career, entry: Dictionary, base: float = GRIP, equipment: Dictionary = {}) -> float:
	if not book:
		return base
	if entry.has("sku"):
		return strain(book, base, equipment)
	if entry.get("family") == "rescue":
		return inverse(book, "rescue", "hold_strength", base)
	return base


## A steadier stop while lining up on loose goods, or a casualty in vacuum.
## Preserve thrust, neutral controls and the absolute EVA speed limits.
static func brake(book: Career, entry: Dictionary, base: float) -> float:
	if entry.has("sku"):
		return inverse(book, "logistics", "cargo_sway", base)
	if entry.get("family") in ["rescue", "override"]:
		return value(book, "rescue", "exposure_time", base)
	return base


## Give a brief direction cue before committing the manual crane setting.
## One notch is the minimum actionable error. Never move the wheel for them.
static func misaligned(book: Career, detent: int, marker: int, lowering: bool) -> bool:
	if not book or detent == marker:
		return false
	var threshold := inverse(book, "logistics", "ramp_balance", 1.0) if lowering \
		else value(book, "logistics", "tie_threshold", 1.0)
	return threshold < 1.0 and absf(detent - marker) >= threshold


## A departure from a known bend is easier to spot. Geometry is still the
## measured geometry, including elevation, obstacles and false starts.
static func trail_range(book: Career, goal: String, base: float) -> float:
	return inverse(book, "chart", "bearing_time", base) if goal == "ship" else base


## Magnify only the symbol for a marginal but still accepted support.
## Never infer a new landing verdict from the threshold of a visual cue.
static func shoe_scale(book: Career, normal_y: float, drop: float, min_y: float, stroke: float) -> float:
	if not book:
		return 1.0
	var factor := 1.0
	if 1.0 - normal_y >= value(book, "settlement", "support_threshold", 1.0 - min_y):
		factor = inverse(book, "settlement", "support_threshold", 1.0)
	if drop >= value(book, "settlement", "sink_threshold", stroke):
		factor = maxf(factor, inverse(book, "settlement", "sink_threshold", 1.0))
	return factor


## Only the personal view changes. Keep the actual daylight, weather and
## lighting of the simulation intact. Normal daylight needs no correction.
static func ambient(book: Career, fill: float, daylight: float) -> float:
	if not book or not book.has("research", "dim_contrast"):
		return fill
	return lerpf(book.adjust("research", "dim_contrast", fill), fill, clampf(daylight, 0.0, 1.0))


static func haze(book: Career, density: float, marsh: bool, thermal: bool) -> float:
	if not book:
		return density
	if thermal:
		return inverse(book, "settlement", "thermal_time", density)
	if marsh:
		return value(book, "biology", "toxin_load", density)
	return density


## At least one batch is covered. Warn early when the line is close to
## missing the next one. Existing red "insufficient" colors have priority.
static func stock_warning(book: Career, stock: int, required: int) -> bool:
	if not book or not book.has("management", "lag_threshold") or required <= 0 or stock < required:
		return false
	return stock - required < value(book, "management", "lag_threshold", required)
