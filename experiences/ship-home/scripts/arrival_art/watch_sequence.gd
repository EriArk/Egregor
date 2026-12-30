# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single lens on the real shore. Seconds are absolute, including the
## performers, moving tools and lights. No tween, simulation tick or input.
const Vessel = preload("../lumi_vessels.gd")
const Yard = preload("watch_yard.gd")
const Shift = preload("watch_cast.gd")
const SignalArt = preload("watch_signal.gd")
const DURATION := 40.
var _previous: Camera3D
var _camera: Camera3D
var _stage: Node3D
var _skiff: Vessel
var _sun: DirectionalLight3D
var _fill: OmniLight3D
var _signal: SignalArt
var _shift: Shift
var _yard: Yard
var _desk: Transform3D
var _gate: Vector3
var _eye: Vector3
var _gain := 1.
var _drift := 1.
var _quiet := false
var _time := 0.

func begin(h, isle, counter: Transform3D, cup: Vector3) -> bool:
	if not isle or not isle.ready or not is_instance_valid(isle.origin):
		return false
	var shore: Node3D = isle.origin
	if not shore.is_inside_tree() or shore.is_queued_for_deletion() or shore.has_node(^"ArrivalWatch"):
		return false
	var gate: Node3D = isle.portal.get("root")
	var yard: Node3D = isle.yard.get("root")
	if not is_instance_valid(gate) or not is_instance_valid(yard) or not gate.has_node(^"Meniscus"):
		return false
	for path: NodePath in [^"LooseStrake",^"HoistFalls",^"Winch"]:
		if not yard.has_node(path):
			return false
	var art = isle.company._library
	if not art or not art.problem.is_empty() or art.clips.walk_speed <= 0.:
		return false
	var hull: Node3D
	if h:
		var exterior = h.get("exterior")
		if is_instance_valid(exterior):
			hull = exterior.get_node_or_null(^"Hull")
		if h.get("art"):
			_sun = h.art.sun
		if h.get("preferences"):
			_gain = clampf(float(h.preferences.values.get("Effect intensity",100.))/100.,0.,1.)
	_gate = gate.position
	_eye = isle.portal.center
	_desk = gate.transform*counter
	_previous = shore.get_viewport().get_camera_3d()
	_stage = Node3D.new()
	_stage.name = "ArrivalWatch"
	_stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	shore.add_child(_stage)
	_skiff = Vessel.new()
	_skiff.name = "InletSkiff"
	_skiff.build(0)
	_stage.add_child(_skiff)
	_fill = OmniLight3D.new()
	_fill.name = "LanternBounce"
	_fill.light_color = Color("ffd59c")
	_fill.shadow_enabled = false
	_fill.light_specular = .48
	_stage.add_child(_fill)
	_yard = Yard.new()
	_yard.build(_stage,yard,hull)
	_shift = Shift.new()
	_shift.build(_stage,isle,_desk,cup)
	_signal = SignalArt.new()
	_signal.build(_stage,gate)
	_camera = Camera3D.new()
	_camera.name = "WatchLens"
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.near = .045
	_camera.far = 1200.
	if is_instance_valid(_previous):
		_camera.environment = _previous.environment
		_camera.attributes = _previous.attributes
		_camera.far = maxf(_camera.far,_previous.far)
		# Set before entering the tree. Home configures exterior and
		# split-view layers on node_added, including a replay from inside.
		_camera.cull_mask = _previous.cull_mask
	shore.add_child(_camera)
	step(0.,false)
	_camera.make_current()
	return true

func finish() -> void:
	if _shift:
		_shift.release()
	if _signal:
		_signal.release()
	if _yard:
		_yard.release()
	if is_instance_valid(_camera):
		if _camera.is_inside_tree() and _camera.current and is_instance_valid(_previous) \
				and _previous.is_inside_tree() and not _previous.is_queued_for_deletion():
			_previous.make_current()
		_camera.free()
	if is_instance_valid(_stage):
		_stage.free()
	_previous = null
	_camera = null
	_stage = null

func _frame(at: Vector3, target: Vector3, degrees: float) -> void:
	_camera.transform = Transform3D(Basis.looking_at(target-at,Vector3.UP),at)
	_camera.fov = degrees

func _warm(at: Vector3, radius: float, strength: float) -> void:
	# Same sun as the player. A work lamp has further to lift faces on
	# night shift. Never edit the sky, island weather or a shared material.
	var key := _sun.light_energy if is_instance_valid(_sun) else .68
	_fill.light_energy = strength*lerpf(1.18,.72,smoothstep(.32,1.09,key))
	_fill.omni_range = radius
	_fill.position = at

func _move(start: float, end: float) -> float:
	return .5+_drift*(smoothstep(start,end,_time)-.5)

func step(elapsed: float, reduced: bool) -> void:
	if not is_instance_valid(_camera) or not is_instance_valid(_stage) or not is_finite(elapsed):
		return
	if not _stage.is_inside_tree() or _stage.is_queued_for_deletion():
		return
	_time = clampf(elapsed,0.,DURATION)
	_quiet = reduced or _gain <= .35
	_drift = 0. if _quiet else _gain
	var fitting := _yard.pose(_time,_quiet)
	var cup := _shift.pose(_time,_quiet)
	_signal.pose(_time,_drift,cup)
	_skiff.visible = _time < 11.
	if _skiff.visible:
		_inlet(_time)
	elif _time < 18.5:
		_slip(_time,fitting)
	elif _time < 23.:
		_street()
	else:
		_watch(_time,cup)

