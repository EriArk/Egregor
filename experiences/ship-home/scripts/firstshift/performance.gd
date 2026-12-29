# SPDX-License-Identifier: GPL-3.0-or-later
extends "../lantern/performer.gd"
## A direct sibling of the stall, in its bay. Only the host advances time.
## The two hands use stall X (the resident's anatomical left is positive).
const Baker := preload("../bakehouse/stall.gd")
const Chart := preload("../chartroom/stall.gd")
const Glass := preload("../glassgarden/stall.gd")
const PLACE := Vector3(-.63, 0., -.82)
const STEP := .394
const X := Vector3.RIGHT
# Load-bearing pad on hands_none, measured from Wrist.L in the bind mesh.
# Roll the palm slightly off the thumb so the pad and thumb share the load.
const PAD := Vector3(-.0175615, -.0622417, -.012532)
enum { BREAD, MAP, PLANTS }
enum { RESTING, VACANT, PLEDGED, WORKING, READY, SERVED }

var _slot := -1
var _to_rig: Transform3D
var _width := .0
var _attention := .0
var _last_clock := -INF
var _last_press := -INF
var _turn := .0
var _right_flat: Quaternion
var _left_flat: Quaternion


func _init() -> void:
	hide()


func setup(slot: int, id: String, model: String, job: String, dye: Color) -> void:
	if rig or id.is_empty() or slot < BREAD or slot > PLANTS:
		return
	_slot = slot
	position = PLACE
	dress(id, model, job, dye)
	_width = citizen.look.shape
	_right_flat = _bearing(-1.)
	_left_flat = _bearing(1.)
	# Standing shoulder height is only .66 m. A solid step in the reserved
	# space behind the .80 m counter supports both boots throughout the shift.
	# Leave the longer shoes and apron of a broad build a little more room.
	citizen.position = Vector3(0., STEP, -.531 - .205 * _width - PLACE.z)
	_to_rig = (transform * citizen.transform * rig.transform).affine_inverse()
	var oak := StandardMaterial3D.new()
	oak.albedo_color = Color("624333")
	oak.roughness = .84
	var block := BoxMesh.new()
	block.size = Vector3(.66, STEP, .56)
	block.material = oak
	var tread := MeshInstance3D.new()
	tread.name = "Footboard"
	tread.mesh = block
	tread.position.y = STEP * .5
	tread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tread)


