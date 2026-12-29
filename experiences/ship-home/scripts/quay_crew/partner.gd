# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A passenger already welcomed to the island. The caller owns the clock,
## the booking, speech, collision and camera. All points are deck-local.
const Manifest := preload("../transfers/manifest.gd")
const Sailor := preload("gesture.gd")
const FEET := Vector3(-1.78, .0, -2.85)
const WHEEL := Vector3(1.35, 1., -2.80)
const BERTH := Vector3(2.8, .92, -8.25)
const SKID := Vector3(2.8, .64, -1.15)
const YAW := .93
const FRAME := Transform3D(Basis(Vector3.UP, YAW), FEET)
const ROOT := "res://assets/frontier/quay_crew/quay_crew_"
const CADENCE := [.86, 1.14, .97, .91, 1.23, .79]
const BOW := [.115, .081, .137, .233, .092, .163]
const COCK := [.085, -.042, .061, -.053, .032, -.088]
enum { WAIT, TALK, SIGNAL, LIFT, LAND, THANKS, BUSINESS }

## Optional live hook position in deck metres during phase 3.
var load_point := Vector3(2.8, 2.8, -4.35)
var guest: Sailor
var _role := -1
var _staff: MeshInstance3D
var _finish: ShaderMaterial
var _phase := WAIT
var _clock := .0
var _age := .0
var _elapsed := .0
var _voice := .0
var _remaining := .0
var _external := false
var _smile := .46

# Current pose and fresh targets. The head leads, then the shoulder and
# open hand, then the signal. Interrupted moves continue from mid-arc.
var _head := Vector3.ZERO
var _body := Vector3.ZERO
var _grip := Vector3(-.25, .546, .149)
var _palm := Vector3(.242, .573, .148)
var _roll := .44
var _sweep := .0
var _open := .0
var _strength := .0


func build(spec: Dictionary) -> void:
	if _role >= 0:
		return
	var id = spec.get("id", -1)
	var role = spec.get("role", -1)
	if not id is int or not role is int or id < 0 or role < 0 or role >= Sailor.KITS.size():
		return
	_role = role
	_phase = BUSINESS if spec.get("open", false) else WAIT
	if is_inside_tree():
		_mount(id)
	else:
		ready.connect(_mount.bind(id), CONNECT_ONE_SHOT)


func _mount(id: int) -> void:
	guest = Sailor.new()
	guest.name = "QuayTraveller"
	guest.transform = FRAME
	add_child(guest)
	guest.build(Manifest.identity(id), _role, false)
	guest.prepare()
	var key: String = ROOT + Sailor.KITS[_role]
	var cloth: Image = load(key + "_cloth.res")
	_finish = ShaderMaterial.new()
	_finish.shader = preload("res://shaders/quay_crew/bunting.gdshader")
	_finish.set_shader_parameter("embroidery", ImageTexture.create_from_image(cloth))
	_staff = _piece("Signal", key)
	_staff.extra_cull_margin = .05
	var cradle := _piece("DryRest", ROOT + "cradle")
	cradle.position = Vector3(.35, .0, .055)
	cradle.rotation.y = -.91
	guest.parcel.transform = cradle.transform.translated_local(
			Vector3(.0, .154 - guest.parcel.get_aabb().position.y, .0))
	var shade := MeshInstance3D.new()
	shade.name = "Footing"
	var floor_patch := PlaneMesh.new()
	floor_patch.size = Vector2(1.14, .70)
	shade.mesh = floor_patch
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://shaders/quay_crew/contact.gdshader")
	shade.material_override = contact
	shade.position.y = .006
	guest.add_child(shade)
	for part: MeshInstance3D in guest.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pose(.0, Vector3.INF, true)


