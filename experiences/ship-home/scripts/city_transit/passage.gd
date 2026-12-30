# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same Walker rides an induction pallet through a real well in the
## floor. No reparent, alternate avatar, permanent flag or input handler.
const Line = preload("line.gd")
const Person = preload("../threshold_life/people/actor.gd")
const UP := Vector3.UP
const RIM := 1.06
const FOOT := .043
const TIME := 3.08
const LOCK := &"city_transit_passage"
enum { FREE, ASCEND, ABOARD, DESCEND }

var mode := FREE
var car := -1
var station := -1
var through := false
var missed := 0
var height := 0.
var hatch := 0.
var guard := 0.
var carrier := Transform3D.IDENTITY
var _walker
var _actor := ""
var _shore: Node3D
var _layer := 0
var _from := Vector3.ZERO
var _support := Vector3.INF
var _origin := Vector3.INF
var _last := Vector3.INF
var _safe := Vector3.INF
var _elapsed := 0.
var _view := Vector2.ZERO
var _prior := {}
var _shaft := CylinderShape3D.new()

func _init() -> void:
	_shaft.radius = .99

static func ready(w) -> bool:
	if not is_instance_valid(w) or not w.is_inside_tree() or w.is_queued_for_deletion():
		return false
	return w.can_explore() and w.is_on_floor() and w.get_floor_normal().y > .94 \
		and w.up_direction.y > .99 and absf(w.velocity.y) < .6 and not w.require_neutral \
		and not w.gear_open and not w.pad_overlay and not w.lift_view and not w.motor.crouched \
		and not w.helm_transfer.active and not w.transfer.active and w.parkour.mode == "" \
		and not w.has_meta(LOCK) and (not w.school_suit or not w.school_suit.guided()) \
		and w.vitals.health > 0. and is_instance_valid(w.camera) and w.camera.current \
		and is_instance_valid(w.pivot) and is_instance_valid(w.arm) and is_instance_valid(w.visual) \
		and is_instance_valid(w.sight)

static func on_pad(p: Vector3, centre: Vector3) -> bool:
	var d := p-centre
	return absf(d.y) <= .105 and d.x*d.x+d.z*d.z <= RIM*RIM

# Check support on the walk layer only. A resident cannot be a floor.
static func _supported(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, at: Vector3) -> bool:
	for side: Vector3 in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		ray.from = at+side*.24+UP*.19
		ray.to = ray.from-UP*.35
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < .94 or absf(hit.position.y-at.y) > .095:
			return false
	return true

# Check the actual walk layer on the action edge and again before lowering.
# A bridge, roof, parked object or missing slab isn't a boarding surface.
func clear(shore: Node3D, layer: int, row: Dictionary, w) -> bool:
	if not is_instance_valid(shore) or not shore.is_inside_tree() or not is_instance_valid(w):
		return false
	var at := shore.to_global(row.point)
	var space := shore.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at,at,layer,[w.get_rid()])
	if not _supported(space,ray,at):
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	var span: float = row.dock.y-row.point.y+1.57
	if not is_equal_approx(_shaft.height,span):
		_shaft.height = span
	query.shape = _shaft
	query.transform = Transform3D(Basis.IDENTITY,at+UP*(.11+_shaft.height*.5))
	query.exclude = [w.get_rid()]
	query.collision_mask = layer | Person.PERSON_LAYER
	return space.intersect_shape(query,1).is_empty()

func owned(w, actor: String) -> bool:
	return is_instance_valid(_walker) and is_same(w,_walker) and actor == _actor \
		and _walker.is_inside_tree() and not _walker.is_queued_for_deletion() \
		and _walker.get_meta(LOCK,0) == get_instance_id() and _walker.stationary and _walker.lift_view \
		and not _walker.seated and is_instance_valid(_prior.visual) and _walker.visual == _prior.visual \
		and _walker.avatar_owner == _prior.owner and is_instance_valid(_walker.pivot) \
		and is_instance_valid(_walker.arm) and is_instance_valid(_walker.camera) \
		and _walker.pivot == _prior.head and _walker.arm == _prior.boom \
		and _walker.camera == _prior.lens and _at_last_pose()

