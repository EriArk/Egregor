# SPDX-License-Identifier: GPL-3.0-or-later
extends "anatomy.gd"
## One visual owner per already authenticated actor. Does not select a slot,
## advance Action, poll input, send anything or infer hits from the animation.
const Loadout = preload("../armory/loadout.gd")
const Catalog = preload("../armory/catalog.gd")
const Gesture = preload("gesture.gd")
const Harness = preload("harness.gd")
const WirePose = preload("projection.gd")
const Eye = preload("first_person.gd")
const INVALID := Transform3D(Basis.IDENTITY, Vector3.INF)
var _root: Node3D
var _eye: Eye
var _models := {}
var _kit_key := 0
var _session := -1
var _held := {}
var _last_move := {}
var _last_swing := -1
var _frames := {}
var _trace := {}
var _packet := []
var _lift := 0.
var _aim := 0.
var _spring := 0.
var _speed := 0.
var _flash := -1.
var _cycle := .22
var _throw := {}
var _last_palms := {}
var _transfer := {}
var _last_family := ""
var _observing := false


func bind(skeleton: Skeleton3D, behavior: Behavior) -> bool:
	unbind()
	if not _attach(skeleton, behavior):
		_detach()
		return false
	_root = Node3D.new()
	_root.name = "ArmoryStance"
	# Sibling of the imported skin so dress()/undress() never collect weapon
	# meshes as clothing. Inherit the presenter's visibility and physics space.
	var parent: Node3D = behavior.avatar if is_instance_valid(behavior.avatar) else skeleton
	parent.add_child(_root)
	return true


func _clear_motion() -> void:
	_spring = 0.
	_speed = 0.
	_flash = -1.
	_throw = {}
	_last_move = {}
	_last_swing = -1


func stow() -> void:
	begin_frame()
	_frames = {}
	_trace = {}
	_packet = []
	_held = {}
	_last_palms = {}
	_transfer = {}
	_last_family = ""
	_lift = 0.
	_aim = 0.
	_clear_motion()
	if is_instance_valid(_eye):
		_eye.free()
	_eye = null
	if is_instance_valid(_root):
		for label: String in _models.keys():
			Harness.discard(_models, label)
		_root.hide()
	else:
		_models.clear()


func unbind() -> void:
	stow()
	if is_instance_valid(_root):
		_root.free()
	_root = null
	_kit_key = 0
	_session = -1
	_observing = false
	_detach()


func actual() -> Dictionary:
	if not is_instance_valid(_rig) or not _rig.is_inside_tree() or not is_instance_valid(_root):
		return {}
	return _frames.duplicate()


func frame(event: Dictionary) -> Transform3D:
	# A flight uses its retained launch frame, never the actor's next pose.
	if _observing or _frames.is_empty() or not is_instance_valid(_rig) or not _rig.is_inside_tree():
		return INVALID
	if _trace.is_empty() or event.get("kind") != _trace.kind or event.get("id") != _trace.id \
			or event.get("sku", "") != _frames.sku or event.get("swing", -1) != _trace.swing:
		return INVALID
	if not _trace.tickets.has(_ticket(event)):
		return INVALID
	match event.get("kind", ""):
		"shot": return _frames.muzzle
		"sweep": return _frames.melee
	return INVALID


static func _ticket(event: Dictionary) -> int:
	var token: int = event.get("token", 0)
	return token if token > 0 else -int(event.get("path", 0))


func project() -> Array:
	return _packet.duplicate() if not _observing and is_instance_valid(_rig) and _rig.is_inside_tree() else []


static func valid(packet: Variant) -> bool:
	return not WirePose.read(packet).is_empty()


func _ready_for(dt: float, forward: Vector3, up: Vector3) -> bool:
	begin_frame()
	_frames = {}
	_trace = {}
	_packet = []
	if not is_instance_valid(_rig) or not _rig.is_inside_tree() or not is_instance_valid(_root) \
			or _ik.rig != _rig or not is_finite(dt) or dt < 0. or not forward.is_finite() or not up.is_finite() \
			or forward.length_squared() < .000001 or up.length_squared() < .000001 \
			or absf(_rig.global_basis.determinant()) < .000001:
		stow()
		return false
	return true


func observe(dt: float, packet: Variant, forward: Vector3, up: Vector3) -> bool:
	if not _ready_for(dt, forward, up):
		return false
	var pose := WirePose.read(packet)
	if pose.is_empty() or not _observing:
		stow()
	_observing = true
	if pose.is_empty():
		return false
	# The packet is an absolute sample. Repeating a snapshot cannot retrigger
	# a shot, spend a cartridge, accumulate recoil or drive a local trace.
	var beat: Dictionary = pose.beat
	var item := {} if beat.is_empty() else {"sku":beat.sku}
	return _render(item, beat, pose.rack, forward, up.normalized(), {"carry":pose.carry}, [])


