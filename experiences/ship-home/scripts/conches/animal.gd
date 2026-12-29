# SPDX-License-Identifier: GPL-3.0-or-later
extends Skeleton3D
## One skinned draw, with the root fixed at the surface. Absolute pivots
## travel with each authored mesh. The mantle, shell and head have different
## centres of mass. Neither the young nor the loose scale rides on the head.
const PARENT := [-1, 0, 1, 1, 3, 3, 4, 5, 3, 3, 8, 9, 1, 1, 12, 13, 0, 0, 2, 2, 2, 20, -1, -1, -1]
const SPECIES := ["orchard", "autumn", "prism", "fen", "reed", "steppe", "ember"]
const TEMPO := [1.72, 1.36, 1.56, 1.20, 2.06, 1.43, 1.18]
const EVENTS := ["observe", "resonate", "gather", "release"]
const DURATION := [1.55, 2.24, 1.87, 2.76]
const ART := "res://assets/frontier/conches/"
const RADIUS := 11.8
const HIDE := Vector3.ONE * .001
const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
const FRONT := Vector3.BACK

var centre: Vector3
var _toward: Basis
var _kind: int
var _start: float
var _rate: float
var _growth: float
var _shape: float
var _pitch: float
var _turn: float
var _interest: float
var _event := -1
var _elapsed := .0
var _rest := PackedVector3Array()
var _ink: ShaderMaterial
var _contact: ShaderMaterial
var _print: MeshInstance3D


func grow(bay: Dictionary, disk: ArrayMesh) -> void:
	_kind = SPECIES.find(bay.biome)
	centre = bay.centre
	_toward = bay.frame.basis.transposed()
	var rng := RandomNumberGenerator.new()
	rng.seed = bay.seed
	_start = rng.randf_range(.0, TAU)
	_rate = rng.randf_range(.91, 1.11) * TEMPO[_kind]
	_shape = rng.randf_range(.0, 1.)
	_growth = rng.randf_range(.795, .875)
	transform = Transform3D(bay.frame.basis.scaled(Vector3.ONE * _growth), centre + UP * .017)
	_ink = ShaderMaterial.new()
	_ink.shader = preload("res://shaders/conches/nacre.gdshader")
	_ink.set_shader_parameter(&"markings", Vector3(
		_start, rng.randf_range(-1., 1.), rng.randf_range(.75, 1.32)))
	var art: ArrayMesh = load(ART + SPECIES[_kind] + ".res")
	var pivots: PackedVector3Array = art.get_meta("pivots")
	for i in PARENT.size():
		add_bone("Fin%d" % i)
		var joint := pivots[i]
		if PARENT[i] >= 0:
			set_bone_parent(i, PARENT[i])
			joint -= pivots[PARENT[i]]
		set_bone_rest(i, Transform3D(Basis.IDENTITY, joint))
		_rest.append(joint)
	reset_bone_poses()
	var shell := MeshInstance3D.new()
	shell.name = "Nacre"
	shell.mesh = art
	shell.material_override = _ink
	shell.skeleton = NodePath("..")
	shell.skin = create_skin_from_rest_transforms()
	shell.custom_aabb = AABB(Vector3(-.36, -.07, -.36), Vector3(.72, .59, .72))
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)
	_contact = ShaderMaterial.new()
	_contact.shader = preload("res://shaders/conches/contact.gdshader")
	_contact.render_priority = 1
	_print = MeshInstance3D.new()
	_print.name = "Contact"
	_print.skeleton = NodePath()
	_print.mesh = disk
	_print.material_override = _contact
	_print.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_print)
	set_bone_pose_scale(2, Vector3(.93+.11*_shape, .99-.073*_shape, 1.))
	clear()


func clear() -> void:
	hide()
	_elapsed = .0
	_event = -1
	_pitch = .0
	_turn = .0
	_interest = .0


func pulse(kind: String) -> void:
	var cue := EVENTS.find(kind)
	if cue >= 0:
		_event = cue
		_elapsed = .0


