# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A personal commission on the existing clearing. The encounter owns its
## clock, foes, spells, loss of suit and payment. Never simulate another room.
const Identity = preload("../pilot_deeds/identity.gd")
const Orders = preload("orders.gd")
const Commission = preload("../combat_pay/commission.gd")
const Rates = Commission.Rates
const Route = preload("route.gd")
const Desk = preload("desk.gd")
const FX = preload("../echo_fx.gd")
const INTERACT := 1.70
const ESCORT := 3.25
const SPEED := .84
var post: Node3D
var path: Array[Vector3] = []
var scouts: Array[Route.Scout] = []
var serial := 0
var job := ""
var returned := false
var danger := 0
var _site := -1
var _owner := []
var _progress := 0.
var _signing := false
var _desk := Desk.new()
var _commission := Commission.new()
var _before := {}


func active() -> bool:
	return serial > 0


func _eligible(r) -> bool:
	var h = r.ship
	return (r.gate != null and r.site >= 0 and not r.on_crown() and h.outside
			and h.visit_berth() == r.site and h.get("day") and h.day.pilot
			and h.day.pilot == h.store.pilot and h.day.pilot.course.graduated
			and r.pilot.avatar_owner in ["", h.profile]
			and not h.day.pilot.gear.in_range() and not h.crew.bridge.guest
			and not h.flight.remote_helm and not r.shared() and not r.link().net)


func mount(r) -> void:
	if not r.ship.get("day") or not r.ship.day.pilot or not r.ship.day.pilot.course.graduated:
		return
	path = Route.lane(r)
	if not path.is_empty():
		post = Route.post(r, path[0])
		post.visible = _eligible(r)


func reset() -> void:
	_commission.release()
	_before = {}
	for scout in scouts:
		scout.dismiss()
	scouts.clear()
	returned = false
	danger = 0
	_signing = false
	serial = 0
	_site = -1
	_owner = []
	_progress = 0.
	job = ""


func leave() -> void:
	reset()
	if is_instance_valid(post):
		post.hide()
		post.queue_free()
	post = null
	path.clear()


func idle(r) -> void:
	if not post:
		return
	var shown: bool = not r.started and r.rest <= 0. and _eligible(r)
	if shown != post.visible:
		post.visible = shown
		if r.ship.get("echo_hud"):
			r.ship.echo_hud.queue_redraw()


func target() -> Vector3:
	return post.global_position + Vector3.UP * 1.2 if post else Vector3.INF


func near(r) -> bool:
	return (is_instance_valid(post) and post.visible and r.rest <= 0. and r.started == active()
			and r.pilot.global_position.distance_to(post.global_position) <= INTERACT
			and r.ship.kit.available() and r.active_here() and _eligible(r)
			and r.spell_path(r.to_local(r.pilot.global_position) + Vector3.UP, post.position + Vector3.UP))


func caption() -> String:
	if returned:
		return Orders.t("Report at the post")
	return Orders.t("Recall the team") if active() else Orders.t("Rift watch")


func use(r) -> void:
	if near(r):
		_desk.open(r)


static func funded(r, choice: String) -> bool:
	var next := Orders.next(r.ship.store.pilot)
	return next > 0 and Commission.available(r.ship.flight.avionics.world, "combat/rift/%d" % next, Rates.quote(choice))


func start(r, choice: String) -> bool:
	if active() or not near(r) or r.started or not r.foes.is_empty():
		return false
	var p = r.ship.store.pilot
	var stamp := Identity.local(r.ship)
	if stamp.is_empty() or not Orders.allowed(p, choice):
		return false
	var next := Orders.next(p)
	if next <= 0:
		r.ship.notify(Orders.t("No room for another report."))
		return false
	# Do not carry an attack or a trace into a new assignment.
	r.clear_wave()
	r.cancel_plunge()
	if not _commission.reserve(r.ship.flight.avionics.world, "combat/rift/%d" % next, Rates.quote(choice)):
		r.ship.notify(Rates.t("Council funds unavailable. Try again later."))
		return false
	_owner = stamp
	_site = r.site
	serial = next
	job = choice
	var pair := choice in Rates.PAIRS
	var count := 2 if pair else 1
	for i in count:
		scouts.append(Route.Scout.new(r, i, Route.spot(path, 0., i, count)))
	r.begin_wave()
	return true


func _same(r) -> bool:
	return (active() and r.started and r.site == _site and is_instance_valid(post)
			and _eligible(r) and _owner == Identity.local(r.ship))


# Run before the normal tool/menu early return. Boarding a vehicle or
# changing visits cannot park an unfinished fight outside the clearing.
func check_visit(r) -> void:
	if not _same(r) or not r.active_here() or r.pilot.seated or r.ship.get("riding") \
			or (r.ship.get("rover") and r.ship.rover.driving):
		interrupt(r)


func interrupt(r) -> void:
	if not active() or _signing:
		return
	r.clear_wave()
	r.cancel_plunge()
	r.ship.notify(Orders.t("Watch interrupted · No report or pay"))


func rescue(r) -> void:
	if not active() or _signing:
		return
	r.clear_wave()
	r.cancel_plunge()
	r.rest = 14.
	r.gate.hide()
	post.hide()
	# The pilot's regular rescue message may still be emitted in this tick.
	r.ship.call_deferred("notify", Orders.t("Emergency evacuation · No report or pay"))