func _spring_step(dt: float, events: Array, item: Dictionary, state: Dictionary) -> void:
	# Closed form of a damped oscillator. Pellets share a single impulse.
	var decay := exp(-18. * dt)
	var phase := 23. * dt
	var v := (_speed + 18. * _spring) / 23.
	var next := decay * (_spring * cos(phase) + v * sin(phase))
	_speed = decay * 23. * (v * cos(phase) - _spring * sin(phase)) - 18. * next
	_spring = next
	if _flash >= 0.:
		_flash += dt / _cycle
		if _flash >= 1. or state.phase in ["reload", "charge", "stagger"]:
			_flash = -1.
	for e: Dictionary in events:
		if e.get("id") != item.id:
			continue
		if e.kind == "shot" and e.pellet == 0:
			_flash = 0.
			_cycle = clampf(float(_last_move.get("duration", .31)) * .69, .09, .53)
			_speed = minf(57., _speed + 11. * e.recoil)
		elif e.kind in ["reload", "stop"]:
			_flash = -1.


func _change(dt: float, kit: Loadout, item: Dictionary, move: Dictionary, contact: bool) -> Dictionary:
	# Keep the outgoing model attached during lowering. New input replaces
	# only the pending draw. Commit the new contact by its actual release.
	var prepare: float = move.get("windup", .39)
	if _held.get("id", "") != item.id:
		if not _held.is_empty() and not contact:
			var previous := kit.item(_held.id)
			_lift = maxf(0., _lift - dt / clampf(prepare * .30, .014, .11))
			if _lift > 0. and not previous.is_empty() and not previous.on_wall:
				return previous
		_clear_motion()
		_lift = 0.
	_held = item
	_lift = 1. if contact else minf(1., _lift + dt / clampf(prepare * .63, .024, .19))
	return item


func _at_contact(state: Dictionary, e: Dictionary, item: Dictionary) -> Dictionary:
	# advance() may cross both contact and ready/return/chain in one step.
	# Present the crossed weapon for this tick so trace sees the right palm.
	var sample := state.duplicate()
	var move: Dictionary = state.move
	if state.swing != e.swing or move.is_empty():
		if _last_swing == e.swing and not _last_move.is_empty():
			move = _last_move
		else:
			var profile := Catalog.profile(item.sku)
			var command: String = e.effect
			if command == profile.primary:
				command = "primary"
			elif command == profile.alt:
				command = "alt"
			elif command == "breaker":
				command = "heavy"
			elif command == "fall":
				command = "plunge"
			move = Catalog.move(item.sku, command, e.step, 0., item.mods)
		sample.swing = e.swing
		sample.move = move
		sample.quick = false
	if not move.is_empty():
		sample.phase = "active"
		sample.elapsed = move.windup + move.active * e.get("end", 0.)
	return sample


func update(dt: float, kit: Loadout, state: Dictionary, events: Array, forward: Vector3,
		up: Vector3, options: Dictionary = {}) -> bool:
	if not _ready_for(dt, forward, up):
		return false
	if kit == null or kit.hand().is_empty():
		stow()
		return false
	if _observing or _kit_key != kit.get_instance_id() or _session != kit.session():
		stow()
		_observing = false
		_kit_key = kit.get_instance_id()
		_session = kit.session()
	var item := kit.current()
	var contact := false
	for e: Dictionary in events:
		if e.kind not in ["shot", "sweep"]:
			continue
		if not contact:
			var crossed := kit.item(e.id)
			if crossed.is_empty() or crossed.sku != e.sku or crossed.on_wall:
				continue
			item = crossed
			state = _at_contact(state, e, item)
			_trace = {"kind":e.kind, "id":e.id, "swing":e.swing, "tickets":{}}
			contact = true
		if e.id == _trace.id and e.swing == _trace.swing:
			_trace.tickets[_ticket(e)] = true
	var beat := {}
	if item.is_empty() or not Gesture.Art.supports(item.sku) or item.on_wall \
			or (item.sku == "hands" and state.move.is_empty()):
		_held = {}
		_lift = 0.
		_clear_motion()
		item = {}
	else:
		var id: String = item.id
		item = _change(dt, kit, item, state.move, contact or state.phase == "active")
		if item.id != id:
			state = {"phase":"idle", "move":{}, "swing":-1, "charge":0., "quick":false}
		if not state.move.is_empty():
			_last_move = state.move
			_last_swing = state.swing
		_spring_step(dt, events, item, state)
		var capacity := Catalog.profile(item.sku).capacity
		var level := float(item.ammo) / capacity if capacity > 0 else 1.
		_aim = move_toward(_aim, 1. if options.get("aiming", false) else 0., dt * 9.)
		beat = {"sku":item.sku, "move":state.move, "phase":state.phase, "t":Gesture.phase_time(state),
			"aim":_aim, "shoulder":clampf(options.get("side", 1.), -1., 1.), "quick":state.quick,
			"charge":clampf(state.charge, 0., 1.), "raise_weight":smoothstep(0., 1., _lift),
			"kick":0. if contact else clampf(_spring, 0., 1.), "fire":_flash, "level":level,
			"heat":clampf(item.heat * .01, 0., 1.)}
	if beat.get("sku") == "chakram" and beat.move.get("mode") == "return":
		for e: Dictionary in events:
			if e.kind == "flight" and e.swing == _last_swing:
				beat.distance = clampf(e.end / e.reach, 0., 1.)
	var carry: bool = options.get("carry", true)
	var rack := Harness.carried(kit, item) if carry else {}
	_packet = WirePose.pack(beat, rack, carry)
	return _render(item, beat, rack, forward, up.normalized(), options, events)


