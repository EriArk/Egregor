# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One campaign, one writer. Every durable step crosses the same atomic
## boundary as the flight recorder, port stock and fleet. The authenticated
## host decides who may originate a step. A visitor never becomes a pilot.
const Passport = preload("passport.gd")
const Course = preload("../academy_day/course.gd")
const Career = preload("../registry/career.gd")
const Loadout = preload("../armory/loadout.gd")
const Fund = preload("../keel_book/fund.gd")
const Plan = Course.Plan
const Channel = preload("channel.gd")
const EPOCH := Channel.EPOCH
const FIELDS := ["campaign","owner","lessons","registry","locker","sync","anchor","card"]
var actor := ""
var profile := ""
var course := Course.new()
var career := Career.new()
var card := Passport.new()
var gear := Loadout.new()
var anchor := "portal"
# Local chart preference. The landing anchor and the replicated course are
# independent of where the pilot wants to walk next.
var route := {}
var world
var link
var commit: Callable
var authorized: Callable
var _writing := false
var _proposal: Dictionary = {}
var _stored: Dictionary = {}
var _registered := false

# Only called after the SDK hello has authenticated its profile. The backing
# account can differ from a local profile key. Offline ship.local is issued
# by the standalone launcher to its own previously verified UUID.
static func identity(client, key: String) -> String:
	if key.is_empty() or not is_instance_valid(client) or not client.boarding_authorized \
			or client.profile_id != key:
		return ""
	var online: String = client.dispatch_player
	if online.is_empty():
		return Fund.Rules.uuid(key) if client.boarding_required and not client.supported \
				and not client.world_capable and not client.dispatch_capable else ""
	var uuid := Fund.Rules.uuid(online)
	if uuid != online:
		return ""
	# The SDK has already bound the current profile and service identity.
	# A separate local UUID is allowed in the embedded player.
	return uuid

func close() -> void:
	if is_instance_valid(world) and world.get("captain_duty") is WeakRef and world.captain_duty.get_ref() == self:
		world.captain_duty = null
	if link:
		link.unbind()
	link = null
	world = null
	commit = Callable()
	authorized = Callable()
	_registered = false

func open(key: String, id: String, data: Variant = null) -> bool:
	if not actor.is_empty() or key in ["", "guest"] or id.is_empty() or Fund.Rules.uuid(id) != id:
		return false
	if data == null:
		course.reset(id)
		career.reset(id)
		gear.reset(id)
		card.appeared = Time.get_date_string_from_system(true)
	else:
		if not (Fund.Rules.exact(data,FIELDS) or Fund.Rules.exact(data,FIELDS + ["route"])) \
				or data.campaign != EPOCH or data.owner != id \
				or not card.restore(data.card) or not data.sync is Dictionary or not data.anchor is String \
				or data.anchor not in Plan.ON_FOOT and data.anchor not in ["deck", "flight"] \
				or not course.restore(data.lessons,id) or not career.restore(data.registry,id) \
				or not gear.restore(data.locker,id):
			return false
		anchor = data.anchor
		_stored = data.sync
		route = _read_route(data.get("route"))
	if course.has_wand() != gear.has_wand() or course.completed("stabilize") != career.stabilized \
			or course.graduated != (career.rank >= 0) or course.serial() != Fund.serial(id):
		return false
	actor = id
	profile = key
	return true

func bind(w, fresh: bool, transport = null) -> bool:
	if actor.is_empty() or _registered or not w:
		return false
	if transport and (not transport.bind(profile,actor,_stored) or not transport.matches(course,career)):
		transport.unbind()
		return false
	if (fresh and not w.keel.init_world(w)) or not w.keel.bind_owner(actor) \
			or not w.keel.matches_personal(actor,course.summary(),career.snapshot()):
		if transport: transport.unbind()
		return false
	link = transport
	world = w
	if "captain_duty" in w:
		w.captain_duty = weakref(self)
	_registered = true
	return true

func active() -> bool:
	return _registered and not _writing and commit.is_valid() \
			and authorized.is_valid() and authorized.call(profile,actor)