func _home(r) -> bool:
	if not returned or not _same(r) or r.wave != 2 or not r.foes.is_empty() or not near(r):
		return false
	if scouts.is_empty() or _progress != 0.:
		return false
	for i in scouts.size():
		var member := scouts[i]
		if member.suit.health <= 0. or not is_instance_valid(member.body) \
				or member.body.position.distance_to(Route.spot(path, 0., i, scouts.size())) > .08:
			return false
	var p = r.ship.store.pilot
	return Orders.can_report(p, job) and Orders.next(p) == serial


func confirming(r) -> bool:
	return _signing and _home(r)


func _unhurt() -> bool:
	for scout in scouts:
		if scout.suit.health < scout.suit.max_health:
			return false
	return not scouts.is_empty()


func reward_due() -> int:
	return _commission.amount(_unhurt())


# EchoEncounter owns the suit and save. Debit only inside its confirmed
# report, with the exact same evidence that advances the client cursor.
func settle(r) -> int:
	if not _before.is_empty() or not confirming(r) or not r.deeds.objective(job, r.deeds.progress()):
		return 0
	var proof: Dictionary = r.deeds.sample(r.ship, "rift", null)
	if proof.get("serial", 0) != serial:
		return 0
	var world = r.ship.flight.avionics.world
	_before = {"cash": world.captain_credits, "book": world.authority.book.duplicate(), "world": world.get_instance_id()}
	var paid := _commission.transfer(world, _unhurt())
	if paid <= 0:
		_before = {}
	return paid


func valid_payment(r, delta: int) -> bool:
	var world = r.ship.flight.avionics.world
	return not _before.is_empty() and confirming(r) and _before.world == world.get_instance_id() \
			and delta > 0 and delta == reward_due() and world.captain_credits == _before.cash + delta


func undo(r) -> void:
	var world = r.ship.flight.avionics.world
	if not _signing or _before.is_empty() or _before.world != world.get_instance_id():
		return
	world.captain_credits = _before.cash
	world.authority.restore(_before.book)
	_before = {}


func report(r) -> bool:
	if _signing or not _home(r):
		return false
	if not r.deeds.objective(job, r.deeds.progress()):
		r.clear_wave()
		r.ship.notify(Orders.t("Team safe · Objective missed · No pay or credit"))
		return false
	_signing = true
	var saved: bool = r.reward()
	if not saved:
		undo(r)
	_signing = false
	if not saved:
		return false
	r.clear_wave()
	r.rest = 14.
	r.gate.hide()
	post.hide()
	return true


func summary(paid: int, _changes: Array) -> String:
	return Orders.t("Watch complete · Suit restored") + " · " + Orders.t("+%d cr") % paid


# One attacker per scout. An extra wisp hunts the pilot. Alternate the
# leading target, approach angle and attack timing on successive trips.
func position_index(r, slot: int) -> int:
	var n: int = r.spots.size()
	var stride := 2 if n >= 5 else 1
	var start: int = 1 + (serial + r.site + r.wave) % (n - 1)
	return (start + stride * slot) % n


func assign(r, foe, slot: int) -> void:
	if slot < scouts.size():
		foe.scout = (slot + serial + r.wave) % scouts.size()
		foe.delay = .35 + .18 * (serial % 3) + slot * 1.65
	# A lone caster can defeat the same live combatants with base reserves.
	# Tier changes the protection task, never the pilot's attributes.
	foe.pools.configure(54. if foe.elder else 30., 5. if foe.elder else 0., 8. if foe.elder else 0.)


func threatened(r, foe) -> int:
	var mask := 0
	var at: Vector3 = foe.warning.position
	for i in scouts.size():
		var p := scouts[i].body.position
		var gap := p - at
		if absf(gap.y) <= .85 and Vector2(gap.x, gap.z).length() <= r.BLAST \
				and r.spell_path(foe.visual.position, p + Vector3.UP * .94):
			mask |= 1 << i
	return mask


func blast(r, foe) -> void:
	var victims := threatened(r, foe)
	for i in scouts.size():
		if not (victims & (1 << i)):
			continue
		var member := scouts[i]
		member.suit.take_damage(29. if foe.elder else 19.)
		r.fx.veil(member.body, FX.HOT)
		if member.suit.health <= 0.:
			rescue(r)
			return


func escorting(r) -> bool:
	if scouts.is_empty():
		return false
	var index := scouts.size() - 1 if r.wave == 1 else 0
	return r.pilot.global_position.distance_to(scouts[index].body.global_position) <= ESCORT


func tick(r, dt: float) -> void:
	if returned:
		return
	danger = 0
	for foe in r.foes:
		if foe.warning_left > 0.:
			danger |= threatened(r, foe)
	var goal := 1. if r.wave == 1 else 0.
	if danger == 0 and escorting(r):
		var length := 5.4 - Route.GAP * (scouts.size() - 1)
		_progress = move_toward(_progress, goal, SPEED * minf(dt,.25) / length)
	for i in scouts.size():
		scouts[i].move(r, Route.spot(path, _progress, i, scouts.size()), i)
	if not r.foes.is_empty() or _progress != goal:
		return
	if r.wave == 1:
		if r.pilot.global_position.distance_to(r.global_position) > 2.6:
			return
		r.intermission += dt
		if r.intermission < 1.35:
			return
		r.intermission = 0.
		for scout in scouts:
			scout.suit.restore(&"shield", scout.suit.max_shield)
			r.fx.veil(scout.body, scout.tone)
		r.spawn()
		r.ship.notify(Orders.t("Sample secure · Scouts’ shields back up · Cover the retreat"))
	else:
		returned = true
		r.ship.notify(Orders.t("Both waves clear · Report at the post"))


func draw(hud, r) -> bool:
	return Desk.draw(hud, r)
