# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Authorised world targets are the encounter's live projections, never a
## physics collider, player, resident, decorative sigil or animal by default.
const Catalog = preload("../armory/catalog.gd")
const Channel = preload("../nearshore/channel.gd")
const Lodge = preload("../crown_plan.gd")
const Elements = preload("res://addons/avatar/items/spell_elements.gd")
const CORE := .34
const ELDER := .54
const FLOWER := .61
const Link = preload("../crown_combat/client.gd")
var relay := Link.new()
var _rest := {}


func clear() -> void:
	relay.clear()
	_rest.clear()


static func where(h) -> String:
	var berth: int = h.visit_berth()
	var echoes = h.echoes
	if berth < 0 or berth == Channel.BERTH or echoes.site != berth or not h.day.pilot.course.graduated:
		return ""
	var p: Vector3 = h.walker.global_position
	if not p.is_finite() or p.distance_squared_to(echoes.dock_point()) < 81.:
		return ""
	if echoes.on_crown():
		var local: Vector3 = echoes.to_local(p)
		return "" if Lodge.reserved(Vector2(local.x,local.z)) else "crown"
	if echoes.started:
		if echoes.get("watch") and echoes.watch.returned:
			return ""
		return "rift" if echoes.active_here() else ""
	# Wildlife is an existing, restricted Pulse/Prism interaction. It must
	# not turn every settlement with a loaded wildlife mesh into a combat zone.
	if h.wildlife.berth != berth or not (h.wildlife.ranges or h.wildlife.group):
		return ""
	if h.flight.Regions.BERTH_CONTACT[berth] == h.flight.Regions.BAZAAR_CONTACT:
		return ""
	var trail = h.island_trail()
	if trail and is_instance_valid(trail.frame):
		var feet: Vector3 = trail.frame.to_local(p)
		for node: Dictionary in trail.nodes:
			var radius: float = node.r+2.
			if feet.distance_squared_to(node.p) <= radius*radius:
				return ""
	return "wild"


static func key(foe) -> String:
	# Re-entering a clearing must not reuse an old Prism mark.
	return "echo-%d-%d" % [foe.id,foe.visual.get_instance_id()]


static func alive(foe) -> bool:
	return foe.pools.health > 0. and is_instance_valid(foe.visual) and foe.visual.is_visible_in_tree() \
			and not foe.visual.is_queued_for_deletion()


# First surface along a finite path. Checking a cone or a point projected onto
# an infinite ray lets short weapons reach behind the player or over a wall.
static func entry(a: Vector3, b: Vector3, centre: Vector3, radius: float) -> float:
	var path := b-a
	var norm := path.length_squared()
	if norm < .00000001 or not path.is_finite() or not centre.is_finite() or radius <= 0. or not is_finite(radius):
		return INF
	var from_centre := a-centre
	var c := from_centre.length_squared()-radius*radius
	if c <= 0.:
		return 0.
	# Project first. On a long rifle ray the original quadratic lost
	# millimetres when subtracting two almost equal squared distances.
	var length := sqrt(norm)
	var axis := path / length
	var along := -from_centre.dot(axis)
	if along <= 0.: return INF
	var chord := radius*radius-(from_centre+axis*along).length_squared()
	if chord < 0.: return INF
	var fraction := maxf(0.,along-sqrt(chord))/length
	return fraction if fraction <= 1. else INF


static func radius(foe) -> float:
	return FLOWER if foe.bud else (ELDER if foe.elder else CORE)


static func first(foes: Array, start: Vector3, end: Vector3) -> Dictionary:
	var best := INF
	var found := {}
	for foe in foes:
		if not alive(foe):
			continue
		var t := entry(start,end,foe.visual.global_position,radius(foe))
		if t < best:
			best = t
			found = {"foe":foe,"fraction":t,"position":start.lerp(end,t)}
	return found


static func target(foe, p: Vector3, distance: float, angle := 0., height := 0., identity := "") -> Dictionary:
	return {"kind":"hostile","allowed":true,"clear":true,"id":key(foe) if identity.is_empty() else identity,"position":p,
		"distance":distance,"angle":angle,"height":height,"shield":foe.pools.shield,
		"armor":foe.pools.armor,"material":"shell" if foe.bud else "glass",
		"weak":foe.bud or foe.warning_left > 0. or foe.state.frozen > 0.,
		"heavy":foe.bud or foe.elder,"stunned":foe.state.frozen > 0.}