# The south tidal cut is centred near x=-30, surf at y=-.95. See the two
# stern lamps first, climb out past Alder, then let the skiff rise above
# the cream hull and gantry below the upper terrace.
func _inlet(t: float) -> void:
	var first := t < 5.5
	var p := Vector3(-35.+1.11*t,1.36+13.19*smoothstep(2.93,10.32,t),153.-10.*t)
	if _quiet:
		p = Vector3(-31.8,1.72,135.6-t*1.58) if first else Vector3(-26.,8.1+t-5.5,68.-3.5*(t-5.5))
	var climb := .245*_drift*sin(PI*smoothstep(2.72,10.7,t))
	var bank := .09*_drift*sin(t*.71)
	_skiff.transform = Transform3D(Basis.from_euler(Vector3(climb,-.11*_drift,bank)).scaled(Vector3.ONE*.69),p)
	_skiff.shine(.13+.12*smoothstep(.03,2.14,t),t*_drift*.79)
	_warm(p+Vector3(1.96,1.52,1.85),4.9,1.23)
	if first:
		if _quiet:
			_frame(Vector3(-24.2,2.45,140.),Vector3(-31.8,1.65,131.8),46.)
			return
		var u := _move(0.,5.95)
		var behind := Vector3(1.45,.61,7.47).lerp(Vector3(4.15,4.63,11.26),u)
		var lead := Vector3(-.08,0.,2.54).lerp(Vector3(.87,.48,-1.42),u)
		_frame(p+behind,p+lead,lerpf(36.,47.,u))
	elif _quiet:
		_frame(Vector3(-13.,13.8,78.),Vector3(-25.3,7.45,47.),48.)
	else:
		var u := (t-5.5)/5.5
		var from := Vector3(-17.4,10.6,111.).lerp(Vector3(-15.,17.2,63.),u)
		var aim := Vector3(-27.,5.4,89.).lerp(Vector3(-29.,6.9,39.),u)
		_frame(from,aim,49.)

func _slip(t: float, fitting: bool) -> void:
	var lift := Yard.LIFT
	if t < 14.5:
		var u := _move(10.65,14.85)
		# Track across the yard at eye height. Keep the signalman's boots
		# above the playback controls even at the top of the hoist travel.
		var offset := Vector3(3.84,1.75,6.27).lerp(Vector3(2.46,1.76,6.18),u)
		_frame(lift+offset,lift+Vector3(.54,1.34+u*.17,0.),49.)
		_warm(lift+Vector3(1.63,3.57,2.21),5.8,2.47)
	elif fitting:
		var u := _move(14.42,18.49)
		var offset := Vector3(-3.35,1.31,3.28).lerp(Vector3(-2.09,.73,2.28),u)
		_frame(Yard.SEAM+offset,Yard.SEAM-Vector3.RIGHT*lerpf(1.04,.21,u),39.)
		_warm(Yard.SEAM+Vector3(-2.57,1.91,1.33),5.4,1.87)
	else:
		var u := _move(14.5,17.87)
		_frame(lift+Vector3(-1.91,1.22,3.68),lift+Vector3(0.,2.52-u*1.48,0.),44.)
		_warm(lift+Vector3(-1.77,3.7,1.49),5.,2.)

func _street() -> void:
	var lane := Shift.Site.at("awnings")
	var u := _move(18.08,23.45)
	var eye := Vector3(-.57,1.27,3.65).lerp(Vector3(2.43,1.51,3.32),u)
	if _quiet:
		eye = Vector3(.21,1.44,4.38)
	_frame(lane+eye,lane+Vector3(lerpf(-2.37,2.86,u),1.01,-.51),43.)
	_warm(lane+Vector3(-1.67,2.92,.29),5.9,2.09)

func _watch(t: float, cup: Vector3) -> void:
	if t < 26.:
		var u := _move(22.87,26.35)
		var from := Vector3(-2.42,1.46,6.52).lerp(Vector3(-1.14,1.61,5.06),u)
		_frame(_gate+from,_gate+Vector3(.17,1.92,-1.68),43.)
		_warm(_desk*Vector3(-.43,1.76,.77),4.66,1.51)
	elif t < 28.2:
		var u := _move(26.,28.2)
		var eye := _desk*Vector3(-1.53,1.238,.072+.137*u)
		_frame(eye,_desk*Vector3(-.601,.93,.238)+cup*.48*_drift,38.)
		_warm(_desk*Vector3(-.43,1.76,.77),3.34,.95)
	elif t < 32.5:
		var u := _move(28.19,32.48)
		var from := _gate+Vector3(-.41+.37*u,1.22,-.38+.16*u)
		var head := _shift.ves+Vector3(-.119,1.062,-.045)
		if _quiet:
			head = _gate+Vector3(1.63,1.03,.27)
			from = _gate+Vector3(-.68,1.19,-.38)
		_frame(from,head,37. if _quiet else 33.5)
		_warm(_gate+Vector3(.19,2.09,1.42),3.86,1.19)
	elif t < 36.:
		var u := _move(32.42,36.11)
		_frame(_shift.orri+Vector3(-.87+.42*u,1.167,1.88-.28*u),
				_shift.orri+Vector3(.135,1.032,0.),34.5)
		_warm(_shift.orri+Vector3(-.92,1.83,.95),3.19,1.09)
	else:
		var u := _move(35.82,40.)
		var from := _gate+Vector3(1.36,1.49,2.41).lerp(Vector3(.042,1.966,-.77),u)
		if _quiet:
			from = _gate+Vector3(.27,1.67,2.35)
		_frame(from,_eye-Vector3.UP*.11,43. if _quiet else 40.)
		_warm(_gate+Vector3(1.98,2.17,.45),4.2,1.26)