# A turn is four seconds of the host's world clock. Use its exact sample even
# on the first frame back from the street. Never integrate a second work clock.
@warning_ignore("shadowed_variable_base_class")
func pose(clock: float, phase: int, work: float, staffed: bool, focus: bool) -> void:
	if not staffed or not rig:
		hide()
		_last_clock = -INF
		return
	show()
	var dt := clock - _last_clock
	_last_clock = clock
	var looking := float(focus)
	_attention = looking if dt < 0. or dt > .35 else move_toward(_attention, looking, dt * 3.1)
	var t: float = clock + citizen.clock
	var busy := phase == WORKING
	if busy:
		_turn = clampf(work, 0., 1.)
		_last_press = clock
	elif dt < 0. or dt > .35:
		_last_press = -INF
	# Withdraw after the machine stops. A cold visit never replays a stroke.
	var weight := 1. - smoothstep(0., .48, clock - _last_press)
	var finished := phase >= READY
	var offer := smoothstep(.52, .96, sin(t * 1.21)) * (.46 + .54 * _attention)
	if not finished:
		offer *= .42
	var breath := sin(t * 2.17)
	var build := _width - .90
	var lean := .565 + .049 * offer - .37 * build
	var twist := .011 * offer
	var sway := .008 * sin(t * .99)
	var squat := .015 + .004 * offer
	var push := .0
	var tilt := .23 - .12 * offer
	var yaw := (.37 if finished else -.18) + .17 * sin(t * .83)
	var roll := .052 * sin(t * 1.19)
	var attention_window := 1.
	var swivel := .08
	# Unloaded, brace on the board or drawing mat. The other hand gestures
	# towards the display, with no parcel or imaginary tool attached.
	var right := Vector3(-.821, Baker.BOARD, -.406)
	var left := Vector3(-.436, Baker.BOARD, -.406)
	if _slot == MAP:
		right.y = Chart.COMPASS.y + .0005 # ink over the sheet
		left = Chart.hand_target(0., 1)
	elif _slot == PLANTS:
		right = Glass.BED
		left = Glass.PRIMER
	left += Vector3(.037, .082, -.016) * offer

	if weight > 0.:
		match _slot:
			BREAD:
				var a := Baker.hand_target(_turn, -1)
				var b := Baker.hand_target(_turn, 1)
				right = right.lerp(a, weight)
				left = left.lerp(b, weight)
				# Alternate the leading shoulder on each paired push.
				var load_ratio := ((a.z + b.z) * .5 + .303) / .075
				var lead := (a.z - b.z) / .075
				lean = lerpf(lean, .766 + .302 * load_ratio - .72 * build, weight)
				twist = lerpf(twist, .288 * lead, weight)
				sway = lerpf(sway, -.012 * lead, weight)
				squat = lerpf(squat, .010 + .007 * load_ratio, weight)
				push = .003 * load_ratio * weight
				var oven := _interval(.366, .449, .514, .627)
				tilt = lerpf(tilt, .406 + .086 * load_ratio - .24 * oven, weight)
				yaw = lerpf(yaw, -.27 * lead + .49 * oven, weight)
				attention_window = lerpf(1., .17 + .62 * (1. - load_ratio), weight)
			MAP:
				var pivot := Chart.hand_target(_turn, -1)
				right = right.lerp(pivot, weight)
				left = left.lerp(Chart.hand_target(_turn, 1), weight)
				# Follow the dividers around the pin. Keep the ruler pinned
				# with the opposite hand even as the eyes turn to the seal.
				var arc := (pivot - Chart.COMPASS) / .048
				var stamp := _interval(.721, .829, .916, .995)
				lean = lerpf(lean, .681 + .095 * arc.z - .033 * arc.x - .34 * build, weight)
				twist = lerpf(twist, .088 + .052 * arc.z, weight)
				sway = lerpf(sway, -.008 + .009 * arc.x, weight)
				squat = lerpf(squat, .012 + .004 * arc.z, weight)
				swivel = lerpf(swivel, .052 * arc.x - .032, weight)
				tilt = lerpf(tilt, .461 - .071 * arc.z - .334 * stamp, weight)
				yaw = lerpf(yaw, -.28 + .092 * arc.x + .86 * stamp, weight)
				roll += .044 * arc.z * weight
				attention_window = lerpf(1., .13 + .54 * stamp, weight)
			PLANTS:
				var cap := Glass.primer(_turn)
				var pump := (Glass.PRIMER.y - cap.y) / .026
				# The cap springs back immediately when the apparatus stops.
				left = left.lerp(cap if busy else Glass.PRIMER, weight)
				var pat := _interval(.008, .065, .122, .188) + _interval(.68, .755, .79, .885)
				var bloom := _interval(.292, .49, .61, .735)
				lean = lerpf(lean, .553 + .082 * pump + .032 * pat - .30 * build, weight)
				twist = lerpf(twist, .041 - .117 * pump + .042 * pat, weight)
				sway = lerpf(sway, -.004 + .011 * pump - .004 * pat, weight)
				squat = lerpf(squat, .013 + .007 * pump + .003 * pat, weight)
				swivel = lerpf(swivel, .08 - .175 * pat, weight)
				tilt = lerpf(tilt, .451 + .043 * pat - .366 * bloom, weight)
				yaw = lerpf(yaw, -.27 + .542 * pump + .86 * bloom, weight)
				attention_window = lerpf(1., .16 + .61 * (1. - pump) * (1. - pat), weight)

	_balance(lean + .013 * breath, twist, sway, squat + .002 * cos(t * 2.17), push)
	_palm(13, -1., right, swivel)
	_palm(10, 1., left, -.08 - .18 * offer * (1. - weight))
	var interest := _attention * attention_window
	var gaze := Vector3(lerpf(tilt, .038, interest) + .023 * sin(t * 1.67),
			lerpf(yaw, .033 * cos(t), interest), roll)
	var chest := rig.get_bone_global_pose(2).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(3, chest.inverse() * Quaternion.from_euler(gaze))
	var joy := maxf(.39, citizen.look.joy) + .049 * breath + .11 * interest
	citizen.head.emote(t, 0., joy + (.06 if finished else .0))