# The tip and edge move during the active fraction. A slash can cut several
# exposed echoes, but a separate finite wall test is required for each one.
static func edge(e: Dictionary, move: Dictionary, centre: Vector3, size: float, clear: Callable) -> Vector3:
	if centre.length() > move.reach + size: return Vector3.INF
	var count := maxi(1,ceili((e.end-e.start)*maxf(20.,move.arc*.5)))
	for i in count+1:
		var t := lerpf(e.start,e.end,float(i)/count)
		var tip := Catalog.curve(move,t)
		var start: Vector3 = tip.normalized()*move.near
		var fraction := entry(start,tip,centre,size)
		if is_finite(fraction):
			var offset := start.lerp(tip,fraction)
			if clear.call(offset): return offset
	return Vector3.INF


static func sweep(h, e: Dictionary, frame: Transform3D, move: Dictionary) -> Array:
	var hits := []
	if move.get("mode") != "sweep" or move.effect != e.effect or move.sku != e.sku:
		return hits
	var clear := func(v: Vector3): return h.kit.obstruction(frame.origin,frame*v).is_empty()
	for foe in h.echoes.foes:
		if not alive(foe): continue
		var centre: Vector3 = frame.affine_inverse()*foe.visual.global_position
		var offset := edge(e, move, centre, radius(foe), clear)
		if not offset.is_finite(): continue
		var p := frame*offset
		var angle := rad_to_deg(atan2(offset.x,-offset.z))
		var body := target(foe,p,offset.length(),angle,offset.y)
		hits.append({"foe":foe,"hit":body})
	return hits


static func shared_move(e: Dictionary) -> StringName:
	# Animation and deed category only. Never a weapon profile or a range.
	if e.kind == "sweep":
		if e.effect == "fall": return &"fall"
		if e.effect == "breaker": return &"breaker"
		return &"crescent"
	if e.effect == "surge": return &"surge"
	if e.effect == "prism": return &"prism"
	return &"pulse"


# Both the local rift and the simulation owner use the target's current
# mark. A contact permit belongs to one attack, the mark to the whole room.
static func resolve(contacts, e: Dictionary, foe, hit: Dictionary) -> Dictionary:
	if foe.state.marked > 0.:
		contacts._marks[hit.id] = contacts._time + foe.state.marked
	else:
		contacts.consume_mark(hit.id,"arc")
	return contacts.contact(e.token,hit)


static func effect(e: Dictionary, foe, result: Dictionary) -> Dictionary:
	# Catalog already resolved material, falloff and defences. Reconstruct
	# the input to CharacterCombat.receive, not a second damage roll.
	var power: float = result.shield_loss+result.health_loss*(1.+foe.pools.armor*.01)
	var move := shared_move(e)
	if result.discharged:
		foe.state.marked = 0.
	elif result.coating == "arc" and foe.state.marked > 0.:
		move = &"arc"
		result.discharged = true
	return {"move":move,"power":power,"step":result.step,
			"armory":result.effect,"sku":result.sku,"weapon_move":shared_move(e)}


static func response(foe, r: Dictionary, now: float, id, rest: Dictionary, gust: Callable,
		interrupted := Callable()) -> bool:
	if foe.pools.health <= 0. or foe.bud: return false
	# The melee contact carries only a paid base element. Reuse the
	# material reaction, never the spell's separate damage or rewards.
	if r.coating == "fire":
		foe.state.frozen = 0.
	elif r.coating == "growth":
		foe.delay = maxf(foe.delay,Elements.EFFECTS[Elements.Kind.GROWTH].slow)
	if rest.get(id,0.) > now: return false
	var hold := 0.
	if r.stagger >= 36.:
		hold = clampf(r.stagger*.005,.15,.46)
	if r.effect == "disrupt":
		hold = maxf(hold,minf(.8,r.status_time))
	if r.coating == "frost":
		hold = maxf(hold,Elements.EFFECTS[Elements.Kind.FROST].freeze)
	var push: float = clampf(r.push,-1.5,2.6)
	if r.coating == "wind":
		push = maxf(push,Elements.EFFECTS[Elements.Kind.WIND].push)
	var lift: float = minf(1.8,r.lift)
	if not foe.elder and (not is_zero_approx(push) or lift > 0.) and gust.call(push,lift):
		hold = maxf(hold,.24 if lift > 0. else .12)
	if hold <= 0.: return false
	# The watch must witness a real interruption while the warning is live.
	if r.power > 0. and foe.warning_left > 0. and interrupted.is_valid():
		interrupted.call()
	foe.state.frozen = maxf(foe.state.frozen,hold)
	foe.warning_left = 0.
	foe.delay = maxf(foe.delay,.52)
	rest[id] = now+hold+.74
	return true


