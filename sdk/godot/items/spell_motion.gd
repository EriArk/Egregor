# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Cast in one local space at 20 Hz. The caller owns resource checks, line of
## sight and consequences. Neither aim nor the list of victims is re-acquired.
enum Form { FLOW, LINK, RING }
const Fields = preload("spell_elements.gd")
const Element = Fields.Kind
const FORMS := ["Flow", "Link", "AoE"]
const ELEMENTS := Fields.BASE
const STEP := .05
const MAX_HOLD := 1.15
const ARM := 10 # Half a second to break a link after contact.
const MAX_HITS := 3
const SEAL := 10 # warning before the entire disc goes live
const AFTERGLOW := 13
const REACH := 11.
const BREAK_GAP := .95
const LEASH := 2.5

var form: int
var element: int
var charge: int
var start: Vector3
var end: Vector3
var point: Vector3
var target: int
var age := 0
var arrival: int
var hits: Array[int] = []
var done := false
var landed := false

static func reach(shape: int, held: int) -> float:
	return 8. + .08 * held if shape == Form.FLOW else REACH

static func extent(shape: int, held: int) -> float:
	match shape:
		Form.FLOW: return reach(shape, held)
		Form.LINK: return (32 + roundi(held * .22)) * STEP
		_: return 2. + .02 * held

func _init(shape: int, kind: int, held: int, origin: Vector3, offset: Vector3, lock := 0) -> void:
	form = shape
	element = kind
	charge = clampi(held, 0, 100)
	start = origin
	point = origin
	end = origin + offset.limit_length(reach(form, charge))
	target = lock if form == Form.LINK else 0
	arrival = maxi(4, ceili(start.distance_to(end) / .86))
	if form == Form.RING: arrival = SEAL

func radius(at: float) -> float:
	if form == Form.RING: return extent(form, charge)
	if form == Form.LINK: return .92
	if element == Element.WIND:
		return lerpf(.42, 1.2 + charge * .009, clampf(at / arrival, 0., 1.))
	return .55 if element == Element.ARC else .76

func duration() -> int:
	if form == Form.FLOW: return arrival + AFTERGLOW
	return arrival + (roundi(extent(form, charge) / STEP) if form == Form.LINK else AFTERGLOW)

func binds(id: int) -> bool:
	return form == Form.LINK and not done and id in hits

func maintains(caster: Vector3, clear: Callable) -> bool:
	if form != Form.LINK or age < arrival: return true
	return caster.distance_to(point) <= REACH + LEASH and clear.call(caster,point)

func footprint() -> Vector2:
	# Half-width and heading. A negative width encodes a directional furrow.
	if form != Form.FLOW: return Vector2(radius(age), 0.)
	return Vector2(-minf(.95,radius(age)),atan2(end.x-start.x,end.z-start.z))

func effect() -> Dictionary:
	return Fields.EFFECTS[element]

func resolve(frozen: float) -> Dictionary:
	var result := effect()
	if frozen > 0 and result.has("thaw"):
		result = result.duplicate()
		result.power += 5.
	return result

func displace(p: Vector3, floor_at: Callable, clear: Callable) -> Vector3:
	var direction := p-point if form == Form.RING else end-start
	return Fields.drift(p,direction,effect().get("push",0.),floor_at,clear)

## actor positions are keyed by stable integer IDs. A dodging actor is absent.
## Once detached, an aimed link never turns into a trap or picks a new target.
func advance(actors: Dictionary, clear: Callable) -> Array[int]:
	landed = false
	var contacts: Array[int] = []
	if done: return contacts
	age += 1
	var old := point
	if form == Form.RING:
		# Place a stationary seal immediately. Its single pulse can be dodged
		# during the inscription. A late arrival never gets an invisible hit.
		point = end
		if age == 1 and not clear.call(start,end):
			done = true
			return contacts
		done = age >= duration()
		if age != arrival: return contacts
		landed = true
	elif form == Form.LINK:
		if age <= arrival:
			point = start.lerp(end,float(age)/arrival)
			if not clear.call(old,point):
				done = true
				return contacts
		if age < arrival: return contacts
		if target:
			var goal: Vector3 = actors.get(target,Vector3.INF)
			if not goal.is_finite() or point.distance_to(goal) > BREAK_GAP or end.distance_to(goal) > LEASH or not clear.call(end,goal):
				done = true
				return contacts
			point = point.move_toward(goal,3.*STEP)
		done = age >= duration()
		if age < arrival+ARM: return contacts
		landed = age == arrival+ARM
		if not hits.is_empty():
			if not target:
				var caught: Vector3 = actors.get(hits[0],Vector3.INF)
				var gap := caught-point
				if not caught.is_finite() or absf(gap.y)>1.65 or Vector2(gap.x,gap.z).length()>radius(age) or not clear.call(point,caught):
					done = true
			return contacts
	else:
		done = age >= duration()
		if age <= arrival:
			point = start.lerp(end,float(age)/arrival)
			if not clear.call(old,point):
				done = true
				return contacts
		elif element in [Element.FIRE,Element.WIND]:
			return contacts
	if hits.size() >= MAX_HITS: return contacts
	for id in actors:
		if id in hits: continue
		var pos: Vector3 = actors[id]
		var from := point
		match form:
			Form.FLOW:
				# Bolts and gusts have a moving front. Frost, growth and
				# lightning leave a short live channel along the entire ray.
				var tail := old if element in [Element.FIRE,Element.WIND] else start
				if tail != point: from = Geometry3D.get_closest_point_to_segment(pos,tail,point)
				if pos.distance_to(from) > radius(age): continue
			Form.LINK:
				if target and id != target: continue
				var offset := pos-point
				if absf(offset.y) > 1.65 or Vector2(offset.x,offset.z).length() > radius(age): continue
			Form.RING:
				var offset := pos-point
				if absf(offset.y) > 2.2 or Vector2(offset.x,offset.z).length() > radius(age): continue
		if not clear.call(from,pos): continue
		hits.append(id)
		contacts.append(id)
		if form == Form.LINK or hits.size() == MAX_HITS: break
	if form == Form.FLOW and hits.size() == contacts.size() and age <= arrival:
		landed = age == arrival or not contacts.is_empty()
	return contacts