func _piece(label: String, key: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = load(key + ".res")
	piece.material_override = _finish
	guest.add_child(piece)
	return piece


func target() -> Vector3:
	return guest.transform * guest.eyes() if is_instance_valid(guest) else FEET + Vector3.UP * .9


func portrait(seconds := .0) -> Transform3D:
	var u := smoothstep(.0, 3.2, seconds) if is_finite(seconds) else .0
	var p := Vector3(.095, 1.084, 1.31).lerp(Vector3(-.049, 1.022, 1.188), u)
	return FRAME * Transform3D(Basis.looking_at(Vector3(-.043, .783, .052) - p), p)


func syllable(strength: float, seconds: float) -> void:
	if not _active() or not is_finite(strength) or not is_finite(seconds):
		return
	_external = true
	_remaining = clampf(seconds, .0, .6)
	_voice = clampf(strength, .0, 1.)


func rest(_seconds := .0) -> void:
	_external = true
	_remaining = .0
	_voice = .0
	if is_instance_valid(guest):
		guest.citizen.head.emote(guest.phase + _clock, .0, _smile)


func _active() -> bool:
	return is_instance_valid(guest) and is_visible_in_tree() and not get_tree().paused


func tick(dt: float, eye: Vector3, phase: int) -> void:
	if not _active() or dt <= .0 or not is_finite(dt):
		return
	if phase < WAIT or phase > BUSINESS:
		return
	_clock += dt
	_elapsed += dt
	_remaining = maxf(.0, _remaining - dt)
	if phase != _phase:
		_phase = phase
		_age = .0
		_elapsed = dt # A fresh cue never inherits time from a distant idle.
	_age += dt
	if (phase == WAIT or phase == BUSINESS) and eye.is_finite():
		var far := FEET.distance_squared_to(eye)
		if far > 100. and _elapsed < (.24 if far > 576. else .1):
			return
	_pose(_elapsed, eye, false)
	_elapsed = .0


func _pose(dt: float, eye: Vector3, initial: bool) -> void:
	var pace: float = CADENCE[_role]
	var t := guest.phase + _clock * pace
	var beat := _age * pace
	var breath := sin(2.24 * t)
	var rock := sin(1.55 * t)
	var gaze := eye if eye.is_finite() else FEET + Vector3(1.78, 1.19, 2.74)
	var pitch := .0
	var bank := .026 * cos(t * 1.78)
	var lean := .039 + .017 * breath
	var down := .0038 + .0012 * rock
	var weight := .006 * rock
	var hand := Vector3(.238, .579 + .012 * breath, .127)
	var shaft := Vector3(-.222, .515 + .021 * breath, .136)
	var roll := .46 + .063 * rock
	var sweep := -.13
	var palm := .0
	var glow := .0
	var joy := .456 + .035 * rock
	var speech := .0
	match _phase:
		WAIT:
			var hail := smoothstep(.61, .93, sin(t * .82))
			var behind := (gaze - FEET).dot(FRAME.basis.z) < -.25
			if not eye.is_finite() or behind or FEET.distance_squared_to(eye) > 26.:
				gaze = WHEEL
				pitch += .076 * breath - (.33 if _role == 5 else .14) * hail
			else:
				hand += Vector3(.008, .062, .067) * hail
				bank += COCK[_role] * .54 * hail
				joy += .048
		BUSINESS:
			# Check the skid, give the lighter a short all-clear, then
			# recognise a visitor. Work continues while the pilot lingers.
			var cycle := fposmod(beat, 7.5)
			var clear := smoothstep(.42, 1.13, cycle) * (1. - smoothstep(1.85, 2.51, cycle))
			var visit := .0
			if eye.is_finite() and FEET.distance_squared_to(eye) < 16. and (eye - FEET).dot(FRAME.basis.z) > .0:
				visit = smoothstep(2.62, 3.28, cycle) * (1. - smoothstep(5.09, 5.83, cycle))
			gaze = SKID.lerp(BERTH, clear * .81).lerp(gaze, visit)
			pitch += BOW[_role] * visit * exp(-17. * (cycle - 3.54) * (cycle - 3.54))
			bank += COCK[_role] * (.41 * clear - visit)
			lean += .039 * (1. - clear)
			weight += .01 * clear
			hand = Vector3(.284, .562 + .012 * breath, .205)
			hand += Vector3(.033, .098, -.024) * clear
			palm = .22 + .34 * clear
			sweep = -.51
			shaft = Vector3(-.265, .54 + .013 * rock + .142 * clear, .197)
			roll = .82 - .54 * clear
			glow = .36 * clear
			joy += .129 * visit
		TALK:
			var hello := smoothstep(.0, .4, beat) * (1. - smoothstep(1.1, 1.67, beat))
			var tell := .5 + .5 * sin(4.04 * beat)
			pitch += .056 * sin(beat * 6.1) * exp(-beat * .53)
			bank += COCK[_role] * (.55 + .45 * tell)
			lean += .062 * hello
			joy += .09 * hello
			hand = Vector3(.226, .616 + .03 * tell, .207)
			hand += Vector3(.055, .126, -.061) * hello
			sweep = -.37 - .26 * sin(beat * 6.5) * hello
			palm = .13 + .78 * hello
			speech = .62 * (1. - smoothstep(.53, .89, beat))
			# Give each trade a characteristic response between syllables.
			match _role:
				0: hand.y += .048 * tell # cup a new shoot
				1: pitch += .052 * sin(11. * beat) * hello # double nod
				2: hand.x += .055 * sin(3.68 * beat) # trace a route
				3: lean += .061 * tell # lean in to offer a taste
				4: sweep += .24 * sin(12.9 * beat) * hello # quick wave
				5: pitch -= .15 * smoothstep(.71, .98, sin(beat * 2.6))
		SIGNAL:
			# Open a path to the wheel. The flag first sweeps out flat.
			gaze = WHEEL
			var present := smoothstep(.03, .49, beat)
			hand = Vector3(.226 + .106 * present, .683, .21)
			palm = .55
			sweep = -.77
			down += .008
			weight += .014
			shaft = Vector3(-.294, .617 + .04 * rock, .20)
			roll = .86 - .53 * present
			glow = .85
		LIFT:
			# Look along the hook, brace the hips and beckon upwards.
			gaze = load_point if load_point.is_finite() else Vector3(2.8, 2.8, -4.35)
			var haul := .5 - .5 * cos(beat * 5.35)
			down += .015 * (1. - haul)
			lean -= .105 * haul
			weight += .011
			hand = Vector3(.293, .695 + .118 * haul, .17)
			palm = .67 + .31 * haul
			sweep = -.79 + .68 * haul
			# Raise outboard of the straw brim and the wizard's hat.
			shaft = Vector3(-.303, .763 + .091 * haul, .264)
			roll = .43 + .20 * (1. - haul)
			glow = 1.
			joy = .422
		LAND:
			# Close the movement with a slow, low, palm-down signal.
			gaze = SKID
			var lower := smoothstep(.02, .77, beat)
			hand = Vector3(.319, .721 - .166 * lower, .194)
			shaft = Vector3(-.286, .71 - .155 * lower, .204)
			roll = .63 + .48 * lower
			weight += .008
			lean += .126 * lower
			down += .017 * lower
			palm = .27 * (1. - lower)
			sweep = .08 + 1.28 * lower
			glow = 1. - lower
		THANKS:
			# Finish once. The guest settles during a long exchange.
			var bow := smoothstep(.0, .36, beat) * (1. - smoothstep(.36, .83, beat))
			var wave := smoothstep(.19, .73, beat) * (1. - smoothstep(1.49, 2.04, beat))
			pitch += BOW[_role] * bow
			lean += .103 * bow
			bank -= COCK[_role] * wave
			down += .014 * bow
			joy += .35 * maxf(bow, wave)
			hand = hand.lerp(Vector3(.298, .83, .131), wave)
			sweep = -.23 - .34 * sin(beat * 10.1) * wave
			palm = wave
			roll = .71 - .32 * wave
			shaft.y += .068 * wave
			speech = .64 * wave
	# Limit the trunk and neck separately. Static feet never pivot with
	# the observer, and a pass behind the character cannot spin the head.
	var ray := FRAME.basis.transposed() * (gaze - FEET - Vector3.UP * .9)
	var bearing := clampf(atan2(ray.x, maxf(.08, ray.z)), -1.18, 1.35)
	pitch -= clampf(atan2(ray.y, maxf(.22, Vector2(ray.x, ray.z).length())), -.35, .55)
	var response := 1. if initial else 1. - exp(-dt * 9.5)
	var quick := 1. if initial else 1. - exp(-dt * 15.)
	# A phase can change in one frame or be interrupted during a swing.
	# Bound angular velocity even on a quick reversal of the crane.
	var glance := _head.lerp(Vector3(pitch, bearing, bank), quick)
	_head = glance if initial else _head.move_toward(glance, 4.15 * dt)
	_body = _body.lerp(Vector3(weight, down, lean), response)
	_grip = _grip.lerp(shaft, response)
	_palm = hand if initial else _palm.move_toward(_palm.lerp(hand, quick), 1.25 * dt)
	_open = palm if initial else move_toward(_open, lerpf(_open, palm, quick), 3.6 * dt)
	_sweep = sweep if initial else move_toward(_sweep, lerpf(_sweep, sweep, quick), 4.8 * dt)
	_roll = lerpf(_roll, roll, response)
	_strength = lerpf(_strength, glow, response)
	_smile = lerpf(_smile, joy, response)
	if _external:
		speech = _voice * smoothstep(.0, .056, _remaining)
	guest.balance(_body.x, _body.y, _body.z, _head.y * .53)
	guest.watch(_clock, _head, speech, _smile)
	guest.hold_staff(_staff, _grip, _roll, .084 * rock)
	guest.guide(_palm, _open, _sweep)
	_finish.set_shader_parameter("motion", Vector3(fposmod(t * 4.3, TAU), _strength, _strength))
