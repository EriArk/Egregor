# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The regional harbour service supplies the cables and pays for a
## tested pair. Each pair speeds up one actual commercial berth call.
const Loom = preload("loom.gd")
const R = preload("../egregore_regions.gd")
const L = preload("../game_language.gd")
const Money = preload("settlement.gd")
const KEY := "quay_couplings"
const WORK := "dock-rig"
const Rate = preload("../haul/work.gd")
const Location = preload("dispatch_point.gd")
const Pay = preload("repair_fund.gd")
# One 6×4 panel takes about fifty seconds to connect and test.
const WAGE := int(50 * Loom.LAYERS * Rate.SECOND)
const SAVED_SECONDS := 2
const MAX_RUNS := 10000000
var work := Loom.new()
var terms: Dictionary = {}
var _world: WeakRef
var _fund := Pay.new()
var _port: Dictionary

static func t(key: String) -> String:
	return L.t(key, "dock-repair")

static func valid(port: Dictionary, site: int, now: int) -> bool:
	if not port.has(KEY):
		return true
	var b: Variant = port[KEY]
	return site in R.PORT_CONTACT and b is Dictionary and b.size() == 6 and b.get("v") == 1 \
			and b.get("pay") == WAGE and Money.whole(b.get("made"), 1, MAX_RUNS) \
			and Money.whole(b.get("fitted"), 0, int(b.made)) and Money.whole(b.get("first"), 0, now) \
			and Money.whole(b.get("last"), int(b.first), now) and (b.made > 1 or b.first == b.last)

# Called exactly on the queue -> service transition. Sealed food and
# relay manifests keep their certified handling times.
static func service_time(port: Dictionary, job: Dictionary, normal: int) -> int:
	var b: Dictionary = port.get(KEY, {})
	if b.is_empty() or b.fitted >= b.made or not Location.commercial(job):
		return normal
	b.fitted = int(b.fitted) + 1
	return normal - SAVED_SECONDS

static func receipt(port: Dictionary, site: int, first: bool) -> Dictionary:
	if not port.has(KEY):
		return {}
	var b: Dictionary = port[KEY]
	return {"site": site, "at": int(b.first if first else b.last), "pay": int(b.pay),
			"name": t("Loader workshop"), "measure": t("Harbour service · +%d cr") % b.pay,
			"payer": site, "regional": true}

static func _scope(pc, field := false, designated := -1) -> Dictionary:
	var h = pc.ship
	if h.crew.bridge.guest or h.flight.remote_helm or not h.store.writable or not h.day.ready() \
			or not h.day.pilot.course.graduated or h.store.owner != h.profile or h.crew.seat:
		return {}
	var w = h.flight.avionics.world
	if not w.get("authority"):
		return {}
	var where := Location.address(pc, field)
	if where.is_empty():
		return {}
	var site: int = where.address
	if where.kind in ["echo", "ark"]:
		site = designated if designated >= 0 else Location.destination(w, where, KEY, MAX_RUNS)
	if site not in R.PORT_CONTACT or not w.ports.has(str(site)):
		return {}
	var port: Dictionary = w.ports[str(site)]
	if not valid(port, site, w.now):
		return {}
	var count := int(port.get(KEY, {}).get("made", 0))
	if count >= MAX_RUNS:
		return {}
	return {"site": site, "pilot": h.profile, "actor": h.day.pilot.actor, "model": h.store.model,
			"session": h.day.pilot.get_instance_id(), "serial": count + 1, "origin": where}

static func offer(pc, field := false) -> Dictionary:
	var scope := _scope(pc, field)
	if scope.is_empty() or not Pay.available(pc.ship.flight.avionics.world, scope.site, WAGE):
		return {}
	var radio: bool = scope.origin.kind in ["echo", "ark"]
	var body := t("Wire a pair of quick couplings for the loading crew. Tools and parts are on the bench.")
	if radio:
		body = t("Send the loading crew two working circuit diagrams.")
	return {"id": WORK, "name": t("Loader call") if radio else t("Loader workshop"), "pay": WAGE,
			"site": scope.site, "price": 0, "measure": t("Harbour service · +%d cr") % WAGE,
			"scope": scope, "body": body}

func begin(pc, ticket: Dictionary) -> bool:
	if not terms.is_empty() or ticket.get("id") != WORK or ticket.get("pay") != WAGE:
		return false
	var quote: Dictionary = ticket.get("scope", {})
	if not quote.get("site") is int or ticket.get("site") != quote.site:
		return false
	var field: bool = quote.get("origin", {}).get("kind") == "echo"
	if _scope(pc, field, quote.site) != quote:
		return false
	var w = pc.ship.flight.avionics.world
	if not _fund.begin(w, quote.site, WAGE):
		return false
	_world = weakref(w)
	terms = ticket.scope.duplicate()
	_port = w.ports[str(terms.site)]
	work.start("%s/%s/%s" % [terms.actor, terms.site, terms.serial])
	return true

func current(pc) -> bool:
	if terms.is_empty() or _world == null:
		return false
	var w = _world.get_ref()
	return w and w == pc.ship.flight.avionics.world and _fund.current(w) \
			and is_same(_port, w.ports.get(str(terms.site))) \
			and _scope(pc, terms.origin.kind == "echo", terms.site) == terms

func cancel() -> void:
	_fund.release()
	_world = null
	_port = {}
	terms = {}
	work = Loom.new()

func finish(pc) -> Dictionary:
	if not work.verified or not current(pc):
		return {"ok": false, "reason": "changed"}
	var h = pc.ship
	var w = h.flight.avionics.world
	var former: Dictionary = _port.get(KEY, {})
	var region: Dictionary = h.store.region_state
	var systems: Dictionary = h.store.systems
	if not _fund.debit():
		return {"ok": false, "reason": "changed"}
	w.captain_credits += WAGE
	_port[KEY] = {"v": 1, "made": terms.serial, "fitted": int(former.get("fitted", 0)),
			"first": int(former.get("first", w.now)), "last": w.now, "pay": WAGE}
	if not h.store.save(h.rows):
		_fund.undo()
		w.captain_credits -= WAGE
		if former.is_empty():
			_port.erase(KEY)
		else:
			_port[KEY] = former
		h.store.region_state = region
		h.store.systems = systems
		return {"ok": false, "reason": "save"}
	var result := receipt(_port, terms.site, false)
	cancel()
	return {"ok": true, "receipt": result}
