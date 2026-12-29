# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A solo guest in the fore window recess. Build after the fixed saloons.
## The host supplies the booking and advancing time, and owns the camera,
## proximity priority and removal. No passenger seat or host reference held.
const Traveller := preload("handwork.gd")
const CABIN := 1 << 17 # ShipExterior.CABIN_LAYER
const PARTS := "res://assets/frontier/boarder/boarder_"
const TRAY := Vector3(0., .588, .32)
const GRIPS := [
	Vector3.ZERO, Vector3(.042, .0, -.099), Vector3.ZERO,
	Vector3.ZERO, Vector3(-.023, .042, -.093), Vector3(-.053, .0, -.09)
]
const WAVE_RATE := [6.62, 8.43, 6.95, 7.67, 10.26, 6.08]
const FRAME := ["147572", "23578a", "235673", "b72f41", "7f365b", "353569"]
const UPHOLSTERY := ["de7533", "c04632", "df9541", "23636c", "329597", "5d939f"]

var guest: Traveller
var _job := -1
var _side := 1.
var _inset := false
var _tool: MeshInstance3D
var _motion: MeshInstance3D
var _finish: ShaderMaterial
var _time := .0
var _work := .0
var _attentive := .0
var _yaw := .0
var _wave := 2.
var _talking := false
var _elapsed := .0


func build(ship, identity: String, archetype: int) -> void:
	if _job >= 0 or identity.is_empty() or archetype < 0 or archetype >= Traveller.KITS.size():
		return
	if not refit(ship):
		return
	_job = archetype
	# SDK AnimationPlayer and automatic _process setup run on tree entry.
	# Pose once after that point, including when the host parents us later.
	if is_inside_tree():
		_assemble(identity)
	else:
		ready.connect(_assemble.bind(identity), CONNECT_ONE_SHOT)


func _assemble(identity: String) -> void:
	_finish = ShaderMaterial.new()
	_finish.shader = preload("res://shaders/boarder/copper.gdshader")
	_finish.set_shader_parameter("enamel", Color(FRAME[_job]))
	_finish.set_shader_parameter("velvet", Color(UPHOLSTERY[_job]))
	_piece(self, "perch")
	var key: String = Traveller.KITS[_job] + "_"
	var desk := _piece(self, key + "desk")
	desk.position = TRAY
	_tool = _piece(desk, key + "tool")
	_motion = _piece(desk, key + "motion")
	_lamp()
	guest = Traveller.new()
	guest.name = "Traveller"
	add_child(guest)
	guest.position.y = .36
	guest.build(identity, _job, true)
	guest.settle()
	# Tuck the exact article carried in the hall into the lower brass rack.
	guest.parcel.position = Vector3(.165, .256 - guest.parcel.get_aabb().position.y - guest.position.y, .511)
	for piece: MeshInstance3D in guest.find_children("*", "MeshInstance3D", true, false):
		piece.layers = CABIN
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_work = guest.phase
	_animate(.0, Vector3.INF, false)