func _eyes(beat: float, look: float, bob: float, ask: float) -> void:
	# A quiet inhalation, then look up. The head turns further than
	# the shell, and both eyes follow a little past the hood.
	set_bone_pose_position(3, _rest[3] + Vector3(.0, .006*look + .004*bob, .006*ask))
	set_bone_pose_rotation(3, Quaternion.from_euler(Vector3(
		-_pitch - .034*sin(beat-.4) - .10*ask,
		_turn + .021*sin(.72*beat),
		.049*sin(.61*beat) + .084*cos(_start)*ask)))
	var blink := absf(fposmod(beat*.83 + _start, 6.81)-3.405)
	var opening := .065 + .935*smoothstep(.014, .189, blink)
	var gaze := Quaternion.from_euler(Vector3(-_pitch*.56, _turn*.62, .0))
	for i in 2:
		set_bone_pose_scale(4+i, Vector3(1., opening, 1.))
		set_bone_pose_rotation(6+i, gaze)


func _limbs(beat: float, look: float, swell: float, ask: float, echo: float) -> void:
	# A wave travels from root to tip. The distal joint follows the
	# proximal by almost a quarter cycle instead of moving rigidly with it.
	for i in 2:
		var s := 2.*i-1.
		var side := beat + s*.39
		var spread := .068*sin(side) + .15*swell
		var sweep := .075*cos(side*.82) - .105*look + .08*echo
		set_bone_pose_rotation(8+i, Quaternion.from_euler(Vector3(
			sweep, -.057*s, -s*(spread-.09*ask))))
		set_bone_pose_rotation(10+i, Quaternion.from_euler(Vector3(
			.13*sin(side-.84) + .21*echo, .025*s, s*(.12*cos(side)-.17*swell))))
		var stroke := .10*sin(side-.4) + .21*swell + .085*ask
		if _kind == 1:
			stroke += .19*swell + .081*sin(1.55*side)
		elif _kind == 2:
			stroke += .12*sin(1.28*side) + .087*swell
		set_bone_pose_rotation(12+i, Quaternion.from_euler(Vector3(
			.07*sin(side), s*.065*cos(side), s*stroke)))
		set_bone_pose_rotation(14+i, Quaternion(FRONT, s*(
			.13*sin(side-1.16) + .24*echo + .11*swell)))
		var paddle := sin(beat*1.21 + i*PI)
		set_bone_pose_rotation(16+i, Quaternion.from_euler(Vector3(
			-.051*paddle - .092*ask, s*.052*paddle, s*.043*cos(side))))
		var fan := .095*sin(side-.75) + .105*swell
		var fold := .074*cos(side-.52)
		match _kind:
			0:
				fan += .18*ask
			1, 2:
				fan *= .46
				fold *= .56
			3:
				fan -= .14*echo
			4:
				fan = .148*sin(beat+i*PI) + .22*swell
			5:
				fold = -.38-.18*sin(side*.81)+.39*swell+.11*look
				fan = .076*sin(side) + .042*ask
			6:
				fan = .054*sin(side*1.47) + .09*ask
		set_bone_pose_rotation(18+i, Quaternion.from_euler(Vector3(fold, .0, -s*fan)))
	if _kind == 3:
		# The flexible stem bows first. The heavy lamp overshoots, then
		# swings back while the body is already settling.
		set_bone_pose_rotation(20, Quaternion.from_euler(Vector3(
			.039*sin(beat-.6) + .042*swell, .066*sin(beat), .04*cos(beat))))
		set_bone_pose_rotation(21, Quaternion.from_euler(Vector3(
			.054*sin(beat-1.5) - .071*swell, .125*cos(beat-1.) + .24*echo,
			.11*cos(beat-.8) - .25*echo)))


