# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Threshold's visual shift. Read the region clock and the actual manifest.
## No ownership, lesson, network, input, camera or speech decisions live here.
const Cast = preload("roster.gd")
const Rounds = preload("rounds.gd")
const Walk = preload("walk.gd")
const Shift = preload("shift.gd")
const Body = preload("people/actor.gd")
const Passing = preload("people/passing.gd")
const Wanderer = preload("resident.gd")
const Visitor = preload("people/visitor.gd")
const Wardrobe = preload("people/company_art.gd")
const Service = preload("../passenger_service.gd")
const Dispatch = preload("../city_transit/commute/dispatch.gd")
const Walls = preload("../nearshore_arch/walls.gd")
const VISIBLE := 12
const NEAR := 4
const QUIET_VISIBLE := 8
const QUIET_NEAR := 3
const CITY_VISIBLE := 6
const QUIET_CITY := 4
const LIMIT := 32.
const FIRST := 14.
const INTERVAL := 156.
const ARRIVALS := ["reed", "cinder"]

# Resident.setup selects the named academy costume by ID. A colleague
# instead wears a combination of the same fitted parts, with their own
# identity all the way through the rig, face, gait and activity bindings.
class Colleague extends Wanderer:
	func setup(person: Dictionary, art: Art) -> void:
		look = Cast.appearance(person.id)
		identify(person,HEIGHT * float(look.size))
		cadence = look.tempo
		visual = art.present(self,look)
		rig = visual.get_node("Skeleton3D") as Skeleton3D
		player = visual.animation_player
		_ik.bind(rig)
		_duties.bind(_ik,role)
		_stride = art.clips.walk_speed * visual.scale.y
		_shadow = rig.get_node("Trainer_Body") as MeshInstance3D
		_kit = rig.get_node("DutyKit") as MeshInstance3D
		_blink = 1.3 + fposmod(phase,3.8)
		_express = look.expression

class Member:
	var person: Dictionary
	var route: Walk
	var shift: Shift
	var dispatch: Dispatch
	var asleep_until := -INF
	var last_eye := Vector3.INF
	var body: Body
	var delay := 0.
	var distance := INF
	var priority := INF
	var turn := -1
	var offset := Vector3.ZERO
	var waiting := false

	func _init(spec: Dictionary, path: Walk) -> void:
		person = spec
		route = path

	func speaking() -> bool:
		return is_instance_valid(body) and body.listening

	func shown() -> bool:
		return is_instance_valid(body) and body.visible

	func _notification(what: int) -> void:
		# Named rigs sleep off-tree. The island owns only the ones on stage.
		if what == NOTIFICATION_PREDELETE and is_instance_valid(body) and not body.get_parent():
			body.free()

var rounds: Rounds
var _root: Node3D
var _world
var _members: Dictionary[String, Member] = {}
var _visible: Array[Member] = []
var _at_work: Dictionary[String, Vector3] = {}
var _visitor: Member
var _last := -1.
var _helping := false
var _graduate := false
var _arrival := ""
var _mat: Member
var _library: Wardrobe
var _passing := Passing.new()

# Optional loading step for the shore builder. Normal mount/tick needs no
# additional calls. Nothing from the current pilot is needed to warm the art.
func warm(parent: Node3D) -> bool:
	if not _library:
		_library = Wardrobe.new()
	return _library.prepare(parent)

func mount(parent: Node3D, _art, trail, world) -> void:
	var prepared := _library
	unmount()
	_library = prepared
	_world = world
	_root = Node3D.new()
	_root.name = "ThresholdLife"
	_root.tree_exiting.connect(_passing.release)
	parent.add_child(_root)
	rounds = Rounds.new()
	rounds.build(trail)
	for id: String in rounds.paths:
		_members[id] = Member.new(Cast.local(id), rounds.paths[id])
	for id: String in rounds.shifts:
		var shift: Shift = rounds.shifts[id]
		var member := Member.new(Cast.local(id), shift.blocks[0])
		member.shift = shift
		_members[id] = member