func _piece(parent: Node3D, key: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = key.to_pascal_case()
	part.mesh = load(PARTS + key + ".res")
	part.material_override = _finish
	part.layers = CABIN
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _lamp() -> void:
	# Warm downward pool from the brass shade. No exterior spill.
	var lamp := SpotLight3D.new()
	lamp.name = "ReadingLight"
	lamp.position = Vector3(.246, 1.187, .376)
	lamp.basis = Basis.looking_at(Vector3(-.03, .827, .113) - lamp.position)
	lamp.layers = CABIN
	lamp.light_cull_mask = CABIN
	lamp.light_color = Color("ffdfa2")
	lamp.light_energy = .72
	lamp.light_specular = .32
	lamp.spot_range = 1.09
	lamp.spot_angle = 56.
	lamp.spot_attenuation = .86
	lamp.shadow_enabled = false
	add_child(lamp)


func refit(ship) -> bool:
	# Both hulls share the starboard booth frame. Bison keeps the second
	# anchor even when its booth is hidden behind the industrial sorter.
	if not is_instance_valid(ship) or not is_instance_valid(ship.get("studio")):
		return false
	var deck = ship.studio.get("mission_deck")
	if not is_instance_valid(deck):
		return false
	var booths = deck.get("saloons")
	if not booths is Array or booths.is_empty() or not is_instance_valid(booths[0]):
		return false
	if not booths[0].is_inside_tree():
		return false
	var furniture: Node3D = ship.get("furnishings")
	var seat := Transform3D.IDENTITY
	var best := INF
	# Only consider the narrower window positions if both preferred
	# positions are occupied. Keep the inspection area out of the helm.
	for i in 4:
		var span := i % 2
		if span >= booths.size() or not is_instance_valid(booths[span]) or not booths[span].is_inside_tree():
			continue
		var side := 1. if span == 0 else -1.
		var inset := i >= 2
		var option := _at_window(booths[span], side)
		if inset:
			option = option.translated_local(Vector3(-.248 * side, .0, .414))
		var cost := .0
		if is_instance_valid(furniture) and furniture.is_inside_tree():
			cost = _obstruction(option, side, inset, furniture)
		if cost < best:
			best = cost
			seat = option
			_side = side
			_inset = inset
		if best == .0:
			break
	if is_inside_tree():
		global_transform = seat
	else:
		# When built before parenting, mount under the cabin or an
		# identity child of the cabin such as salon_meshes.
		var cabin: Node3D = ship.get("cabin")
		if not is_instance_valid(cabin) or not cabin.is_inside_tree():
			return false
		transform = cabin.global_transform.affine_inverse() * seat
	return true


func _at_window(booth: Node3D, side: float) -> Transform3D:
	return booth.global_transform * Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(.035, .0, -1.8 * side))


func _obstruction(frame: Transform3D, side: float, inset: bool, furnishings: Node3D) -> float:
	# Re-evaluate only on boarding or a host layout change. Prefer the
	# starboard view unless personal furniture occupies the seat or aisle.
	var inv := frame.affine_inverse()
	var cost := .0
	for piece: Node3D in furnishings.get_children():
		var radius := .0
		match piece.get_meta("item", ""):
			"armchair": radius = .53
			"plant": radius = .40
			"lamp", "books": radius = .31
			"stool": radius = .25
			"low-table": radius = .79
			_: continue
		var p := inv * piece.global_position
		var xz := Vector2(p.x, p.z)
		var seat := xz.clamp(Vector2(-.34, -.254), Vector2(.34, .477))
		var rack := xz.clamp(Vector2(-.034, .39), Vector2(.38, .64))
		var space := minf(xz.distance_to(seat), xz.distance_to(rack))
		cost += maxf(.0, radius - space) * 4.
		cost += maxf(.0, radius + .29 - xz.distance_to(Vector2(-.075 * side, 1.69 if inset else 1.795)))
		var lens := xz.clamp(Vector2(.0, .4), Vector2(.12, 1.2))
		cost += maxf(.0, radius + .05 - xz.distance_to(lens))
	return cost


func approach() -> Vector3:
	return to_global(Vector3(-.075 * _side, .0, 1.69 if _inset else 1.795))


func target() -> Vector3:
	return to_global(Vector3(.0, .913, .12))


func nearby(feet: Vector3) -> bool:
	return is_instance_valid(guest) and is_visible_in_tree() and feet.is_finite() and _in_reach(to_local(feet))


func _in_reach(p: Vector3) -> bool:
	var reach := 1.89 if _inset else 2.24
	return absf(p.y) <= .40 and p.z >= .78 and absf(p.x) < .73 and p.x * _side < .225 and \
			Vector2(p.x, p.z).length_squared() <= reach * reach


func portrait(seconds := .0) -> Transform3D:
	# Host supplies a 50-degree vertical lens. Ease in from the aisle side.
	var u := smoothstep(.0, 3.6, seconds) if is_finite(seconds) else .0
	var eye := Vector3(.121, 1.085, 1.186).lerp(Vector3(.003, 1.06, 1.064), u)
	var look := Vector3(.0, .85, .126)
	return global_transform * Transform3D(Basis.looking_at(look - eye), eye)


func tick(dt: float, feet: Vector3 = Vector3.INF, talking := false) -> void:
	if not is_instance_valid(guest) or not is_finite(dt) or dt <= .0 or not is_visible_in_tree():
		return
	var here := to_local(feet) if feet.is_finite() else Vector3.INF
	_elapsed += dt
	# Passing only dt is valid even for an inspection shot. Thin out
	# updates only if the host actually supplied a distant observer.
	if not talking and not _talking and _elapsed < .1 and here.is_finite() and here.length_squared() > 20.:
		return
	_animate(_elapsed, here, talking)
	_elapsed = .0