func _nursery(beat: float, phase: int) -> void:
	var pickup := smoothstep(.21, .94, _elapsed) if _event == 2 else 1.
	if phase < 2 or pickup < 1.:
		var lift := pickup if _event == 2 else .0
		set_bone_pose_position(22, _rest[22] + Vector3(
			-.064*lift, .004*sin(beat*1.5) + .14*lift, .019*lift))
		set_bone_pose_rotation(22, Quaternion(UP, beat*.29+lift*3.))
		set_bone_pose_scale(22, Vector3.ONE * maxf(.001, 1.-lift*lift))
	else:
		set_bone_pose_scale(22, HIDE)
		set_bone_pose_position(22, _rest[22] - UP*.052)
	for i in 2:
		if phase < 3:
			set_bone_pose_scale(23+i, HIDE)
			set_bone_pose_position(23+i, _rest[23+i] - UP*.06)
			continue
		var s := i*2.-1.
		var swim := beat*1.67 + PI*i
		var born := smoothstep(.25+i*.46, 1.36+i*.49, _elapsed) if _event == 3 else 1.
		var size := (.83+i*.17) * maxf(.001, born)
		set_bone_pose_scale(23+i, Vector3.ONE*size)
		set_bone_pose_position(23+i, _rest[23+i] + Vector3(
			s*(.018*sin(swim)-.026*(1.-born)), .004*sin(1.41*swim)-.04*(1.-born),
			.02*cos(swim)))
		set_bone_pose_rotation(23+i, Quaternion.from_euler(Vector3(
			.064*sin(swim), -s*.34+.20*cos(swim), .11*sin(swim-.8))))


func _pressure(beat: float, day: float) -> void:
	var stroke := sin(beat*1.21)
	var weight := get_bone_pose_scale(22).x
	_contact.set_shader_parameter(&"heel", Vector4(.004*stroke, .32*stroke, day, weight))
	var young := get_bone_pose_position(23)
	_contact.set_shader_parameter(&"left", Vector3(young.x,young.z,get_bone_pose_scale(23).x))
	young = get_bone_pose_position(24)
	_contact.set_shader_parameter(&"right", Vector3(young.x,young.z,get_bone_pose_scale(24).x))


func drift(dt: float, seconds: float, eye: Vector3, feet: Vector3, day: float,
		film: float, phase: int, hint: float, focused: bool) -> void:
	if _event >= 0:
		_elapsed += dt
		if _elapsed >= DURATION[_event]:
			_event = -1
	if not eye.is_finite() or centre.distance_squared_to(eye) >= RADIUS*RADIUS:
		if visible:
			hide()
		return
	var first := not visible
	if first:
		show()
	position = centre + UP*film
	var beat := _start+seconds*_rate
	var local := _toward*(eye-position)
	var approach := .0
	if feet.is_finite():
		approach = 1.-smoothstep(1.5, 5.2, feet.distance_to(centre))
	var attention := 1. if focused else approach
	var follow := 1. if first else 1.-exp(-dt*3.8)
	_interest = lerpf(_interest, attention, follow)
	var yaw := clampf(atan2(local.x, maxf(local.z,.15)), -.47, .47)
	var pitch := clampf(atan2(local.y-.15, maxf(local.z,.15)), -.11, .49)
	_turn = lerpf(_turn, .57*yaw*attention, follow)
	_pitch = lerpf(_pitch, .44*pitch*attention, follow)
	var ask := .0
	var swell := .0
	var echo := .0
	if _event >= 0:
		var t: float = _elapsed/DURATION[_event]
		var rise := smoothstep(.0,.28,t)*(1.-smoothstep(.38,.96,t))
		echo = sin(t*TAU*1.62) * sin(t*PI)
		match _event:
			0:
				ask = rise
				swell = rise*.24
			1:
				ask = rise*.48
				swell = rise
			2:
				ask = -.57*rise
				swell = .34*rise
			3:
				ask = rise*.66
				swell = rise*.84
	var bob := sin(beat)
	set_bone_pose_position(1, _rest[1] + Vector3(
		.0035*sin(beat*.77), .005*bob + .008*swell, .005*ask))
	set_bone_pose_rotation(1, Quaternion.from_euler(Vector3(
		.019*cos(beat), _turn*.17, .028*sin(.71*beat))))
	set_bone_pose_rotation(2, Quaternion.from_euler(Vector3(
		.032*sin(beat-.96) + .046*echo, -.19*_turn, .032*sin(.71*beat-.82))))
	_eyes(beat, _interest, bob, ask)
	_limbs(beat, _interest, swell, ask, echo)
	_nursery(beat, phase)
	_print.visible = local.length_squared() < 6.*6.
	if _print.visible:
		_pressure(beat, day)
	_ink.set_shader_parameter(&"weather", Vector4(beat, day,
		maxf(swell, absf(ask)*.6), hint))