# Optional, once per mounted island. No line, or a different island's
# timetable, leaves the complete original pedestrian shift in place.
func bind_tram(tram: Dispatch.Transit) -> void:
	for id: String in Dispatch.Circuit.ROUNDS:
		var member: Member = _members.get(id)
		if not member or not member.shift:
			continue
		if member.dispatch:
			if member.dispatch.active:
				_park(member)
			member.dispatch.lift.release()
			member.dispatch = null
			member.route = member.shift.blocks[0]
			member.asleep_until = -INF
		if not tram or not tram.line or not tram.service or not is_instance_valid(_root) or (
				not is_instance_valid(tram.service.root) or tram.service.root.get_parent() != _root.get_parent()):
			continue
		var job := Dispatch.new()
		if job.bind(tram,id,member.shift):
			member.dispatch = job
			member.asleep_until = -INF

func unmount() -> void:
	_passing.release()
	bind_tram(null)
	if is_instance_valid(_root):
		_root.free()
	_root = null
	_library = null
	_helping = false
	_graduate = false
	_members.clear()
	_visible.clear()
	_at_work.clear()
	_visitor = null
	_mat = null
	_arrival = ""
	_last = -1.
	rounds = null
	_world = null

func arrival(helping: bool, graduated: bool) -> void:
	_helping = helping and not graduated
	_graduate = graduated

func yard_shift(record: Dictionary, tick: int) -> void:
	if rounds:
		var rivet := rounds.paths.get("rivet") as Rounds.Shipwright
		if rivet:
			rivet.assign(record,tick)

func arrival_id() -> String:
	return _arrival

func actor(id: String) -> Node3D:
	var person: Member = _members.get(id)
	return person.body if person and person.shown() else null

# A street conversation belongs to the resident actually on this stop.
# Never create a rig for a prompt, claim a teaching post or borrow a rider.
func resident_at(id: String, place: String, actions: Array) -> Wanderer:
	var member: Member = _members.get(id)
	if not member or member.person.post or not member.person.wanderer or not member.shown():
		return null
	if member.route.place != place or member.route.action not in actions or (
			member.dispatch and member.dispatch.active):
		return null
	var body := member.body as Wanderer
	if not body or body.is_queued_for_deletion() or not body.is_visible_in_tree() or (
			body.identity != member.person.identity or body.activity != member.route.action):
		return null
	return body

func face(id: String, look_at_position: Vector3, active: bool) -> void:
	var who := actor(id) as Body
	if who:
		who.focus(look_at_position, active)

func points() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for person: Member in _visible:
		if not person.shown():
			continue
		var spec: Dictionary = person.person
		results.append({"id":spec.id, "identity":spec.identity, "role":spec.role, "post":spec.post,
				"wanderer":spec.wanderer, "actor":person.body, "position":person.body.position,
				"action":person.body.activity, "place":person.route.place})
	return results