func _interval(start: float, peak: float, release: float, end: float) -> float:
	return smoothstep(start, peak, _turn) * (1. - smoothstep(release, end, _turn))


func _balance(lean: float, twist: float, sway: float, squat: float, push: float) -> void:
	var hips := Quaternion(X, .49 * lean)
	var spine := Quaternion(X, lean)
	var chest := Quaternion(U, twist) * Quaternion(X, .76 * lean)
	rig.set_bone_pose_position(0, Anatomy.rest(0) + Vector3(sway, -squat, .020 + push))
	rig.set_bone_pose_rotation(0, hips)
	rig.set_bone_pose_rotation(1, hips.inverse() * spine)
	rig.set_bone_pose_rotation(2, spine.inverse() * chest)
	# Let the jacket and apron hang down from their existing hip anchors.
	var plumb := hips.inverse()
	for bone in range(Anatomy.CLOTH, rig.get_bone_count()):
		rig.set_bone_pose_rotation(bone, plumb)
	var stance := Vector3(.018, 0., .008)
	_solve(4, Anatomy.rest(6) + stance, Vector3(.26, 0., 1.), Quaternion.IDENTITY)
	_solve(7, Anatomy.rest(9) - stance, Vector3(-.26, 0., 1.), Quaternion.IDENTITY)


static func _bearing(side: float) -> Quaternion:
	# Rows of the hand's rotation. Keep the same support plane during a
	# swivel, even for the six different horizontal scales of the SDK.
	var normal := Vector3(side, .16, .23).normalized()
	var across := normal.cross(Vector3.DOWN).normalized()
	return Basis(across, normal, across.cross(normal)).transposed().get_rotation_quaternion()


func _palm(arm: int, side: float, point: Vector3, swivel: float) -> void:
	var turn := Quaternion(U, swivel) * (_left_flat if side > 0. else _right_flat)
	var pad := Vector3(PAD.x * side, PAD.y, PAD.z)
	var wrist := _to_rig * point - turn * pad
	# Elbows open sideways, keeping sleeves clear of the worktop.
	_solve(arm, wrist, Vector3(side, -.205, -.18), turn)


func _solve(first: int, goal: Vector3, pole: Vector3, end: Quaternion) -> void:
	# Both legs and arms solve in unscaled bind space. Only joint rotations
	# change. Going via world coordinates at gallery height loses precision.
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(first))
	var delta := goal - parent * rig.get_bone_rest(first).origin
	var upper := rig.get_bone_rest(first + 1).origin
	var lower := rig.get_bone_rest(first + 2).origin
	var axis := delta.normalized()
	var span := clampf(delta.length(), absf(upper.length() - lower.length()) + .0001,
			upper.length() + lower.length() - .0001)
	var along := (upper.length_squared() - lower.length_squared() + span * span) / (2. * span)
	var bend := (pole - axis * axis.dot(pole)).normalized()
	var joint := axis * along + bend * sqrt(maxf(0., upper.length_squared() - along * along))
	var a := Quaternion(upper.normalized(), joint.normalized())
	var b := Quaternion(lower.normalized(), (axis * span - joint).normalized())
	rig.set_bone_pose_rotation(first, parent.basis.get_rotation_quaternion().inverse() * a)
	rig.set_bone_pose_rotation(first + 1, a.inverse() * b)
	rig.set_bone_pose_rotation(first + 2, b.inverse() * end)