func _animate(dt: float, here: Vector3, talking: bool) -> void:
	var watching := talking or _in_reach(here)
	if talking and not _talking and _wave >= 2.:
		_wave = .0
	_talking = talking
	_wave = minf(2., _wave + dt)
	_time += dt
	_attentive = move_toward(_attentive, 1. if watching else .0, dt * 2.05)
	var attention := smoothstep(.0, 1., _attentive)
	var face := .0
	if watching and here.is_finite() and not talking:
		face = clampf(atan2(here.x, here.z), -.42, .42)
	_yaw = lerpf(_yaw, face, minf(1., dt * 5.))
	_work += dt * (1. - .74 * attention)
	var gaze := _practice(_work)
	guest.grip = TRAY + _tool.transform * GRIPS[_job]
	guest.salute = smoothstep(.0, .46, _wave) * (1. - smoothstep(1.29, 1.96, _wave))
	guest.sweep = sin(WAVE_RATE[_job] * _wave + _job)
	var pitch := lerpf(.288 + .044 * cos(_work * 1.67), -.101 + .039 * sin(4.82 * _time), attention)
	match _job:
		1: # Two little nods in time with the wheel.
			pitch += .058 * sin(7.5 * _wave) * guest.salute
		3: # A bow, with the brush still just over the pastry.
			pitch += .118 * sin(PI * _wave * .5)
		5:
			pitch -= .36 * smoothstep(.49, .89, sin(_work * .94)) * (1. - attention)
	var yaw := lerpf(gaze, _yaw, attention) + .072 * guest.salute
	guest.glance(_time, pitch, yaw, .068 - .049 * attention, guest.salute * .58)


func _practice(t: float) -> float:
	# Tool and mechanism run on one clock. Return the working head turn.
	match _job:
		0: # Pour over the seedlings. The thread joins spout to earth.
			var pour := smoothstep(-.31, .75, sin(1.37 * t))
			_tool.transform = Transform3D(Basis(Vector3.BACK, -.43 * pour), Vector3(-.162, .162, -.108))
			var spout := _tool.transform * Vector3(.145, .042, .085)
			_motion.visible = pour > .6
			_motion.position = Vector3(spout.x, .074, spout.z)
			_motion.scale.y = spout.y - .074
			return -.21 + .29 * pour
		1: # Crank and opposing geared blower.
			_tool.transform = Transform3D(Basis(Vector3.BACK, 1.4 * t), Vector3(-.118, .108, .0))
			_motion.transform = Transform3D(Basis(Vector3.BACK, -4.2 * t), Vector3(.022, .108, .077))
			return .085 + .119 * sin(1.4 * t)
		2: # Take bearings with dividers and follow the airship.
			var slide := sin(1.07 * t)
			_tool.position = Vector3(-.113 + .026 * slide, .102, -.112)
			_motion.position = Vector3(.094 * slide, .155, .106)
			return .25 * slide
		3: # Glaze the fruit in strokes as the turntable advances.
			var stroke := t * 2.57
			_tool.position = Vector3(-.112 + .034 * sin(stroke), .154 + .016 * maxf(.0, -cos(stroke)), -.092)
			_motion.transform = Transform3D(Basis(Vector3.UP, .45 * t), Vector3(-.054, .047, .018))
			return -.14 + .076 * sin(stroke)
		4: # Release the press before drawing out the letter.
			var cycle := sin(t * 2.12)
			var lift := smoothstep(-.68, -.02, cycle)
			_tool.position = Vector3(-.091, .057 + .055 * lift, -.018)
			_motion.position = Vector3(-.091, .035, -.018 + .049 * smoothstep(.05, .91, cycle))
			return -.115 + .072 * lift
		5: # Follow the inclined lunar orbit.
			_tool.transform = Transform3D(Basis(Vector3.RIGHT, -.275 - .175 * sin(.94 * t)), Vector3(-.083, .112, .009))
			_motion.transform = Transform3D(Basis(Vector3.UP, .94 * t), Vector3(.134, .135, .036))
			return .209 * cos(t * .94)
	return .0
