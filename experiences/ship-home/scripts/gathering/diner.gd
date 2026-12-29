# SPDX-License-Identifier: GPL-3.0-or-later
extends "../lantern/performer.gd"
## The same port resident between shifts. The room drives the SDK face, coat,
## palms and feet from one clock. No voice, traveller data or idle animator here.
const Rider := preload("res://scripts/riders/guest.gd")
const Cup := preload("res://assets/frontier/gathering/cup.res")
const Rail := preload("res://assets/frontier/gathering/rail.res")
const Fingers := preload("res://assets/frontier/gathering/knuckles.res")
const Glaze := preload("res://shaders/gathering/stoneware.gdshader")
const DYES := {
	"orchard": ["2e8071","b64c38","397483"], "autumn": ["a54130","386364","9a5728"],
	"reed": ["297372","905232","45704b"], "prism": ["375e9a","76497c","247878"],
	"fen": ["306361","875976","416c49"], "steppe": ["954426","3b6485","b76736"],
	"ember": ["963c37","326b74","674461"]
}
const SEAT := .45
const SHIN_PITCH := -.177
const LAP_FOLD := [.0, .0, .0, .0, .006, .019]
const X := Vector3.RIGHT
const CURL := Vector3(0., -.04, .009)
const BACK_FOLD := [0., .002, .014, .043, .084, .12]

var slot: int
var cup: MeshInstance3D
var rail: MeshInstance3D
var portrait_eye: Vector3
var portrait_yaw: float
var portrait_pitch: float
var grip_side: float
var _frame: Transform3D
var _inverse: Transform3D
var _face: ShaderMaterial
var _knuckles: int
var _motion: int
var _lean: float
var _tempo: float
var _delay: float
var _speaker := -2
var _since := .0
var _turn := Vector2.ZERO
var _beat := .0
var _listening := .0
var _lift := .0
var _voice := .0