func _read_route(saved: Variant) -> Dictionary:
	if not saved is Dictionary or saved.get("island") != Channel.HOME:
		return {}
	if Fund.Rules.exact(saved,["island","stop"]) and saved.stop is String \
			and saved.stop != "lamp" and saved.stop.length() <= 64 and saved.stop.is_valid_identifier():
		# Day checks the actual stop against the rebuilt island before use.
		return {"stop":saved.stop}
	if Fund.Rules.exact(saved,["island","cleared"]) and saved.cleared is String \
			and (saved.cleared == "graduate" or Plan.STEPS.has(saved.cleared)) and not course.graduated:
		return {"cleared":saved.cleared}
	return {}

func _selection(stop: String, day: Course) -> Dictionary:
	if not stop.is_empty():
		return {"stop":stop}
	var step: String = day.current().get("id","")
	return {} if step.is_empty() else {"cleared":step}

func select_stop(stop: String) -> void:
	if active():
		route = _selection(stop,course)

func _route_finished(day: Course) -> bool:
	if day == course or route.is_empty():
		return false
	if day.graduated and not course.graduated:
		return true
	# Clearing an automatic line is a preference until an explicit new
	# destination. Recomputing a goal on load must not put it back.
	if route.has("cleared"):
		return false
	# A course import can finish work without a local witness. Only a new
	# completion retires the destination. A return visit remains possible.
	for event: String in Plan.STEPS:
		if event not in ["pin","clear","repin"] and Plan.STEPS[event].get("place") == route.stop \
				and day.completed(event) and not course.completed(event):
			return true
	return false

func snapshot() -> Dictionary:
	if not _registered or course.has_wand() != gear.has_wand() \
			or course.completed("stabilize") != career.stabilized:
		return {}
	var registry := career.snapshot()
	if not world.keel.matches_personal(actor,course.summary(),registry):
		return {}
	var sync: Dictionary = link.snapshot() if link else _stored
	if not _proposal.is_empty():
		sync = _proposal.next
	var data := {"campaign": EPOCH, "owner": actor, "lessons": course.snapshot(), "registry": registry,
		"locker": gear.snapshot(), "sync": sync, "anchor": anchor,"card":card.snapshot()}
	if not route.is_empty():
		data["route"] = route.merged({"island":Channel.HOME})
	return data

func _copy_day() -> Course:
	var result := Course.new()
	return result if result.restore(course.snapshot(),actor) else null

func _copy_career(data: Dictionary) -> Career:
	var result := Career.new()
	return result if result.restore(data,actor) else null

func _supply(day: Course) -> Loadout:
	if not day.has_wand():
		return gear if not gear.has_wand() else null
	if gear.has_wand():
		return gear
	var equipment := Loadout.new()
	if not equipment.restore(gear.snapshot(),actor) or not equipment.grant_wand(day.graduated):
		return null
	return equipment

func witness(event: String, place: String, proof: String, plate := "") -> bool:
	if not active() or course.completed(event):
		return false
	var detail := {"actor": actor, "place": place, "proof": proof}
	if not plate.is_empty():
		detail["serial"] = plate
	var day := _copy_day()
	if not day or not day.record(event,detail):
		return false
	var registry := career
	if event == "stabilize":
		var check := career.preview({"owner": actor, "kind": "stabilize"})
		if not check.ok:
			return false
		registry = _copy_career(check.next)
	var funds := {}
	var cost: String = Plan.YARD.find_key(event) if event in Plan.YARD.values() else ""
	if not cost.is_empty():
		funds = {"work": cost}
	# The first chart commands save inside lesson(). Stage their effect in
	# that same write, using the step *after* a successful removal.
	var previous := route
	if event in ["pin","clear","repin"]:
		route = _selection("" if event == "clear" else "academy",day)
	elif route.get("stop") == place:
		route = {}
	var ok: bool = preload("../pilot_deeds/deeds.gd").lesson(self,day,registry,_supply(day),place,funds,event)
	if not ok:
		route = previous
	return ok

func confirm(spoken: String, call: String, uniform: String, mirror: bool) -> bool:
	if not active() or spoken.is_empty() or call.is_empty() or spoken.to_lower() == actor \
			or call.to_lower() == actor or not course.completed("rise") \
			or mirror != course.completed("register"):
		return false
	var old := card
	var next := Passport.new()
	if not next.restore(card.snapshot().merged({"name":spoken,"callsign":call,"uniform":uniform},true)):
		return false
	card = next
	var ok := _publish(course,career,gear,"dorm" if mirror else "reception") if mirror \
		else witness("register","reception","appearance_confirmed")
	if not ok: card = old
	return ok

