# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Mount at identity under Pavilion01. The caller owns the captain, cuts and clock.
const Park := preload("../pier03/park/art.gd")
const Diner := preload("../gathering/diner.gd")
const Serving := preload("../cookware/serving.gd")
const Food := preload("../galley_food.gd")
const Tableware := preload("tableware.gd")
const BENCH_Z := -.15
const OFFSET := .34
const HEAD := Vector3(.10, 0., -1.34)
const PILOT_EYE := Vector3(1.12, 1.02, BENCH_Z + OFFSET)

var _diners: Array[Diner] = []
var _seat: Marker3D
var _table: MeshInstance3D
var _dish: Node3D
var _sku := ""
var _clock := .0


# Same local frame as Park.gazebo. The inside of each arm is at .6905.
# Slot 1 raises the cup on local -X, slot 2 on +X, away from one another.
static func _place(side: float, along: float) -> Transform3D:
	var bench := Transform3D(Basis(Vector3.UP, -side * PI * .5), Vector3(side * 1.28, 0., BENCH_Z))
	return bench.translated_local(Park.SEAT + Vector3.RIGHT * along)


func build(spec: Dictionary) -> void:
	drop()
	var layer: int = spec.get("light", 1)
	var people: Array = spec.get("people", [])
	_table = Tableware.new().make(layer)
	add_child(_table)
	_seat = Marker3D.new()
	_seat.name = "Captain"
	_seat.transform = _place(1., OFFSET)
	_seat.set_meta("rest", "bench")
	_seat.set_meta("seat_edge", .26)
	# Step diagonally towards the opening, clear of the near end of the table.
	_seat.set_meta("approach", Vector3(.92, -Park.SEAT.y, .86))
	add_child(_seat)
	for i in mini(3, people.size()):
		var diner := Diner.new()
		diner.name = ["Cook", "NearGuest", "FarGuest"][i]
		if i == 0:
			diner.transform = Transform3D(Basis(Vector3.UP, .43), HEAD)
		else:
			diner.transform = _place(-1., -OFFSET if i == 1 else OFFSET)
		add_child(diner)
		diner.prepare(i, people[i], spec.get("biome", "orchard"), layer)
		if diner.seated:
			# Keep the top under the soles when fitting the lower garden bench.
			diner.rail.position.y = -Park.SEAT.y
			diner.rail.scale.y -= (Diner.SEAT - Park.SEAT.y) / .292
		_diners.append(diner)
	_pose(.0, PILOT_EYE, -1, .0, false)


func captain_seat() -> Node3D:
	return _seat


func serve(sku: String) -> void:
	if not _table or sku == _sku:
		return
	if _dish:
		_dish.free()
		_dish = null
	_sku = ""
	if sku == "bread":
		_dish = Tableware.loaf()
	else:
		var recipe := Serving.recipe(sku)
		if recipe.is_empty():
			return
		var portion := Serving.new()
		portion.plate(Food.new(), sku, recipe)
		portion.reveal(1.)
		_dish = portion
	if not _dish:
		return
	_sku = sku
	_table.add_child(_dish)
	_dish.position = Tableware.TRAY
	for piece: GeometryInstance3D in _dish.find_children("*", "GeometryInstance3D", true, false):
		piece.layers = _table.layers
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func tick(dt: float, eye_global: Vector3, speaker: int, cheers: float, voiced: bool) -> void:
	if _diners.is_empty() or not is_finite(dt) or dt < .0:
		return
	_clock += dt
	var eye := to_local(eye_global) if is_inside_tree() else eye_global
	if speaker < 0 or speaker >= _diners.size():
		speaker = -1
	_pose(dt, eye, speaker, clampf(cheers, .0, 1.), voiced)


func _pose(dt: float, eye: Vector3, speaker: int, cheers: float, voiced: bool) -> void:
	for diner in _diners:
		var focus := eye
		if speaker == diner.slot:
			# Diner holds a separate portrait gaze throughout the reply.
			var delta := diner.transform.affine_inverse() * eye - diner.portrait_eye
			var span := maxf(.25, Vector2(delta.x, delta.z).length())
			diner.portrait_yaw = clampf(atan2(delta.x, delta.z), -.74, .74)
			diner.portrait_pitch = clampf(atan2(delta.y, span), -.42, .35)
		elif speaker >= 0:
			var peer := _diners[speaker]
			focus = peer.transform * peer.portrait_eye
		elif diner.seated and cheers > .04:
			var cook := _diners[0]
			focus = (cook.transform * cook.portrait_eye).lerp(eye, smoothstep(.09, .7, cheers))
		elif _dish and cheers <= .04 and sin(.82 * _clock + diner.phase) > .61:
			focus = Tableware.TRAY
		diner.pose(dt, _clock, diner.transform.affine_inverse() * focus, speaker, cheers, voiced)


## Fixed reference eyes keep nods out of the camera transform. Vertical FOV 49.
func lens(speaker: int) -> Transform3D:
	var origin := Vector3(.0, 1.61, 2.49)
	var target := Vector3(.0, .68, BENCH_Z)
	if speaker == -2:
		target = Tableware.TRAY + Vector3.UP * .041
		origin = target + Vector3(.086, .45, .394)
	elif speaker >= 0 and speaker < _diners.size():
		var diner := _diners[speaker]
		var eyes := diner.transform * diner.portrait_eye
		var across := (PILOT_EYE - eyes).slide(Vector3.UP).normalized()
		# Shoot the cook just inside the lantern. A shorter reverse shot
		# keeps the second guest outside the centre of the speaking frame.
		if speaker == 0:
			across = Vector3.BACK.rotated(Vector3.UP, .24)
		origin = eyes + across * (1.04 if speaker == 0 else .91) + Vector3.UP * .107
		target = eyes - Vector3.UP * .098
	var shot := Transform3D(Basis.IDENTITY, origin).looking_at(target, Vector3.UP)
	return (global_transform * shot).orthonormalized() if is_inside_tree() else shot


func drop() -> void:
	for diner in _diners:
		if is_instance_valid(diner):
			diner.free()
	_diners.clear()
	if is_instance_valid(_seat):
		_seat.free()
	if is_instance_valid(_table):
		_table.free()
	_seat = null
	_table = null
	_dish = null
	_sku = ""
	_clock = .0