func tick(dt: float, observer: Vector3, reduced: bool, walker: CharacterBody3D = null) -> void:
	if not is_instance_valid(_root) or not _root.is_inside_tree() or not is_finite(dt):
		return
	dt = clampf(dt, 0., .3)
	var clock: float = float(_world.now) + float(_world.fraction)
	var rewind := clock < _last
	var elapsed := 0. if _last < 0. else maxf(0., clock - _last)
	_last = clock
	_visible.clear()
	_arrival = ""
	_mat = null
	_manifest()
	var limit := 24. if reduced else LIMIT
	var count := QUIET_VISIBLE if reduced else VISIBLE
	var animated := QUIET_NEAR if reduced else NEAR
	var on_stage: bool = observer.is_finite() and _root.is_visible_in_tree()
	_passing.begin(_root,walker if on_stage else null)
	if on_stage and _library:
		_library.wardrobe_lod.begin(_root)
	for person: Member in _members.values():
		if rewind:
			person.asleep_until = -INF
		if not on_stage:
			if person.dispatch:
				person.dispatch.away()
			_park(person)
			continue
		# The ordinary 2 m/s sleeping bound cannot follow a car. Sample
		# these two routes without allocating a body outside the shortlist.
		if person.shift and not person.dispatch and clock < person.asleep_until:
			if not person.last_eye.is_finite() or observer.distance_squared_to(person.last_eye) < 9.:
				continue
		if not _sample(person, clock, elapsed, observer, reduced):
			if person.shift:
				person.asleep_until = clock + fposmod(person.shift.start + person.delay - clock, person.shift.period)
				person.last_eye = Vector3.INF
			_park(person)
			continue
		var distance := person.route.p.distance_squared_to(observer)
		var reach := limit + (2. if person.shown() else 0.)
		if distance > reach * reach and not person.speaking():
			if person.shift:
				# Even at 2 m/s, nobody outside this margin can have entered
				# view. Recheck immediately on a tram ride or camera change.
				person.last_eye = observer
				person.asleep_until = clock + clampf((sqrt(distance) - LIMIT - 3.) * .5, 0., 20.)
			_park(person)
			continue
		person.asleep_until = -INF
		person.distance = distance
		person.priority = distance * (.93 if person.shown() else 1.)
		if person.speaking():
			person.priority = -2.
		elif person.person.post and distance < 16.:
			person.priority = -1.
		_visible.append(person)
	_visible.sort_custom(_closer)
	var city_left := QUIET_CITY if reduced else CITY_VISIBLE
	var kept := 0
	for i in _visible.size():
		var member := _visible[i]
		if kept >= count or (member.shift and city_left <= 0):
			_park(member)
			continue
		if member.shift:
			city_left -= 1
		_visible[kept] = member
		kept += 1
	_visible.resize(kept)
	_at_work.clear()
	for member: Member in _visible:
		if not _passing.places.is_empty():
			# Reserve the previous footprint even for a walker staged later.
			var at := member.route.anchor() if member.person.post else Vector3.INF
			_passing.places.append(member.body.position if member.shown() else at)
		if member.shift:
			continue
		if member.route.action in ["study","practice","measure","arrive","fit","report","inspect","sketch","file"]:
			_at_work[member.route.place] = member.route.p
	var created := 0
	for i in _visible.size():
		var person: Member = _visible[i]
		var fresh := not is_instance_valid(person.body)
		if fresh:
			# Never delay a nearby contact for a distant rig.
			if (person.shift and created > 0) or (created >= 2 and person.distance > 36.) or (
					person != _visitor and not warm(_root)):
				if not _passing.places.is_empty():
					_passing.places[i+1] = Vector3.INF
				continue
		if not _passing.places.is_empty() and not _place(person,i+1,clock,elapsed,observer,reduced,rewind):
			_park(person)
			continue
		if fresh:
			if person.shift:
				person.body = Colleague.new()
			else:
				person.body = Visitor.new() if person == _visitor else Wanderer.new()
			person.body.name = "Resident_" + str(person.person.id).replace("/", "_")
			_root.add_child(person.body)
			if person == _visitor:
				(person.body as Visitor).setup(person.person)
			else:
				(person.body as Wanderer).setup(person.person,_library)
			created += 1
		elif not person.body.get_parent():
			_root.add_child(person.body)
		var detail := 1 if person.distance < 21. * 21. else 0
		if person.speaking() or (i < animated and person.distance < 13. * 13.):
			detail = 2
		_stage(person, observer, clock, dt, detail, reduced)
		person.body.force_update_transform()
		if _library and person.body.far_outfit:
			_library.wardrobe_lod.observe(person.body.far_outfit, person.body.global_position, person.speaking())
	if on_stage and _library and created == 0 and dt > 0.:
		_library.wardrobe_lod.advance()

static func _closer(a: Member, b: Member) -> bool:
	return a.priority < b.priority