## Account for the physical bore above/beside the grip, including the rotating
## LMG. A point behind the muzzle is an obstruction, never a reason to aim back.
static func _converge(plan: Dictionary, local_tip: Vector3, target: Vector3) -> void:
	var grip: Transform3D = plan.grip
	var ray := target - grip.origin
	if (target - grip * local_tip).dot(-grip.basis.z) < .015:
		return
	var depth := ray.length_squared() - local_tip.x * local_tip.x - local_tip.y * local_tip.y
	if depth <= 0.:
		return
	var bore := grip.basis * Vector3(local_tip.x, local_tip.y, -sqrt(depth))
	var relative: Transform3D = grip.affine_inverse() * plan.other
	grip.basis = Basis(Quaternion(bore.normalized(), ray.normalized())) * grip.basis
	plan.grip = grip
	if plan.linked:
		plan.other = grip * relative


func _carry(held: Dictionary, rack: Dictionary, size: float, visible: bool) -> Transform3D:
	var flip := Basis(Vector3.UP, PI)
	var hip := Transform3D(_bone_axes(_ik.bones.pelvis) * flip, _point("pelvis"))
	var back := Transform3D(_bone_axes(_ik.bones.chest) * flip, _point("chest").lerp(hip.origin, .28))
	return Harness.dress(_root, _models, rack, held, hip, back, size, visible, _rig.global_transform.orthonormalized())


func _handover(beat: Dictionary, plan: Dictionary, anchor: Transform3D) -> void:
	# A new grip starts at the end of the previous lowering path, in the
	# moving shoulder frame. Never filter the live attack or the next step.
	if beat.sku != _last_family:
		_transfer = _last_palms.duplicate()
		_last_family = beat.sku
	if beat.raise_weight >= .62:
		_transfer = {}
	if _transfer.is_empty():
		return
	var progress := smoothstep(0., .62, beat.raise_weight)
	var other_side := "L" if plan.side == "R" else "R"
	var primary: Transform3D = plan.grip
	var other: Transform3D = plan.other
	var previous_lead: Vector3 = anchor * _transfer[plan.side]
	var previous_other: Vector3 = anchor * _transfer[other_side]
	primary.origin = previous_lead.lerp(primary.origin, progress)
	other.origin = previous_other.lerp(other.origin, progress)
	plan.grip = primary
	plan.other = other