func _at_last_pose() -> bool:
	# If another mode has already moved the same body, never drag it back.
	var p: Vector3 = _walker.global_position
	if p.distance_squared_to(_last) < .04:
		return true
	return is_instance_valid(_shore) and _shore.is_inside_tree() \
		and _shore.to_local(p).distance_squared_to(carrier.origin) < .04

func begin(shore: Node3D, layer: int, line: Line, index: int, w, actor: String) -> bool:
	var slot := line.docked(index)
	if mode != FREE or slot < 0 or actor.is_empty() or not ready(w):
		return false
	var row: Dictionary = line.stops[index]
	var local := shore.to_local(w.global_position)
	if not on_pad(local,row.point) or not clear(shore,layer,row,w):
		return false
	_shore = shore
	_layer = layer
	_walker = w
	_actor = actor
	station = index
	car = slot
	through = false
	missed = 0
	_elapsed = 0.
	_from = local
	_support = row.point + UP*FOOT
	_origin = _support
	_safe = shore.to_global(_support)
	_last = w.global_position
	_prior = {"visual":w.visual, "visible":w.visual.visible, "owner":w.avatar_owner,
		"head":w.pivot, "boom":w.arm, "lens":w.camera,
		"pivot":w.pivot.transform, "arm":w.arm.position, "length":w.arm.spring_length,
		"near":w.camera.near, "h":w.camera.h_offset, "v":w.camera.v_offset,
		"hand":w.sight.visible, "first":w.sight.active}
	mode = ASCEND
	w.set_meta(LOCK,get_instance_id())
	w.tree_exiting.connect(release,CONNECT_ONE_SHOT)
	w.stationary = true
	w.lift_view = true
	w.is_moving = false
	w.velocity = Vector3.ZERO
	w.attend(null)
	w.sight.hide()
	if is_instance_valid(w.motion):
		w.motion.pose_at_rest()
	var axis: Basis = shore.global_basis * line.cars[car].frame.basis
	var look_x: float = (-w.pivot.global_basis.z).dot(axis.x)
	_view = Vector2(-1.25 if look_x >= 0. else 1.25, -.14)
	_pose(line.cars[car],row)
	return true

func look(amount: Vector2) -> void:
	if mode == FREE or not amount.is_finite():
		return
	_view.x = wrapf(_view.x-amount.x,-PI,PI)
	_view.y = clampf(_view.y-amount.y,-.88,.56)

# A cancelled ride may have lost its original landing to a pedestrian.
# Check the whole footprint and sweep back to the centre against solid walls.
func _landing(mark: Vector3) -> Vector3:
	var space := _shore.get_world_3d().direct_space_state
	var centre := _shore.to_global(mark-UP*FOOT)
	var ray := PhysicsRayQueryParameters3D.create(centre,centre,_layer,[_walker.get_rid()])
	var body := CylinderShape3D.new()
	body.radius = .27
	body.height = 1.32
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = body
	probe.exclude = ray.exclude
	for i in 9:
		var step := Vector3.ZERO if i == 0 else Vector3.RIGHT.rotated(UP,i*PI/4.)*.69
		var at := centre + _shore.global_basis*step
		probe.transform = Transform3D(Basis.IDENTITY,at+UP*(body.height*.5+FOOT))
		probe.motion = Vector3.ZERO
		probe.collision_mask = _layer | Person.PERSON_LAYER
		if not space.intersect_shape(probe,1).is_empty():
			continue
		if i > 0:
			probe.motion = centre-at
			probe.collision_mask = _layer
			var sweep := space.cast_motion(probe)
			if sweep.is_empty() or sweep[0] < 1.:
				continue
		if _supported(space,ray,at):
			return at+UP*FOOT
	return Vector3.INF

func safe_point() -> Vector3:
	if mode == FREE:
		return Vector3.INF
	if not is_instance_valid(_shore) or not _shore.is_inside_tree() or not is_instance_valid(_walker):
		return _safe
	var point := _landing(_support)
	if not point.is_finite() and _support != _origin:
		point = _landing(_origin)
	return point

