# SPDX-License-Identifier: GPL-3.0-or-later
extends "../lantern/performer.gd"
## One named Chubrik, dressed once for the platform or the observation car.
## The stop owns tick. In the car, keep the usual glance and both hand calls.

const KITS := ["botanist", "fitter", "cartographer", "baker", "courier", "astronomer"]
const MODELS := ["Casual_Female", "Casual_Male", "OldClassy_Male", "Chef_Female", "Casual_Female", "Wizard"]
const ROLES := ["botany", "fitter", "traveller", "kitchen", "courier", "scholar"]
const COATS := [
	["237858", "387451", "29877d"], ["20648c", "355683", "226f7d"],
	["b96931", "9b4931", "bf842d"], ["b53742", "cc5940", "a14034"],
	["7a3455", "347488", "903959"], ["524887", "503673", "39548b"]
]
# Half the space between the grips in tools/riders/sculpt.py, in actor metres.
const GRIP := [.142, .154, .163, .151, .148, .135]
const KIT_ROOT := "res://assets/frontier/riders/rider_"
const PALM := Vector3(.001, -.034, .009) # hands_none in the SDK's metre bind pose
# The SDK apron has independent front and back bones at six heights.
# Each row moves the front of one pleat up, forward and over the knees.
const APRON := [
	Vector3(.0, .0, .12), Vector3(.013, .024, .18), Vector3(.046, .074, .16),
	Vector3(.073, .098, .10), Vector3(.080, .107, .07), Vector3(.087, .106, .06)
]
const WAVE_REST := Vector3(.122, .16, .181) # carriage.gd, actor space

static var _varnish: ShaderMaterial
var parcel: MeshInstance3D
var _trade := -1
var _height := 0.
var _time := 0.
var _hello := 0.
var _greeting_age := 2.
var _home := 0.
var _to_rig: Transform3D
var _left_wrist: Vector3
var _left_turn: Quaternion


func build(identity: String, archetype: int, in_seat: bool) -> void:
	if rig or identity.is_empty() or archetype < 0 or archetype >= KITS.size():
		return
	_trade = archetype
	var swatch := (identity + "/rider/cloth").sha256_text().left(7).hex_to_int()
	var dyes: Array = COATS[_trade]
	dress(identity, MODELS[_trade], ROLES[_trade], Color(dyes[swatch % dyes.size()]), in_seat)
	if seated and citizen.look.coat == "garden":
		for i in APRON.size():
			var bone := Anatomy.CLOTH + 2 * i
			var fold: Vector3 = APRON[i]
			rig.set_bone_pose_position(bone, rig.get_bone_rest(bone).origin + Vector3(0., fold.x, fold.y))
			rig.set_bone_pose_rotation(bone, Quaternion(Vector3.RIGHT, -fold.z))
	_to_rig = (citizen.transform * rig.transform).affine_inverse()
	_height = .241 if seated else .536
	if not _varnish:
		_varnish = ShaderMaterial.new()
		_varnish.shader = preload("res://shaders/riders/varnish.gdshader")
	parcel = MeshInstance3D.new()
	parcel.name = KITS[_trade].to_pascal_case()
	parcel.mesh = load(KIT_ROOT + KITS[_trade] + ".res")
	parcel.material_override = _varnish
	parcel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(parcel)
	if seated:
		glance(0., .0, .0, .052)
	else:
		tick(0., false, false)


func tick(dt: float, greeting: bool, arrived: bool) -> void:
	if not parcel or seated or dt < 0. or not is_finite(dt):
		return
	_time += dt
	# A short call still gets a whole gesture. A long visit keeps eye
	# contact without making the courier wave for the entire conversation.
	if greeting and _hello == 0. and _greeting_age >= 2.:
		_greeting_age = 0.
	_greeting_age = minf(2., _greeting_age + dt)
	var salute := smoothstep(0., .38, _greeting_age) * (1. - smoothstep(1.36, 1.94, _greeting_age))
	_hello = move_toward(_hello, 1. if greeting else 0., dt * 2.65)
	_home = move_toward(_home, 1. if arrived else 0., dt * 1.7)
	var hello := maxf(salute, smoothstep(0., 1., _hello))
	var t := phase + _time
	var interest := smoothstep(.22, .86, sin(t * .94)) * (1. - hello)
	var tilt := .046 + .27 * interest
	var yaw := .18 * sin(t * .81) * (1. - hello)
	var lift := .005 * sin(t * 2.26)
	var turn := .017 * sin(t * 1.68)
	var rock := .012 * cos(t * 1.52)
	var pitch := .0
	match _trade:
		0: # Smell the tall blossom, then offer the trug.
			lift += interest * .029
			yaw -= interest * .166
			tilt += interest * .048
			turn += .115 * interest - .071 * salute
		1: # Test the weight of the chest. Two short nods at the catches.
			var beats := sin(t * 5.4) * (interest + .65 * salute)
			rock += .075 * beats
			tilt += .068 * beats
			lift += .019 * absf(beats)
		2: # Trace the concertina chart from the compass to the pass.
			var scan := .28 * sin(t * 2.17) * (interest + .46 * salute)
			yaw += scan
			turn -= scan * .41
			pitch = -.09 * interest + .065 * salute
			lift += .029 * interest
		3: # Show the warm loaves with a little bow.
			lift += .017 * hello
			pitch -= .09 * hello
			tilt += .076 * hello
		4: # A fast free-hand greeting above the dispatches.
			rock += .041 * salute
			turn -= .063 * hello
		5: # Set the meridian, look up for the next star.
			tilt -= .314 * smoothstep(.37, .92, -sin(t * .94)) * (1. - hello)
			turn += .163 * sin(t * 1.45)
			rock += .085 * interest - .073 * salute
	lift += .009 * hello + .006 * _home
	tilt += .066 * sin(t * 3.94) * hello - .052 * _home - .089 * sin(PI * _home)
	var lean := .026 + .036 * interest + .03 * hello - .023 * _home
	super.glance(_time, tilt, yaw, lean, .63 * salute)
	_carry(lift, pitch, turn, rock)
	if _trade == 4 and salute > 0.:
		var sweep := sin(t * 9.2)
		_raise(Vector3(.274 + .022 * sweep, .789, .146), salute, -.21 - .19 * sweep)