func _render(item: Dictionary, beat: Dictionary, rack: Dictionary, forward: Vector3, up: Vector3,
		options: Dictionary, events: Array) -> bool:
	var camera := options.get("camera") as Camera3D
	var eye := is_instance_valid(camera) and camera.is_inside_tree()
	_root.visible = not eye
	if is_instance_valid(_eye):
		_eye.hide()
	var size := _size()
	var carry: bool = options.get("carry", true)
	if beat.is_empty():
		if is_instance_valid(_eye):
			_eye.free()
		_eye = null
		_throw = {}
		_last_palms = {}
		_transfer = {}
		_last_family = ""
		Harness.discard(_models, "Primary")
		Harness.discard(_models, "Partner")
		_carry({}, rack, size, carry)
		return false
	var view := _view(forward, up)
	var right := view.x.slide(up).normalized()
	var flat := Basis(right, up, right.cross(up))
	_capture()
	var torso := Gesture.torso(beat)
	_look(view, flat, torso.x, torso.y, beat.raise_weight)
	var dock := _carry(item, rack, size, carry)
	var head: String = beat.move.get("effect", "")
	if head not in ["thread", "beacon"]:
		head = "standard"
	var lead := Gesture.side(beat)
	var main := Harness.ensure(_root, _models, "Primary", item, "hand", lead, head)
	Gesture.motion(main, beat)
	var anchor := Transform3D(flat, _center())
	var plan := Gesture.plan(beat, main, anchor.origin, size, view, flat, dock)
	_handover(beat, plan, anchor)
	var target: Vector3 = options.get("target", Vector3.INF)
	var converge: bool = target.is_finite() and beat.sku in Gesture.READY and beat.raise_weight >= .999 \
			and beat.phase != "reload" and beat.kick < .001 and (beat.phase == "active" or beat.aim >= .99)
	var marker := main.get_node("Tip") as Marker3D
	if converge:
		_converge(plan, marker.position, target)
	_solve(plan, flat)
	if converge:
		# Fitting a short support arm can shift the grip. Re-orient around its
		# measured position, then refit the off-hand to the corrected marker.
		var aim: Vector3 = target - plan.grip * marker.position
		if aim.normalized().dot(-plan.grip.basis.z) < .999999:
			_converge(plan, marker.position, target)
			_solve(plan, flat)
	_finish_pose()
	_last_palms[lead] = anchor.affine_inverse() * plan.grip.origin
	_last_palms["L" if lead == "R" else "R"] = anchor.affine_inverse() * plan.other.origin
	main.global_transform = plan.grip
	main.show()
	var support := main.get_node("Support") as Marker3D
	if beat.sku in Gesture.Gear.PAIRS:
		var second := Harness.ensure(_root, _models, "Partner", item, "hand", "L" if lead == "R" else "R")
		Gesture.motion(second, beat, true)
		second.global_transform = plan.other
		support = second.get_node("Grip") as Marker3D
	else:
		Harness.discard(_models, "Partner")
	var grip := (main.get_node("Grip") as Marker3D).global_transform.orthonormalized()
	var tip := marker.global_transform.orthonormalized()
	var edge := (main.get_node("Edge") as Marker3D).global_transform.orthonormalized()
	_frames = {"sku":beat.sku, "lead":lead, "grip":grip, "other":plan.other,
		"support":support.global_transform.orthonormalized(), "tip":tip, "edge":edge,
		"muzzle":Transform3D(view, tip.origin) if beat.sku == "chakram" else tip,
		"melee":Transform3D(view, grip.origin), "raise_weight":beat.raise_weight,
		"kick":beat.kick, "visual_tip":tip.origin}
	var away := _returning(main, beat, events)
	if eye:
		if not is_instance_valid(_eye) or _eye.get_parent() != camera:
			if is_instance_valid(_eye):
				_eye.free()
			_eye = Eye.new()
			_eye.name = "ArmorySight"
			camera.add_child(_eye)
		_frames.visual_tip = _eye.place(camera, item, beat, plan, view, head, away)
		if away:
			_eye.show_throw(main.global_transform)
	if away:
		_frames.visual_tip = marker.global_position
	return true


func _returning(model: Node3D, beat: Dictionary, events: Array) -> bool:
	if beat.sku != "chakram" or beat.move.get("mode", "") != "return":
		_throw = {}
		return false
	# Only follow displacements from Action. An interrupted flight, a wall
	# or a returned ring must not leave a detached object in the world.
	if _observing:
		# Public range fraction only. The observer has no flight path ID or
		# world target, and cannot create a contact by displaying the ring.
		if beat.distance <= 0.:
			_throw = {}
			return false
		if _throw.is_empty():
			_throw = {"frame":_frames.muzzle}
		var start: Transform3D = _throw.frame
		var meters: float = beat.move.reach * beat.distance
		model.global_transform = Transform3D(start.basis * Basis(Vector3.RIGHT, meters * 2.7),
			start * Vector3(0., 0., -meters))
		return true
	var moved := false
	for e: Dictionary in events:
		if e.sku != "chakram" or e.swing != _last_swing:
			continue
		if e.kind == "shot":
			var axis: Transform3D = _frames.muzzle
			axis.basis *= Basis(Vector3.UP, -deg_to_rad(e.offset.x)) * Basis(Vector3.RIGHT, deg_to_rad(e.offset.y))
			_throw = {"path":e.path, "frame":axis}
		elif e.kind == "flight" and _throw.get("path", -1) == e.path:
			var frame_at: Transform3D = _throw.frame
			model.global_transform = Transform3D(frame_at.basis * Basis(Vector3.RIGHT, e.end * 2.7), frame_at * e.to)
			moved = e.end > .001
	if not moved:
		model.global_transform = _frames.grip
		_throw = {}
	return moved