func advance(line: Line, dt: float) -> void:
	var run := line.cars[car]
	var row: Dictionary = line.stops[run.stop]
	if mode == ASCEND:
		_elapsed += dt
		if _elapsed >= TIME:
			mode = ABOARD
	elif mode == ABOARD and station != run.stop:
		station = run.stop
		if clear(_shore,_layer,row,_walker):
			_support = row.point + UP*FOOT
			if through:
				missed = 0
			else:
				mode = DESCEND
				_elapsed = TIME-run.age
		else:
			missed += 1
		through = false
	elif mode == DESCEND:
		# The doors stay docked longer than a full down/up stroke. Reverse
		# from the last safe pose, without recalling a car or moving the clock.
		if not clear(_shore,_layer,row,_walker):
			mode = ASCEND
			_from = carrier.origin
			missed += 1
		else:
			_elapsed = TIME - run.age
			if _elapsed <= 0.:
				release()
				return
	if missed >= line.stops.size() and mode == ABOARD and not run.moving and safe_point().is_finite():
		release()
		return
	_pose(run,row)

func _pose(run: Line.Run, row: Dictionary) -> void:
	var t := TIME if mode == ABOARD else clampf(_elapsed,0.,TIME)
	height = smoothstep(.55,2.56,t)
	hatch = smoothstep(.01,.49,t)*(1.-smoothstep(2.61,3.06,t))
	guard = smoothstep(.22,.65,t)*(1.-smoothstep(2.54,2.98,t))
	carrier = run.frame.translated_local(UP*FOOT)
	if mode != ABOARD:
		carrier.origin = row.point.lerp(row.dock,height)+UP*FOOT
	var foot := carrier.origin
	if mode == ASCEND:
		foot = _from.lerp(foot,smoothstep(.0,.49,t))
	_last = _shore.to_global(foot)
	_safe = _shore.to_global(_support)
	_walker.global_position = _last
	# Use the same first-person transition as the deck lift. The arm has
	# retracted before even the tallest ear reaches the inner seal.
	var inside := smoothstep(0.,.52,t)
	var yaw: float = (_shore.global_basis*run.frame.basis).get_euler().y + _view.x
	var eye := Transform3D(_walker.global_basis.inverse()*Basis.from_euler(Vector3(_view.y,yaw,0.)), UP*1.15)
	var start: Transform3D = _prior.pivot
	var arm: Vector3 = _prior.arm
	_walker.pivot.transform = start.interpolate_with(eye,inside)
	_walker.arm.position = arm.lerp(Vector3.ZERO,inside)
	_walker.arm.spring_length = lerpf(_prior.length,.001,inside)
	_walker.camera.near = lerpf(_prior.near,.11,inside)
	_walker.camera.h_offset = _prior.h*(1.-inside)
	_walker.camera.v_offset = _prior.v*(1.-inside)
	_walker.visual.visible = _prior.visible and not _prior.first and inside < .64

func release() -> void:
	if mode == FREE:
		return
	var w = _walker
	var safe := safe_point()
	mode = FREE
	if is_instance_valid(w):
		if w.tree_exiting.is_connected(release):
			w.tree_exiting.disconnect(release)
		if w.get_meta(LOCK,0) == get_instance_id():
			w.remove_meta(LOCK)
			if w.is_inside_tree() and not w.seated and _at_last_pose() and safe.is_finite():
				w.global_position = safe
				w.velocity = Vector3.ZERO
				w.reset_physics_interpolation()
			if is_instance_valid(w.pivot) and w.pivot == _prior.head:
				w.pivot.transform = _prior.pivot
			if is_instance_valid(w.arm) and w.arm == _prior.boom:
				w.arm.position = _prior.arm
				w.arm.spring_length = _prior.length
			if is_instance_valid(w.camera) and w.camera == _prior.lens:
				w.camera.near = _prior.near
				w.camera.h_offset = _prior.h
				w.camera.v_offset = _prior.v
			if is_instance_valid(_prior.visual) and w.visual == _prior.visual:
				w.visual.visible = _prior.visible
				if is_instance_valid(w.sight):
					w.sight.visible = _prior.hand
			w.lift_view = false
			w.stationary = false
			w.require_neutral = true
	_walker = null
	_shore = null
	_prior.clear()
	_actor = ""
	car = -1
	station = -1
	through = false
	missed = 0
	height = 0.
	hatch = 0.
	guard = 0.
