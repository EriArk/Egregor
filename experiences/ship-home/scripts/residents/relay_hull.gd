# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Meridian Rift feeder. The caller owns the pose, lifetime and sector visibility.
## No clock here. A seek or a return from another sector poses the same hardware.
const Parts = preload("relay_parts.gd")
const Route = preload("relay_route.gd")
const Plumes = preload("../drive_plumes.gd")

var _jaws: Array[MeshInstance3D] = []
var _freight: MultiMesh
var _flour: ArrayMesh
var _milk: ArrayMesh
var _jets: Plumes
var _opening := 0.0


func _fit(label: String, surface: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = surface
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func build(art) -> void:
	if _jets != null:
		return
	var kit := Parts.new()
	kit.prepare(art)
	_fit("Airframe", kit.airframe())
	_fit("RunningLights", kit.lamps())
	var claw := kit.claw()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var jaw := _fit("PortJaw" if i == 0 else "StarboardJaw", claw)
		jaw.position = Vector3(side * Parts.PIVOT, Parts.DECK, 0)
		if i == 0:
			jaw.rotate_y(PI)
		_jaws.append(jaw)
		var nozzle := Marker3D.new()
		nozzle.name = Plumes.PORTS[i]
		nozzle.position = Vector3(side * Parts.ENGINE, Parts.THRUST, Parts.EXIT)
		add_child(nozzle)

	_flour = kit.flour()
	_milk = kit.milk()
	_freight = MultiMesh.new()
	_freight.transform_format = MultiMesh.TRANSFORM_3D
	_freight.mesh = _flour
	_freight.instance_count = Parts.BAYS.size()
	_freight.visible_instance_count = 0
	for i in Parts.BAYS.size():
		_freight.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, Parts.DECK, Parts.BAYS[i])))
	var rack := MultiMeshInstance3D.new()
	rack.name = "Pallets"
	rack.multimesh = _freight
	rack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rack)

	_jets = Plumes.new()
	_jets.name = "Jets"
	add_child(_jets)
	# mount() resolves the two sockets in world space.
	if is_inside_tree():
		_jets.mount(self)
	else:
		_jets.ready.connect(_mount, CONNECT_ONE_SHOT)


func _mount() -> void:
	var power := _jets.power
	_jets.mount(self)
	_jets.set_power(power)


func present(units: int, source: int, speed: float, phase: String, progress: float) -> void:
	var service := phase == "loading" or phase == "unloading"
	var travel := phase == "flight" or phase == "charge" or phase == "shift" or phase == "queue"
	# Reservations at the farm never appear aboard. Even a failed unloading
	# keeps every registered pallet until the sample actually changes.
	var aboard := (travel or phase == "unloading") and (source == Route.GARDEN or source == Route.PASTURE)
	var count := units if aboard and units > 0 and units <= Parts.BAYS.size() else 0
	if count > 0:
		var pallet := _milk if source == Route.PASTURE else _flour
		if _freight.mesh != pallet:
			_freight.mesh = pallet
	if _freight.visible_instance_count != count:
		_freight.visible_instance_count = count

	# The berth is stationary between 4.5 and 7.5 s of the 12 s service.
	var spread := smoothstep(0.375, 0.46, minf(progress, 1.0 - progress)) if service else 0.0
	if spread != _opening:
		_opening = spread
		for i in 2:
			var rest := Basis(Vector3.UP, PI) if i == 0 else Basis.IDENTITY
			_jaws[i].basis = rest * Basis(Vector3.BACK, -Parts.SWING * spread)
	_jets.set_power(speed / 80.0 if phase == "flight" or service else 0.0)