func prepare(seat: int, person: Dictionary, biome: String, layer: int) -> void:
	slot = seat
	dress(person.key, person.model, person.role, person.uniform, seat != 0)
	_frame = citizen.transform * rig.transform
	_inverse = _frame.affine_inverse()
	_face = citizen.head.get_node("Face").material_override
	var seed_value: int = citizen.look.seed
	_motion = 0 if not seated else (1 + (seed_value / 37 + slot) % 3)
	_tempo = .83 + float(seed_value % 17) * .02
	_delay = (.025 if slot == 1 else .091) + .004 * (seed_value % 16) if seated else .0
	grip_side = 1. if slot == 2 else -1.
	_lean = (.087 if seated else .036) + float(seed_value % 5) * .009
	portrait_yaw = grip_side * (.139 if seated else -.065)
	portrait_pitch = .193 if seated else .248
	_articulate()
	var enamel := ShaderMaterial.new()
	enamel.shader = Glaze
	var palette: Array = DYES.get(biome, DYES.orchard)
	enamel.set_shader_parameter("glaze", Color(palette[slot]))
	enamel.set_shader_parameter("stamps", 5. + float(slot))
	cup = _piece("Tea", Cup, enamel)
	if seated:
		_sit(enamel)
	_upper(_lean, portrait_yaw, -portrait_pitch, .0)
	portrait_eye = eyes()
	for m: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		m.layers = layer
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _piece(label: String, mesh: Mesh, finish: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = finish
	add_child(node)
	return node


func _articulate() -> void:
	# Append only to this actor. Existing skins and the head attachment keep
	# their original indices. The hands alone use the additional four binds.
	_knuckles = rig.get_bone_count()
	for i in 4:
		var joint := rig.add_bone("TeaFinger%d" % i)
		rig.set_bone_parent(joint, 12 if i < 2 else 15)
		rig.set_bone_rest(joint, Transform3D(Basis.IDENTITY, CURL))
		rig.reset_bone_pose(joint)
	var hands := rig.get_node("hands_none") as MeshInstance3D
	hands.mesh = Fingers
	hands.skin = rig.create_skin_from_rest_transforms()


func _sit(enamel: Material) -> void:
	# Perch with the knee just beyond the seat. The six body widths have
	# different leg depths in world space, but all use the same chair.
	var thigh := Quaternion(X, -1.45)
	var shin := Quaternion(X, SHIN_PITCH)
	var knee := thigh * rig.get_bone_rest(5).origin
	# Socks have no trouser cuff under the thigh. Let the hip settle a
	# little lower into the cloth while keeping the shin in front of the seat.
	var hip := .0695 if citizen.look.bottom == "socks" else .078
	rig.set_bone_pose_position(0, Vector3(.0, hip, .289 / _frame.basis.z.z - knee.z))
	for i: int in [4, 7]:
		rig.set_bone_pose_rotation(i, thigh)
		rig.set_bone_pose_rotation(i + 1, thigh.inverse() * shin)
		rig.set_bone_pose_rotation(i + 2, shin.inverse())
	if citizen.look.coat == "garden":
		for i in Rider.APRON.size():
			var bone := Anatomy.CLOTH + 2 * i
			var fold: Vector3 = Rider.APRON[i]
			var rest := rig.get_bone_rest(bone).origin
			rig.set_bone_pose_position(bone, rest + Vector3(.0, fold.x + LAP_FOLD[i], fold.y))
			rig.set_bone_pose_rotation(bone, Quaternion(X, -fold.z))
			# Fan the back out across the cushion.
			var drape: float = BACK_FOLD[i]
			rig.set_bone_pose_position(bone + 1, rest + Vector3(.0, drape, -.42 * drape))
	var sole := _frame * (rig.get_bone_global_pose(6) * Vector3(.0, -.06785, .0))
	rail = _piece("FootRail", Rail, enamel)
	rail.position = Vector3(.0, -SEAT, .274)
	rail.scale.y = (SEAT + sole.y) / .292


func head_frame() -> Transform3D:
	return _frame * rig.get_bone_global_pose(3) * citizen.head.transform


func eyes() -> Vector3:
	return head_frame() * Vector3(.0, -.011, .13)


func _upper(lean: float, yaw: float, pitch: float, roll: float) -> void:
	var spine := Quaternion(X, lean)
	var chest := Quaternion(U, yaw * .27)
	rig.set_bone_pose_rotation(1, spine)
	rig.set_bone_pose_rotation(2, chest)
	var gaze := Quaternion.from_euler(Vector3(pitch, yaw, roll))
	rig.set_bone_pose_rotation(3, (spine * chest).inverse() * gaze)


func pose(dt: float, clock: float, focus: Vector3, speaker: int, toast: float, voiced: bool) -> void:
	var t := phase + clock
	var me := speaker == slot
	if _speaker != speaker:
		_speaker = speaker
		_since = .0
	_since += dt
	var reply := maxf(.0, _since - _delay * 1.8)
	var answer := smoothstep(.08, .36, reply) * (1. - smoothstep(.49, .91, reply))
	var speaking := float(me and (reply > .0 or dt == .0))
	var facing := focus - portrait_eye
	var aim := Vector2(clampf(atan2(facing.x, facing.z), -.74, .74),
			clampf(-atan2(facing.y, maxf(.25, Vector2(facing.x, facing.z).length())), -.35, .42))
	if me:
		aim = Vector2(portrait_yaw, -portrait_pitch)
	var wanted := smoothstep(_delay, .96 + .19 * _delay, toast)
	# The envelope follows the line. Keep wrist and nod phase on the shared
	# clock so cutting to a reply never snaps a half-raised palm to the lap.
	var phrase := t * _tempo
	var beat := speaking * maxf(answer, .77 * smoothstep(.01, .94, sin(reply * _tempo * 2.52 - 1.4)))
	var listen := answer * float(speaker >= 0 and not me)
	if dt == .0:
		_turn = aim
		_beat = beat
		_listening = listen
		_lift = wanted
		_voice = float(me and voiced)
	else:
		_turn = _turn.lerp(aim, 1. - exp(-dt * (11. if me else 5.5 * _tempo)))
		var follow := 1. - exp(-dt * 18.)
		_beat = move_toward(_beat, lerpf(_beat, beat, follow), dt * 3.95)
		_listening = lerpf(_listening, listen, follow)
		_lift = move_toward(_lift, lerpf(_lift, wanted, 1. - exp(-dt * (17. - 29. * _delay))), dt * 3.)
		_voice = move_toward(_voice, speaking if voiced else .0, dt * 8.)
	beat = _beat
	listen = _listening
	var nod := .091 * listen + (.042 * cos(phrase * 6.8) - .036) * beat
	var lean := _lean + .018 * sin(2.27 * t) + .057 * beat + .043 * listen - .066 * _lift
	var roll := .027 * sin(t * 1.51) + grip_side * (.059 * listen - .047 * beat)
	var glance := .027 * sin(t * 1.08) + .034 * beat * grip_side
	_upper(lean, _turn.x + glance, _turn.y + nod + .019 * sin(1.67 * t) - .035 * _lift, roll)
	var warmth: float = maxf(.33, citizen.look.joy) + .059 * sin(t * 1.63)
	var speech := _voice * (.25 + .75 * smoothstep(-1., -.28, sin(5.12 * phrase + .62)))
	citizen.head.emote(t, speech, minf(.98, warmth + .21 * _lift + .14 * listen + .074 * beat))
	var shift := (aim - _turn) * Vector2(13., -12.)
	_face.set_shader_parameter("glance", Vector2(clampf(shift.x, -5., 5.), clampf(shift.y, -3., 3.))
			+ Vector2(1.57 * sin(t * 1.21), .87 * cos(t * .91)))
	_teacup(t, beat)
	_answer(t, beat, listen, phrase)
	_settle(t, beat, listen)


func _settle(t: float, beat: float, listen: float) -> void:
	if seated:
		# A small toe tap rotates around the heel resting on the rail.
		var foot := 6 if slot == 1 else 9
		var tap := (beat + .57 * listen) * (.5 - .5 * cos(t * 9.7))
		var tip := Quaternion(X, -.118 * tap)
		var heel := Vector3(.0, -.06785, -.051)
		var back := Quaternion(X, -SHIN_PITCH)
		rig.set_bone_pose_position(foot, rig.get_bone_rest(foot).origin + back * (heel - tip * heel))
		rig.set_bone_pose_rotation(foot, back * tip)
	if citizen.look.coat == "garden":
		for i in 2:
			var side := 1. if i == 0 else -1.
			var swing := sin(t * 1.9 + i) * .036 + beat * .044
			rig.set_bone_pose_rotation(16 + i, Quaternion(FORWARD, side * (swing + (.52 if seated else .0))))


func _teacup(t: float, beat: float) -> void:
	# Sweep wide before lifting. Even the tallest toast is beside the cheek.
	var out := smoothstep(.0, .65, _lift)
	var up := smoothstep(.06, 1., _lift)
	var side := grip_side
	var centre := Vector3(side * (.101 + .156 * out), .0, .0)
	centre.y = (.269 + .149 * up if seated else .565 + .196 * up) + .004 * sin(t * 2.27) + .006 * beat
	centre.z = (.312 if seated else .207) + .014 * sin(PI * _lift) + (.039 if seated else .023) * up
	# Roll the thumb around the back of the bowl on its way up. This
	# clears the long temple locks without stretching the forearm.
	var spin := Quaternion.from_euler(Vector3(.017 * cos(t) + .04 * _lift,
			side * (.055 + .393 * out), side * .048 * sin(PI * _lift)))
	var offset := spin * grip_offset()
	var wrist := _inverse * (centre + offset)
	var arm := 10 if side > .0 else 13
	# Lock cup and palm together when a narrower build runs out of reach.
	var actual := _solve(arm, wrist, spin * Quaternion(X, -PI * .5))
	cup.transform = Transform3D(Basis(spin), _frame * actual - offset)
	_curl(arm, .314 + .062 * out, .425 + .041 * beat)


func grip_offset() -> Vector3:
	return Vector3(grip_side * (.048 + .026 * _frame.basis.x.x), -.008, -.043 * _frame.basis.z.z)


func _answer(t: float, beat: float, listen: float, phrase: float) -> void:
	var side := -grip_side
	var arm := 10 if side > .0 else 13
	var weight := maxf(beat, maxf(.26 * listen, .31 * _lift))
	var arc := sin(phrase * 5.2)
	var lap := Vector3(.127, .177, .267) if seated else Vector3(.086, .533, .169)
	var open := Vector3(.21, .378, .303) if seated else Vector3(.228, .721, .169)
	var palm := -.83
	var pitch := -1.94
	var index := .12
	match _motion:
		0: # Cook draws an arc from the dish to the person receiving it.
			open += Vector3(.047 * arc, -.018 * arc, .024 * cos(phrase * 4.))
		1: # Count out a point with one finger.
			open += Vector3(.009, -.035, .045)
			index = -.17
			palm = -.28
		2: # Show a measure of leaves in the open palm.
			open += Vector3(-.016, .023 * arc, .025)
			palm = -1.27
			pitch = -1.71
		3: # A quick turn of the wrist and a slower release.
			palm = -.43 + .46 * arc
			pitch = -2.31
			open += Vector3(.042, .009, -.022)
	var at := lap.lerp(open, weight)
	at.x *= side
	at.z += .017 * sin(weight * PI)
	at.y += .033 * sin(weight * PI) + .003 * cos(t * 1.74)
	var roll := side * lerpf(1.38 if seated else .77, palm, weight)
	var swing := Quaternion(FORWARD, roll) * Quaternion(U, -side * (.29 - .12 * weight))
	_solve(arm, _inverse * at, swing * Quaternion(X, lerpf(-1.39, pitch, weight)))
	_curl(arm, lerpf(.18, index, weight), .29 + .32 * weight + .073 * cos(t * 4.22))


func _curl(arm: int, first: float, rest: float) -> void:
	var i := _knuckles if arm == 10 else _knuckles + 2
	var sign_z := -1. if arm == 10 else 1.
	rig.set_bone_pose_rotation(i, Quaternion(FORWARD, sign_z * first))
	rig.set_bone_pose_rotation(i + 1, Quaternion(FORWARD, sign_z * rest))


# As on the tram, solve in the unscaled metre rig to avoid precision loss
# in a distant district. Return the reachable wrist to keep the grip locked.
func _solve(arm: int, target: Vector3, rotation_goal: Quaternion) -> Vector3:
	var parent := rig.get_bone_global_pose(2)
	var shoulder := parent * rig.get_bone_rest(arm).origin
	var delta := target - shoulder
	var axis := delta.normalized()
	var upper := rig.get_bone_rest(arm + 1).origin
	var lower := rig.get_bone_rest(arm + 2).origin
	var a := upper.length()
	var b := lower.length()
	var length := clampf(delta.length(), absf(a - b) + .002, a + b - .002)
	var along := (a*a - b*b + length*length) / (2. * length)
	var pole := Vector3(.83 if arm == 10 else -.83, -1., -.21)
	var elbow := axis * along + (pole - axis * pole.dot(axis)).normalized() * sqrt(maxf(.0, a*a - along*along))
	var shoulder_turn := Quaternion(upper.normalized(), elbow.normalized())
	var lower_turn := Quaternion(lower.normalized(), (axis * length - elbow).normalized())
	rig.set_bone_pose_rotation(arm, parent.basis.get_rotation_quaternion().inverse() * shoulder_turn)
	rig.set_bone_pose_rotation(arm + 1, shoulder_turn.inverse() * lower_turn)
	rig.set_bone_pose_rotation(arm + 2, lower_turn.inverse() * rotation_goal)
	return shoulder + axis * length