func _place(member: Member, slot: int, clock: float, elapsed: float, observer: Vector3,
		reduced: bool, rewind: bool) -> bool:
	var prior := member.body.position if member.shown() else Vector3.INF
	var at := member.route.anchor()
	var job := member.dispatch
	if member.speaking() or (job and job.active and job._ride()):
		# The conversation already holds its own clock. The tram reserves
		# both ends of a transfer and cannot pause halfway through a lift.
		if not member.speaking():
			member.offset = Vector3.ZERO
			member.waiting = false
		_passing.places[slot] = at + member.offset
		return true
	var pilot := _passing.places[0]
	# A released newcomer cannot be respawned or held in mid-air. Include
	# the frame which crosses from the descent into the landing pose.
	var landing := not rewind and member.shown() and member.body.activity == "fall" \
			and member.route.action in ["fall","steady"]
	if not landing and (rewind or elapsed > .35 or prior.distance_squared_to(at + member.offset) > 1.):
		prior = Vector3.INF
	elif not landing and absf(prior.y-pilot.y) < .65 and (prior-pilot).slide(Vector3.UP).length_squared() < .4*.4:
		# Loading directly onto a visible mark is distinct from touching
		# it normally. Only the resident may take a neighbouring spot.
		prior = Vector3.INF
	var next := _passing.place(slot,member.route,prior,member.offset,elapsed,landing)
	_passing.places[slot] = next
	if not next.is_finite():
		if member.route.action == "fall":
			member.delay += member.route.age
			if _mat == member:
				_mat = null
		return false
	member.waiting = _passing.waiting
	if member.waiting and not member.person.post and not (job and job.active):
		member.delay += elapsed
		if not _sample(member,clock,0.,observer,reduced):
			return false
	member.offset = next - member.route.anchor()
	return true

static func _park(person: Member) -> void:
	person.offset = Vector3.ZERO
	person.waiting = false
	if person.dispatch:
		person.dispatch.lift.hide()
	# Preserve named actors for conversation and arrival continuity. A city
	# shift only owns a skeleton while inside the shared visible shortlist.
	if person.shift and is_instance_valid(person.body):
		person.body.free()
		person.body = null
	elif person.shown():
		person.body.park()
		person.body.get_parent().remove_child(person.body)

func _manifest() -> void:
	var row: Dictionary = Cast.ashore(_world)
	if row.is_empty() or not rounds.pier:
		if _visitor:
			# As soon as the seat belongs to the ferry there must be no
			# second traveller left on the island, even during a greeting.
			if is_instance_valid(_visitor.body):
				_visitor.body.free()
			_members.erase(_visitor.person.id)
			_visitor = null
		return
	if not _visitor:
		_visitor = Member.new(Cast.visitor(row), rounds.pier)
		_members[_visitor.person.id] = _visitor
	# At shift end ready becomes the time the return queue opened.
	_visitor.route.start = float(row.until if row.until > 0 else row.ready) - Service.SHIFT

func _sample(member: Member, clock: float, elapsed: float, observer: Vector3, reduced: bool) -> bool:
	var path := member.route
	if member.speaking() and not member.person.post:
		member.delay += elapsed
	elif member.delay > 0. and not (member.dispatch and member.dispatch.active):
		# Walk on from the actual conversation point. Recover lost time
		# during the next rest, not with a jump to another street.
		if path.action not in ["walk","fall","meal","steady"] and path.left > 1.:
			member.delay -= minf(member.delay, minf(elapsed, path.left - 1.))
	var t := clock - member.delay
	if member.shift:
		if member.dispatch:
			var job := member.dispatch
			if job.available():
				var journey := job.sample(t,observer,member.speaking() or member.waiting)
				if journey:
					member.route = journey
					return true
				member.delay += job.delay
				t -= job.delay
			elif job.active:
				job.reset()
				_park(member)
		var current := member.shift.sample(t, reduced)
		if not current:
			# Like the cafe, keep a watched homecoming at the last hall
			# table until the observer leaves. Never spawn a night crowd.
			return elapsed < 1. and member.shown() and path == member.shift.blocks[-1] and path.action == "unpack" \
					and observer.distance_squared_to(path.p) < 8.*8.
		member.route = current
		return true
	if member.person.role == "newcomer":
		var opening: float = FIRST + ARRIVALS.find(member.person.id) * INTERVAL
		if t < opening:
			return false
		var cycle := INTERVAL * ARRIVALS.size()
		var turn := floori((t - opening) / cycle)
		if member.turn != turn:
			# Never move a seated diner straight back to the portal in view.
			if turn < member.turn or not _watching_meal(member,observer):
				path.start = opening + cycle * turn
			member.turn = turn
		var finish := path.start + path.length
		if t >= finish and not _watching_meal(member,observer):
			return false
		# The last visit ends off screen. Hold the seated part, including
		# its cup, rather than freezing halfway through a rise in the aisle.
		t = minf(t,finish - Walk.RISE - 1.)
	path.sample(t, reduced)
	if path.action in ["fall","steady","thank"]:
		_mat = member
	return true

