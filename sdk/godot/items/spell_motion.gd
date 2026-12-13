# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Cast in one local space at 20 Hz. The caller owns resource checks, line of
## sight and consequences. Neither aim nor the list of victims is re-acquired.
enum Form { FLOW, LINK, RING }
const Fields = preload("spell_elements.gd")
const Element = Fields.Kind
const FORMS := ["Flow", "Link", "Ring"]
const ELEMENTS := Fields.BASE
const STEP := .05
const MAX_HOLD := 1.15
const ARM := 10 # Half a second to break a link after contact.
const MAX_HITS := 3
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

func radius(at: float) -> float:
	if form == Form.LINK: return 1.45
	if form == Form.FLOW: return .76
	return extent(form, charge) * clampf((at - arrival) / 15., 0., 1.)

func duration() -> int:
	if form == Form.FLOW: return arrival
	return arrival + (roundi(extent(form, charge) / STEP) if form == Form.LINK else 15)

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
	if done or hits.size() >= MAX_HITS: return contacts
	age += 1
	var old := point
	if age <= arrival:
		point = start.lerp(end, float(age) / arrival)
		if not clear.call(old, point):
			done = true
			return contacts
	if age < arrival and form != Form.FLOW: return contacts
	if form == Form.LINK:
		if target:
			var goal: Vector3 = actors.get(target, Vector3.INF)
			if not goal.is_finite() or point.distance_to(goal) > BREAK_GAP or end.distance_to(goal) > LEASH or not clear.call(end, goal):
				done = true
				return contacts
			point = point.move_toward(goal, 3. * STEP)
		if age - arrival < ARM: return contacts
	# Derived from existing tick and hit history, including after host handoff.
	landed = (form == Form.LINK and age == arrival+ARM) or (form == Form.RING and age == arrival)
	done = age >= duration()
	for id in actors:
		if id in hits: continue
		var pos: Vector3 = actors[id]
		var from := point
		if form == Form.FLOW and old != point:
			from = Geometry3D.get_closest_point_to_segment(pos, old, point)
		var distance := pos.distance_to(from)
		if form == Form.RING:
			if distance > radius(age) + .33 or distance < radius(age - 1) - .33: continue
		elif distance > radius(age): continue
		if not clear.call(from, pos): continue
		hits.append(id)
		contacts.append(id)
		if hits.size() == MAX_HITS:
			done = true
			break
	if form == Form.FLOW and hits.size() == contacts.size() and (done or not contacts.is_empty()):
		landed = true
	return contacts
