# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the optional sixth rack owns these eight records. A hit must trace
## back to one counted launch. No progression, simulated hits or rewards.
const Duty = preload("../registry/duty.gd")
const Catalog = preload("../armory/catalog.gd")
const Contact = preload("../practice_art/contact.gd")
const L = preload("../game_language.gd")
const KEY := "experimental_gear"
const RACK := ["experimental", "experimental", "ion", "ion", "plasma", "plasma", "rail", "rail"]
const SHORT := {"experimental": "Echo", "ion": "Ion", "plasma": "Plasma", "rail": "Rail"}
const PARTS := ["balance", "sink"]
const COUNT := 3
var _samples := {}


static func t(source: String) -> String:
	return L.t(source, "gear-duty")


static func available(world, gear) -> bool:
	if not Duty.allows(world, KEY):
		return false
	var pilot = world.captain_duty.get_ref()
	return pilot != null and pilot.get("gear") == gear and pilot.actor == gear.snapshot().get("owner")


static func at_mark(feet: Vector3) -> bool:
	return Contact.at_line(feet) and absf(feet.z - Contact.Plan.POINTS.line_mid.z) <= 1.13


static func side(index: int) -> String:
	return "A" if index % 2 == 0 else "B"


static func fittings() -> Dictionary:
	var fitted := {}
	for i in range(1, RACK.size(), 2):
		fitted[i] = PARTS
	return fitted


func _init(slots: Array) -> void:
	for i in RACK.size():
		_samples[slots[i]] = {"sku": RACK[i], "side": side(i), "other": slots[i ^ 1],
			"rounds": {}, "hits": 0, "peak": 0.0, "last": 0, "wait_until": 0}


func fired(e: Dictionary) -> void:
	var row: Dictionary = _samples.get(e.get("id"), {})
	if row.is_empty() or e.get("zone") != "range" or e.get("kind") != "shot" \
			or e.get("pellet") != 0 or e.get("sku") != row.sku or not e.get("swing") is int \
			or e.swing <= row.last or not (e.get("heat") is float or e.get("heat") is int) \
			or not is_finite(e.heat) or e.heat < 0.0 or e.heat > 100.0:
		return
	var model := Catalog.profile(row.sku)
	if e.get("effect") != model.primary:
		return
	row.last = e.swing
	if row.rounds.size() == COUNT:
		var other: Dictionary = _samples[row.other]
		if other.rounds.size() < COUNT:
			return
		# The next series consumes real rounds too. Never refill or cool
		# either weapon on a restart, and reject late hits from the last one.
		for sample: Dictionary in [row, other]:
			sample.rounds.clear()
			sample.hits = 0
			sample.peak = 0.0
			sample.wait_until = 0
	row.rounds[e.swing] = false
	row.peak = maxf(row.peak, e.heat)
	if model.speed > 0.0:
		# Only delay the switch hint. A timer never awards a hit.
		row.wait_until = Time.get_ticks_msec() + ceili(1000.0 * model.reach / model.speed)


func landed(e: Dictionary, target: String) -> void:
	var row: Dictionary = _samples.get(e.id, {})
	if target != "plate_mid" or row.is_empty() or e.sku != row.sku or row.rounds.get(e.swing, true):
		return
	row.rounds[e.swing] = true
	row.hits += 1
	if e.swing == row.last:
		row.wait_until = 0


func hint(item: Dictionary, previous: String) -> Array:
	var row: Dictionary = _samples.get(item.id, {})
	if row.is_empty():
		return []
	var other: Dictionary = _samples[row.other]
	if row.rounds.size() < COUNT:
		return ["fire", t("%s · 18 m · Primary fire %d/3") % [row.side, row.rounds.size()]]
	if Time.get_ticks_msec() < row.wait_until:
		return ["", t("Let the shot land")]
	if other.rounds.size() < COUNT:
		var key := "Switch to %s" if previous == row.other else "Hold · Select %s"
		return ["swap", "%s %d/3 · " % [row.side, row.hits] + t(key) % other.side]
	var a := row if row.side == "A" else other
	var b := other if row.side == "A" else row
	var scores := "A %d/3 %d%%  ·  B %d/3 %d%%" % [a.hits, ceili(a.peak), b.hits, ceili(b.peak)]
	return ["fire", t("Hits · Peak heat") + "\n" + scores]
