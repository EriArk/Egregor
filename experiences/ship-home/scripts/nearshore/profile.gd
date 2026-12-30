# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One campaign, one writer. Every durable step crosses the same atomic
## boundary as the flight recorder, port stock and fleet. The authenticated
## host decides who may originate a step. A visitor never becomes a pilot.
const Passport = preload("passport.gd")
const Allotment = preload("allotment.gd")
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
		gear.begin_arrival(id)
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
	course.describe_field = _describe_field
	return true

# The course already feeds the HUD, card, journal and spoken directions.
# Read the actual kit on demand. A stale page must not borrow a new pilot's kit.
func _describe_field(page: Dictionary, serial: int) -> void:
	if course.get_instance_id() != serial:
		return
	var fenlo = preload("../school_lab/fenlo.gd")
	var state: String = fenlo.scanner(gear)
	if state != "ready":
		page.hint = fenlo.directions(self,state)
		if state == "locker":
			page.place = "dorm"
			page.landmark = Course.Guide.text(Course.Guide.LANDMARKS.dorm)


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
	var guided := Fund.Rules.exact(saved,["island","stop","follow"]) and is_same(saved.get("follow"),true)
	if (guided or Fund.Rules.exact(saved,["island","stop"])) and saved.stop is String \
			and saved.stop != "lamp" and saved.stop.length() <= 64 and saved.stop.is_valid_identifier():
		# Day checks the actual stop against the rebuilt island before use.
		return {"stop":saved.stop,"follow":true} if guided and not course.graduated else {"stop":saved.stop}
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

# Following a lesson may temporarily cover a chart pin. The pin itself
# remains a personal choice, never manufactured by a suggestion.
func following() -> bool:
	return not course.graduated and (route.is_empty() or route.get("follow",false))

func destination() -> String:
	return "" if following() else route.get("stop","")

func follow_lesson(enabled: bool) -> bool:
	if not active() or course.graduated or not course.completed("rise") or not commit.is_valid():
		return false
	if enabled == following():
		return true
	var old := route
	if route.has("stop"):
		route = {"stop":old.stop}
		if enabled:
			route.follow = true
	else:
		route = {} if enabled else _selection("",course)
	if not snapshot().is_empty() and commit.call():
		return true
	route = old
	return false

func _route_finished(day: Course) -> bool:
	if day == course or route.is_empty():
		return false
	if day.graduated and not course.graduated:
		return true
	# Clearing an automatic line is a preference until an explicit new
	# destination. Recomputing a goal on load must not put it back.
	if route.has("cleared") or route.has("follow"):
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
	if not day.has_wand() and gear.has_wand():
		return null
	var missing: Array[String] = []
	for sku: String in Loadout.Catalog.STARTERS:
		if not gear.issued_field(sku) and (day.graduated or (sku == "scanner" and day.completed("scan"))):
			missing.append(sku)
	var wand := day.has_wand() and not gear.has_wand()
	if not wand and missing.is_empty():
		return gear
	var equipment := Loadout.new()
	if not equipment.restore(gear.snapshot(),actor):
		return null
	for sku: String in missing:
		if not equipment.grant_field(sku):
			return null
	if wand and not equipment.grant_wand(day.graduated):
		return null
	return equipment


func issue_field(sku: String, place: String) -> bool:
	if not active() or gear.in_range() or gear.issued_field(sku):
		return false
	if not ((sku == "scanner" and place == "lab" and course.completed("touchdown")) \
			or (sku == "rod" and place == "quay" and course.completed("rise"))):
		return false
	var kit := Loadout.new()
	if not kit.restore(gear.snapshot(),actor) or not kit.grant_field(sku):
		return false
	return _publish(course,career,kit,place)


func room() -> String:
	return Allotment.room(actor) if course.completed("allot") else ""


func has_key(mark: String) -> bool:
	return active() and not mark.is_empty() and room() == mark and course.completed("key_claim")