func glance(clock: float, tilt: float, yaw: float, lean: float, voice := .0) -> void:
	super.glance(clock, tilt, yaw, lean, voice)
	# Settle against the knees with the slight roll of the car.
	var t := phase + clock
	_carry(.003 * sin(t * 2.26), .0, .021 * sin(t), .018 * sin(t * .846))


func hand(left: bool, grip: Vector3, _wrist_angle := .0) -> void:
	# The car supplies parent-space wrist targets. Keep the load in the
	# right hand, and blend back to the actual left grip as the wave ends.
	if not seated or not left:
		return
	var local := transform.affine_inverse() * grip
	var amount := clampf((local.y - WAVE_REST.y) / .311, 0., 1.)
	if amount > .0001:
		var target := WAVE_REST + (local - WAVE_REST) / amount
		_raise(target, amount, clampf((.305 - target.x) * 4., -.28, .28) - .14)


func _raise(target: Vector3, amount: float, angle: float) -> void:
	var turn := Quaternion(FORWARD, angle) * Quaternion(U, -PI * .5) * Quaternion(FORWARD, PI)
	var wrist := _left_wrist.lerp(_to_rig * target, amount)
	# Clear both the parcel and the wide edge of the sleeve on the way up.
	wrist += Vector3(.018, .019, .006) * sin(PI * amount)
	_pose(10, wrist, _left_turn.slerp(turn, amount))


func _carry(lift: float, pitch: float, turn: float, rock: float) -> void:
	var load_pose := Transform3D(Basis.from_euler(Vector3(pitch, turn, rock)),
			Vector3(0., _height + lift, .239))
	var width: float = GRIP[_trade]
	var left := load_pose.basis.get_rotation_quaternion() * Quaternion(U, -.12) * Quaternion(Vector3.RIGHT, -1.44)
	var right := load_pose.basis.get_rotation_quaternion() * Quaternion(U, .12) * Quaternion(Vector3.RIGHT, -1.44)
	var a := _to_rig * (load_pose * Vector3(width, 0., 0.)) - left * PALM
	var b := _to_rig * (load_pose * Vector3(-width, 0., 0.)) - right * Vector3(-PALM.x, PALM.y, PALM.z)
	# Only the forward reach varies with build. Shorter arms draw the whole
	# article closer, keeping both palms locked to one rigid pair of handles.
	var back := maxf(_excess(10, a), _excess(13, b))
	load_pose.origin.z -= back / _to_rig.basis.z.z
	parcel.transform = load_pose
	_left_wrist = a - FORWARD * back
	_left_turn = left
	_pose(10, _left_wrist, left)
	_pose(13, b - FORWARD * back, right)


func _excess(arm: int, target: Vector3) -> float:
	var reach := rig.get_bone_rest(arm + 1).origin.length() + rig.get_bone_rest(arm + 2).origin.length() - .003
	var v := target - rig.get_bone_global_pose(arm).origin
	return maxf(0., v.z - sqrt(maxf(0., reach * reach - v.x * v.x - v.y * v.y)))


func _pose(arm: int, wrist: Vector3, turn: Quaternion) -> void:
	# Lantern's two-bone solve entirely in rig space. No round trip through
	# far orbital coordinates. The wrist has a prescribed palm orientation.
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(arm))
	var delta := wrist - parent * rig.get_bone_rest(arm).origin
	var axis := delta.normalized()
	var upper := rig.get_bone_rest(arm + 1).origin
	var lower := rig.get_bone_rest(arm + 2).origin
	var a := upper.length()
	var b := lower.length()
	var span := clampf(delta.length(), absf(a - b) + .001, a + b - .001)
	var along := (a * a - b * b + span * span) / (2. * span)
	var pole := Vector3(.63 if arm == 10 else -.63, -1., -.21)
	var elbow := axis * along + (pole - axis * pole.dot(axis)).normalized() * sqrt(maxf(0., a * a - along * along))
	var up := Quaternion(upper.normalized(), elbow.normalized())
	var down := Quaternion(lower.normalized(), (axis * span - elbow).normalized())
	rig.set_bone_pose_rotation(arm, parent.basis.get_rotation_quaternion().inverse() * up)
	rig.set_bone_pose_rotation(arm + 1, up.inverse() * down)
	rig.set_bone_pose_rotation(arm + 2, down.inverse() * turn)
