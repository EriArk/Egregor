# SPDX-License-Identifier: GPL-3.0-or-later
@abstract
extends StaticBody3D
## The portrait excludes the speaker's own RID. A static contact follows
## the staged pose without imparting platform velocity to the walker.
const PERSON_LAYER := 1 << 20
const RADIUS := .24
const HEIGHT := 1.30
const Walk = preload("../walk.gd")
const Work = preload("shift_hands.gd")
const WardrobeLOD = preload("wardrobe_lod.gd")
var far_outfit: WardrobeLOD.Outfit
const Contact = preload("footprint.gd")
var stock: Work.Stock
var tools: Work
var footing: Contact
var rig: Skeleton3D
var player: AnimationPlayer
var identity := ""
var role := ""
var phase := 0.
var cadence := 1.
var listening := false
var activity := ""
var neighbour := Vector3.INF
var _focus := Vector3.INF
var _observer := Vector3.INF
var _detail := -1
var _elapsed := 0.
var _beat := 0.
var _speech := 0.
var _strength := 0.
var _ack := 0.
var _seated := false
var _clip := &""
var _height := HEIGHT
var _shape := CapsuleShape3D.new()
var _contact := CollisionShape3D.new()

func _init() -> void:
	hide()
	collision_layer = 0
	collision_mask = 0
	input_ray_pickable = false
	add_to_group(&"egregore_person")
	_shape.radius = RADIUS
	_contact.name = "Torso"
	_contact.shape = _shape
	add_child(_contact)
	visibility_changed.connect(_visibility)

func _visibility() -> void:
	collision_layer = PERSON_LAYER if is_visible_in_tree() else 0

func _fit(path: Walk, reduced: bool) -> void:
	var seat := path.seat if activity == "meal" else 0.
	var low := seat * (Walk.CUSHION - .12)
	var high := lerpf(_height, Walk.CUSHION + _height * .54, seat)
	if activity == "help" or (activity == "steady" and path.age < 1.4) or (activity == "fall" and reduced):
		high = _height * .72
	if not is_equal_approx(_shape.height, high - low):
		_shape.height = high - low
		_contact.position.y = (high + low) * .5

# Both local variants call Art.present and then bind the very same IK
# instance. The ferry guest has a different skeleton and no wardrobe.
func fit_hands(ik: Work.IK) -> Work:
	if stock and rig == ik.rig:
		tools = Work.new(ik,stock)
		footing = Contact.new(rig,stock)
	return tools

func identify(person: Dictionary, height := HEIGHT) -> void:
	_height = height
	identity = person.identity
	role = person.role
	set_meta("traveller",identity)
	set_meta("wanderer",person.wanderer)
	phase = float(identity.hash() % 2341) * .013
	hide()

func park() -> void:
	if far_outfit:
		far_outfit.restore()
	holding_chat(false)
	if tools:
		tools.stow()
		footing.hide()
	hide()
	player.active = false
	_elapsed = 0.
	_detail = -1
	_clip = &""
	_observer = Vector3.INF
	neighbour = Vector3.INF

func syllable(strength: float, seconds: float) -> void:
	_strength = clampf(strength,0.,1.)
	_speech = clampf(seconds+.075,0.,.72)

func rest(_seconds := 0.) -> void:
	_speech = 0.
	_strength = 0.

func holding_chat(active: bool) -> void:
	if active and far_outfit:
		far_outfit.restore()
	if active and not listening:
		player.active = true
		if tools and not tools.kind.is_empty():
			# The portrait can open before the next scheduled stage call.
			# Drop the working overlay and sample the bare hands immediately.
			tools.stow()
			if not _clip.is_empty():
				player.seek(player.current_animation_position,true)
		_ack = .56
		# Introductory speech deliberately keeps the landing camera.
		_focus = _observer
		if _focus.is_finite():
			_face(_focus)
	elif not active:
		_ack = 0.
		_focus = Vector3.INF
		rest()
	listening = active

func face_captain(global_point: Vector3) -> void:
	focus(get_parent_node_3d().to_local(global_point),true)

func focus(at: Vector3, active: bool) -> void:
	if active and not at.is_finite():
		return
	holding_chat(active)
	if active:
		_focus = at
		_face(at)

func _face(at: Vector3) -> void:
	var ray := (at-position).slide(Vector3.UP)
	if not _seated and ray.length_squared() > .0001:
		rotation.y = atan2(ray.x,ray.z)

func stage(path: Walk, aim: Vector3, what: String, clock: float, dt: float, detail: int,
		reduced: bool, observer := Vector3.INF, offset := Vector3.ZERO) -> void:
	var fresh := not visible
	var changed := fresh or activity != what or detail != _detail
	activity = what
	_observer = observer
	_detail = detail
	_seated = what == "meal" and path.seat > .1
	position = path.anchor() + offset
	var target := _focus if listening and _focus.is_finite() else aim
	var ray := ((path.target if _seated else target)-position).slide(Vector3.UP)
	if ray.length_squared() > .0001:
		var yaw := atan2(ray.x,ray.z)
		rotation.y = yaw if fresh or listening else rotate_toward(rotation.y,yaw,dt*5.8)
	# Contact follows every step, even when distant animation skips a frame.
	_fit(path,reduced)
	if fresh:
		show()
	_speech = maxf(0.,_speech-dt)
	_ack = maxf(0.,_ack-dt)
	_elapsed = minf(_elapsed+dt,.3)
	var interval := 0. if detail == 2 else (.12 if detail == 1 else .26)
	if not changed and (_elapsed < interval or (detail == 0 and what not in ["walk","meal","fall","steady"])):
		return
	_beat = phase + clock * cadence
	player.active = true
	_pose(path,target,_elapsed,fresh,reduced)
	if tools:
		tools.attend()
		footing.follow(self,path,detail,what)
	_elapsed = 0.
	if fresh:
		reset_physics_interpolation()
	if detail < 2:
		player.active = false

@abstract func _pose(path: Walk, target: Vector3, dt: float, fresh: bool, reduced: bool) -> void