func remaining() -> Array[String]:
	return Allotment.left(course)


func prepare_tray() -> bool:
	if not active() or not course.completed("stabilize") or card.name.is_empty():
		return false
	if course.completed("allot"):
		return true
	var next := _copy_day()
	if not next or not next.record("allot",{"actor":actor,"place":"reception","proof":"tray_prepared"}):
		return false
	return _publish(next,career,gear,"reception")


func collect_item(id: String) -> bool:
	if not active() or not course.completed("allot") or course.completed("badge"):
		return false
	var next := _copy_day()
	if not next or not Allotment.receive(next,actor,id):
		return false
	return _publish(next,career,gear,"reception")


func settle(mark: String) -> bool:
	if not has_key(mark) or not course.completed("badge"):
		return false
	return _witness("settle","dorm","room_entered","")


# A rescue changes only the disembarkation point. It is not a meeting,
# a witnessed lesson, a commission, or an entry in the yard ledger.
func safe_footing(place: String) -> bool:
	return active() and not course.graduated and place in ["yard","reception","portal"] \
		and _publish(course,career,gear,place)


# Port records in 84 attached the room to the pass, without recording a
# separate door crossing. An exercised classroom right attests to that
# legacy arrangement; a pass, plaque or early ascent alone does not.
func recover_previous() -> bool:
	if not active() or course.graduated or not course.carried("badge") or not course.carried("reach") \
			or not has_key(room()) or card.name.is_empty() or card.callsign.is_empty():
		return false
	var order: Dictionary = world.keel.display(actor)
	if order.get("origin") != Channel.HOME or order.get("owner") != "yard" or not order.get("booked") \
			or order.get("serial") != course.serial():
		return false
	var next := _copy_day()
	if not next:
		return false
	var moved := false
	if not next.recorded("settle"):
		moved = next.record("settle",{"actor":actor,"place":"dorm","proof":"prior_tenancy"})
	# Only preserve an actual, paid, already started trial. An old
	# inspection can at most save a second charge at the same installation.
	if next.available("clearance") and not next.recorded("clearance") and next.carried("start") \
			and next.carried("helm") and order.get("stage") == "trial":
		moved = next.record("clearance",{"actor":actor,"place":"yard","proof":"prior_trial","serial":order.serial}) or moved
	return moved and _publish(next,career,gear,anchor)


# Asha signs the reading, Orri prepares the tray, the player takes it.
func complete_intake() -> bool:
	if not active() or not course.completed("register") or card.name.is_empty() or card.callsign.is_empty():
		return false
	return _witness("stabilize","clinic","stable_reading","")


# Release and frame are one yard transaction. An old frame may already
# be paid, in which case only the master's release is new.
func release_trial(serial: String) -> bool:
	if not active() or course.graduated or not course.available("clearance") \
			or course.recorded("clearance") or course.serial() != serial:
		return false
	var order: Dictionary = world.keel.display(actor)
	if order.get("owner") != "yard" or not order.get("booked") or order.get("serial") != serial \
			or order.get("origin") != Channel.HOME:
		return false
	var next := _copy_day()
	var receipt := {}
	if not next or not next.record("clearance", {"actor":actor, "place":"yard", "proof":"master_release", "serial":serial}):
		return false
	if not next.recorded("hull"):
		if order.get("stage") != "reserved" or not next.record("hull", {"actor":actor, "place":"yard", "proof":"frame_number", "serial":serial}):
			return false
		receipt = {"work":"frame"}
	return next.completed("hull") and _publish(next,career,gear,"yard",receipt)

func witness(event: String, place: String, proof: String, plate := "") -> bool:
	if event in Plan.TRAY or event in ["clearance","hull","badge","settle"]:
		return false
	return _witness(event,place,proof,plate)