func change_uniform(uniform: String) -> bool:
	if not active() or not course.completed("register") \
			or not uniform.is_empty() and uniform not in Passport.Outfit.IDS:
		return false
	var old := card.uniform
	if old == uniform:
		return true
	card.uniform = uniform
	if _publish(course,career,gear,anchor):
		return true
	card.uniform = old
	return false

func visit(place: String, item := "") -> bool:
	if not active():
		return false
	var day := _copy_day()
	if not day or not (day.meet(place,actor) if item.is_empty() else day.inspect(item,place,actor)):
		return false
	return _publish(day,career,gear,place)

func handover(plate: String) -> bool:
	if not active() or not course.ready_to_graduate() or plate != course.serial() \
			or gear.in_range() or not career.stabilized:
		return false
	var day := _copy_day()
	var registry := _copy_career(career.snapshot())
	if not day or not day.graduate() or not registry or not registry.graduate():
		return false
	return _publish(day,registry,gear,"deck",{"work":"issue"})

# A quote is bound to the exact ledger and exact action the player saw.
# Receipts are staged for the API before the same save, sent only after it.
func accept(action: Dictionary, base: String, op := "") -> bool:
	if not active() or action.get("kind") in ["graduate","stabilize"]:
		return false
	var quote := career.decide(action,true,base,course.has_wand())
	if not quote.ok:
		return false
	var registry := _copy_career(quote.next)
	if not registry:
		return false
	var funds := {}
	match action.kind:
		"general":
			funds = {"general": action.target, "op": op}
		"effect":
			funds = {"career": action.id, "effect": action.effect, "rank": quote.next.effects[action.id].size(), "op": op}
	var proposed := {}
	if link and action.kind in ["practice","batch","general","effect","trial","title"]:
		proposed = link.stage(course,registry,action,op)
		if proposed.is_empty():
			return false
	return _publish(course,registry,gear,anchor,funds,proposed)

func sync() -> bool:
	if not link or not active():
		return false
	var p: Dictionary = link.poll(course,career)
	if p.is_empty():
		return false
	var day := course
	if not p.course.is_empty():
		day = Course.new()
		if not day.restore(p.course,actor) or course.graduated and not day.graduated:
			link.cancel(p.token)
			return false
	var book := career if p.career.is_empty() else _copy_career(p.career)
	var funds := {"authority":p.remote} if p.get("import_keel",false) else {}
	return _publish(day,book,_supply(day),anchor,funds,p)

func _pay(receipt: Dictionary) -> bool:
	var bank: Fund = world.keel
	if receipt.has("work"):
		return bank.grant(world,actor,receipt.work)
	if receipt.has("authority"):
		return link != null and link.import_accepted(world,actor,receipt.authority)
	if receipt.has("general"):
		return bank.general(world,actor,receipt.general,receipt.op)
	return bank.special(world,actor,receipt.career,receipt.rank,receipt.effect,receipt.op)

func _publish(day: Course, registry: Career, kit: Loadout, place: String,
		receipt: Dictionary = {}, proposed: Dictionary = {}) -> bool:
	if not day or not registry or not kit or not active() \
			or place not in Plan.ON_FOOT and place not in ["deck","flight"]:
		if link and not proposed.is_empty():
			link.cancel(proposed.token)
		return false
	_writing = true
	var old_day := course
	var old_registry := career
	var old_kit := gear
	var old_place := anchor
	var old_route := route
	var bank: Fund = world.keel
	var before: int = world.ports[str(Channel.HOME)].credits
	var ok := true
	if not receipt.is_empty():
		# The only external field touched by a personal procedure, receipt
		# or purchase order is the yard's wage account. Do not rewind traffic.
		var draft := Fund.new()
		ok = draft.restore(bank.snapshot()) and draft.bind_owner(actor)
		if ok:
			world.keel = draft
			ok = _pay(receipt)
	if ok:
		if _route_finished(day):
			route = {}
		course = day
		career = registry
		gear = kit
		anchor = place
		_proposal = proposed
		ok = not snapshot().is_empty() and commit.call()
	if not ok:
		world.keel = bank
		world.ports[str(Channel.HOME)].credits = before
		course = old_day
		career = old_registry
		gear = old_kit
		anchor = old_place
		route = old_route
	if link and not proposed.is_empty():
		if ok: link.ack(proposed.token)
		else: link.cancel(proposed.token)
	_proposal = {}
	_writing = false
	return ok