static func _gust(push: float, lift: float, h, foe, at: Vector3) -> bool:
	var up: Vector3 = h.walker.up_direction
	var away: Vector3 = (at-h.walker.global_position).slide(up).normalized()
	var start: Vector3 = foe.visual.global_position
	var end := start+away*push+up*lift
	var stop: Dictionary = h.kit.obstruction(start,end)
	if not stop.is_empty():
		end = start.move_toward(stop.position,maxf(0.,start.distance_to(stop.position)-radius(foe)))
	var offset: Vector3 = h.echoes.to_local(end)
	if offset.length() <= h.echoes.RADIUS and end.distance_to(h.echoes.dock_point()) >= 9. \
			and h.echoes.floor_at(offset).is_finite():
		foe.gust_end = offset
		return true
	return false


func _response(h, foe, r: Dictionary, at: Vector3) -> void:
	if foe.pools.health <= 0. or foe.bud: return
	var record := Callable()
	if h.echoes.get("watch") and h.echoes.watch.active():
		record = Callable(h.echoes.deeds,"stagger").bind(h.echoes,foe)
	if response(foe,r,h.echoes.clock,key(foe),_rest,_gust.bind(h,foe,at),record):
		foe.warning.hide()


func impact(h, action, e: Dictionary, foe, hit: Dictionary) -> Dictionary:
	var encounter = h.echoes
	if encounter.shared() or encounter.on_crown():
		# Visual prediction only. The journal was opened at the hand,
		# even for a miss. Do not mutate a mark or claim a hit locally.
		return {"ok":false,"reason":"pending"}
	if foe not in encounter.foes or not alive(foe) or foe.state.evade > 0. \
			or not encounter.clear_path(foe) or where(h) != "rift" or not action._sync():
		return {}
	var result := resolve(action._contacts,e,foe,hit)
	if not result.ok: return result
	if result.power <= 0.:
		if result.mark: foe.state.marked = result.status_time
		if not is_zero_approx(result.push) or result.lift > 0.:
			_response(h,foe,result,hit.position)
		return result
	var hp: float = foe.pools.health
	var shield: float = foe.pools.shield
	encounter.apply(foe,effect(e,foe,result))
	result.health_loss = hp-foe.pools.health
	result.shield_loss = shield-foe.pools.shield
	if result.health_loss+result.shield_loss <= 0.: return {}
	_response(h,foe,result,hit.position)
	return result


# A sighted Pulse still goes through FieldHunt's adult, survey, pantry,
# reservation and persistence checks, and only on a real muzzle intersection.
static func outdoors(h, e: Dictionary, start: Vector3, end: Vector3) -> Vector3:
	if h.echoes.get("watch") and h.echoes.watch.active():
		return Vector3.INF
	if e.kind != "shot" or e.effect not in ["pulse","surge","prism"] or h.wildlife.berth != h.visit_berth():
		return Vector3.INF
	var kit = h.kit
	if e.sku == "pulse" and e.aiming and kit.slot == 3 and h.walker.field_aiming:
		var index: int = kit.hunt.focus(h)
		if index >= 0:
			var animal = h.wildlife.ranges.herd[index]
			var point: Vector3 = animal.get_meta("aim").global_position
			if is_finite(entry(start,end,point,.28)) and kit.obstruction(start,point).is_empty():
				return kit.hunt.shoot(h)
	h.wildlife.shoot(start,end)
	return Vector3.INF
