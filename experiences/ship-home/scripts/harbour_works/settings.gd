# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One compact set of machine settings in this captain's regional economy.
## The eight responsibility keys are never used as proof of practice.
const Rules = preload("../keel_book/rules.gd")
const Duty = preload("../registry/duty.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const Circuit = preload("circuit.gd")
const MODES := {
	"ore_sorted": ["idle", "feed"],
	"order_milled": ["stock", "plate"],
	"shaft_secured": ["travel", "hoist"],
	"plant_restarted": ["jacket", "return"],
	"dock_drive": ["berth", "air"],
	"load_repair": ["yard", "rail"],
	"plant_commissioned": ["bath", "coolant"],
	"grid_restored": ["charge", "draw"]
}
const DIE := "order_milled"
const SHORT := 30
var _owner := ""
var _modes := {}
var _writing := false
var revision := 0
var session := 0


static func track(job: String) -> String:
	return "industry" if Rules.Catalog.WORK.industry.has(job) else "engineering"


static func allowed(book, job: String) -> bool:
	return MODES.has(job) and book != null and book.can_lead(track(job), job)


static func valid(region: Dictionary) -> bool:
	if not region.has("harbour_works"):
		return true
	var state: Variant = region.harbour_works
	if not Rules.exact(state, ["owner", "modes"]) or not state.owner is String \
			or state.owner.is_empty() or Rules.uuid(state.owner) != state.owner \
			or not state.modes is Dictionary or state.modes.is_empty() or state.modes.size() > MODES.size():
		return false
	var dock: Variant = region.get("keel_book")
	if not dock is Dictionary or not dock.get("pilot") is Dictionary \
			or dock.pilot.get("id") != state.owner or not dock.pilot.get("work") is Array \
			or dock.pilot.work.size() != Rules.ACTIONS.size():
		return false
	for job: Variant in state.modes:
		if not job is String or not MODES.has(job) or not state.modes[job] is String or state.modes[job] not in MODES[job]:
			return false
	return true


func restore(region: Dictionary) -> void:
	# Called after regional validation. A rollback on the same world object
	# also invalidates any unsaved readings taken on its previous timeline.
	var state: Dictionary = region.get("harbour_works", {})
	_modes = state.get("modes", {}).duplicate()
	_owner = state.get("owner", "")
	revision += 1
	session += 1


func snapshot() -> Dictionary:
	return {} if _modes.is_empty() else {"owner": _owner, "modes": _modes.duplicate()}


func selected(job: String) -> String:
	return _modes.get(job, "")


func feed(raw: Dictionary, docked: bool, arrivals: int) -> Dictionary:
	return Circuit.feed(raw, _modes, docked, arrivals)


func preview(raw: Dictionary, docked: bool, arrivals: int, job: String, mode: String) -> Dictionary:
	var candidate := _modes.duplicate()
	candidate[job] = mode
	return Circuit.feed(raw, candidate, docked, arrivals)


# Only after the operator's survey and local console checks. A rejected
# write must leave both the live world and the next save's caches intact.
func install(h, job: String, mode: String) -> bool:
	if _writing or Identity.local(h).is_empty() or not MODES.has(job) \
			or mode not in MODES[job] or mode == selected(job):
		return false
	var p = h.store.pilot
	if p.world.harbour_works != self or not p.course.graduated or Duty.current(p.world) != p.career \
			or (_owner != "" and _owner != p.actor) or not allowed(p.career, job) \
			or not p.world.keel.display(p.actor).get("issued", false):
		return false
	var store = h.store
	var cache := [store.region_state, store.systems, store.suit, store.meadows, store.territories]
	var before := _modes
	var actor := _owner
	_writing = true
	_modes = before.duplicate()
	_modes[job] = mode
	_owner = p.actor
	var ok: bool = p.commit.call()
	if ok:
		revision += 1
	else:
		_modes = before
		_owner = actor
		store.region_state = cache[0]
		store.systems = cache[1]
		store.suit = cache[2]
		store.meadows = cache[3]
		store.territories = cache[4]
	_writing = false
	return ok


# Only at HOME, just before Yard.tick, after the regular relief decision.
# A cast ready now has priority even when there is ordinary stock.
func prepared(port: Dictionary, now: int, relief: bool) -> bool:
	if relief or port.batch_due > now or not _modes.has(DIE):
		return false
	return Rules.Yard.cast_ready(port, now) == (_modes[DIE] == "plate")


# A completed batch can start its successor on the same tick. Neither a
# blocked line nor a paid shift nor a different recipe wears out the die.
func started(port: Dictionary, now: int, old_due: int) -> void:
	if not _modes.has(DIE) or port.batch_due <= old_due or port.batch_due != now + SHORT:
		return
	var cast: bool = port.get("melt", {}).get("kind") == "assembling"
	if cast != (_modes[DIE] == "plate"):
		return
	_modes.erase(DIE)
	if _modes.is_empty():
		_owner = ""
	revision += 1