func _witness(event: String, place: String, proof: String, plate: String) -> bool:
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
	var checkpoint := place
	if event in ["pin","clear","repin"]:
		# A chart receipt names the nearest landmark, even across a wall.
		# Aiming at a door never moves the point where a pilot wakes up.
		checkpoint = anchor
		route = _selection("" if event == "clear" else "academy",day)
	elif route.get("stop") == place and not route.has("follow"):
		route = {}
	var ok: bool = preload("../pilot_deeds/deeds.gd").lesson(self,day,registry,_supply(day),checkpoint,funds,event)
	if not ok:
		route = previous
	return ok

func needs_look() -> bool:
	# A pre-editor arrival or signed captain already has an established body.
	return card.look.is_empty() and not course.completed("fall") and not course.completed("register")


func save_look(value: Dictionary, finish: bool, mirror := false) -> bool:
	if not active() or (not mirror and not needs_look()) \
			or (mirror and (not finish or not course.completed("settle") or not has_key(room()))):
		return false
	var clean := Passport.Look.clean(value)
	if clean.is_empty():
		return false
	if not finish and clean == card.draft:
		return true
	var older := card
	var dto := card.snapshot()
	dto.erase("draft")
	dto["look" if finish else "draft"] = clean
	var next := Passport.new()
	if not next.restore(dto):
		return false
	card = next
	# Appearance has no course event, rank, work order, account or inventory
	# side effect. Use the same durable owner and failure path as the rest.
	var ok := _publish(course,career,gear,"dorm" if mirror else anchor)
	if not ok:
		card = older
	return ok


func confirm(spoken: String, call: String, uniform: String, mirror: bool) -> bool:
	if not active() or spoken.is_empty() or call.is_empty() or spoken.to_lower() == actor \
			or call.to_lower() == actor or not course.completed("rise") \
			or mirror != course.completed("register"):
		return false
	var old := card
	var next := Passport.new()
	if mirror and not course.completed("settle"):
		return false
	if not next.restore(card.snapshot().merged({"name":spoken,"callsign":call,
			"uniform":uniform if mirror else card.uniform},true)):
		return false
	if not uniform.is_empty():
		if uniform not in Passport.Outfit.IDS: return false
		next.hook = uniform
	card = next
	var ok := _publish(course,career,gear,"dorm" if mirror else "reception") if mirror \
		else witness("register","reception","appearance_confirmed")
	if not ok: card = old
	return ok

func uniform_set() -> String:
	if card.hook != "": return card.hook
	return card.uniform if card.uniform != "" else "eva-dawn"


func change_uniform(uniform: String) -> bool:
	if not active() or not course.completed("uniform_claim") \
			or not uniform.is_empty() and uniform not in Passport.Outfit.IDS:
		return false
	var old := card.uniform
	var old_hook := card.hook
	if old == uniform:
		return true
	card.uniform = uniform
	if not uniform.is_empty(): card.hook = uniform
	if _publish(course,career,gear,anchor):
		return true
	card.uniform = old
	card.hook = old_hook
	return false

func visit(place: String, item := "", keep_anchor := false) -> bool:
	if not active():
		return false
	var day := _copy_day()
	if not day or not (day.meet(place,actor) if item.is_empty() else day.inspect(item,place,actor)):
		return false
	return _publish(day,career,gear,anchor if keep_anchor else place)

func handover(plate: String) -> bool:
	if not active() or not course.ready_to_graduate() or plate != course.serial() \
			or gear.in_range() or not career.stabilized:
		return false
	var day := _copy_day()
	var registry := _copy_career(career.snapshot())
	if not day or not day.graduate() or not registry or not registry.graduate():
		return false
	return _publish(day,registry,_supply(day),"deck",{"work":"issue"})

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
	# Two devices can each have picked up a different subset. The
	# combined, individually witnessed deliveries close exactly one kit.
	if day.completed("allot") and not day.completed("badge") and Allotment.left(day).is_empty():
		if day == course:
			day = _copy_day()
		if not day or not day.record("badge",{"actor":actor,"place":"reception","proof":"kit_issued"}):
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
		course.describe_field = _describe_field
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