func _watching_meal(member: Member, observer: Vector3) -> bool:
	if not member.shown() or member.route.action != "meal":
		return false
	if member.speaking():
		return true
	var frame: Transform3D = rounds.rooms.cafe.affine_inverse()
	var eye := frame * observer
	if eye.y < -1.5 or eye.y > 4.5 or eye.length_squared() > 15. * 15.:
		return false
	if maxf(absf(eye.x), absf(eye.z)) <= Walls.DEPTH:
		return true
	# Test the sightline to the cushion, not the aisle in front of it.
	# Only +Z and +X have doors. Each jamb is .39 m wide.
	var inside := frame * member.body.position
	if eye.z > Walls.DEPTH:
		var x := lerpf(inside.x,eye.x,(Walls.DEPTH-inside.z)/(eye.z-inside.z))
		if absf(x) < Walls.opening(0)-.195:
			return true
	if eye.x > Walls.DEPTH:
		var z := lerpf(inside.z,eye.z,(Walls.DEPTH-inside.x)/(eye.x-inside.x))
		return absf(z) < Walls.opening(1)-.195
	return false

func _stage(member: Member, observer: Vector3, clock: float, dt: float, detail: int, reduced: bool) -> void:
	var path := member.route
	var aim := path.target
	var what := path.action
	var id: String = member.person.id
	if what == "fall" and not reduced:
		_arrival = id
	# Day consumes the welcome flag the moment Talk opens. Keep the hand
	# extended until the last answer even with the landing camera in charge.
	var duty: Member = _members.get("portal")
	var offering := _helping or (duty and duty.speaking() and duty.body.activity == "help")
	if id == "portal" and offering:
		what = "help"
		aim = observer
	elif id in ["portal", "watch"] and _mat and what != "walk":
		aim = _mat.route.p + _mat.offset
		# Ves keeps the main post. His partner covers the second landing
		# during the first rise and takes turns welcoming later arrivals.
		var main: bool = not offering and (_graduate or _mat.person.id == ARRIVALS[0])
		if (id == "portal") == main:
			what = "help" if _mat.route.action == "steady" else "greet"
		else:
			what = "salute"
	elif member.person.post and member.distance < 20.:
		aim = observer
		if fposmod(clock + member.body.phase, 29.) < 1.65:
			what = "greet"
	elif member.person.post and _at_work.has(id):
		aim = _at_work[id]
	elif member.shift and what in ["salute","rest"]:
		# A greeting during a break needs an actual colleague in sight.
		# Ignore the pilot, the working posts and the ferry manifest.
		var nearest := 4.5 * 4.5
		var peer := Vector3.INF
		for other: Member in _visible:
			if other == member or not other.shift or not other.shown():
				continue
			var offset := other.route.p - path.p
			var d := offset.length_squared()
			if d < nearest and absf(offset.y) < .45 and offset.dot(aim-path.p) > 0.:
				nearest = d
				peer = other.route.p
		if peer.is_finite():
			aim = peer
		else:
			what = "rest"
	if what == "meal" and not member.shift:
		var peer_id := "kite" if id == "folio" else "folio"
		if id in ARRIVALS:
			peer_id = ARRIVALS[1] if id == ARRIVALS[0] else ARRIVALS[0]
		var other: Member = _members.get(peer_id)
		var sharing := other and other.shown() and other.route.seat > .99 and not other.speaking()
		member.body.neighbour = other.route.p if sharing else Vector3.INF
	if member.dispatch:
		# Evaluate gait and soles in the local floor plane. Then bank the
		# complete performance with the cabin, without reparenting it.
		member.dispatch.level(member.body)
		if member.dispatch.active and not member.speaking():
			dt = minf(dt,member.dispatch.advanced)
			clock = member.dispatch.pose_clock()
	if what == "walk":
		aim += member.offset
		if member.waiting:
			what = "rest"
	member.body.stage(path, aim, what, clock, dt, detail, reduced, observer, member.offset)
	if member.dispatch:
		member.dispatch.present(member.body)
