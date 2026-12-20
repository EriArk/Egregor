# SPDX-License-Identifier: GPL-3.0-or-later
## Native walk through both pavilion designs and every secondary trail.
## godot --headless --fixed-fps 60 --script res://tools/pier03/park/check.gd
extends SceneTree
const Park := preload("res://scripts/pier03/park/art.gd")
const Plan := preload("res://scripts/pier03/layout.gd")
const Sites := preload("res://scripts/pier03/squares.gd")
const Coast := preload("res://scripts/island_coast.gd")
const Climate := preload("res://scripts/island_biome.gd")
var coast := Coast.new(true)
var places := Sites.new()
var climate := Climate.new("orchard", "orchard")
var island := Node3D.new()
var player := CharacterBody3D.new()
var errors: Array[String] = []
var frames := 0
var bounds: Array[AABB] = []

func _initialize() -> void:
	_run.call_deferred()

func solid(at: Vector3, size: Vector3) -> void:
	bounds.append(AABB(at - size * .5, size))

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)
		push_error(message)

func _grade(at: Vector3) -> Vector3:
	var start := at + Vector3.UP * .2
	var ray := PhysicsRayQueryParameters3D.create(start, at + Vector3.DOWN * .7, 8)
	var hit := island.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty(), "Missing ground %s" % at)
	return hit.get("position", at)

func _visit(frame: Transform3D, points: Array[Vector3]) -> void:
	player.global_position = _grade(frame * points.front()) + Vector3.UP * .005
	for stop in points:
		var target := _grade(frame * stop)
		for i in 180:
			if (target - player.global_position).slide(Vector3.UP).length() < .018:
				break
			await physics_frame
			var delta := (target - player.global_position).slide(Vector3.UP)
			var speed := minf(3.1, delta.length() * Engine.physics_ticks_per_second)
			player.velocity = delta.normalized() * speed + Vector3.DOWN * .22
			player.move_and_slide()
			frames += 1
		if (target - player.global_position).slide(Vector3.UP).length() > .032:
			_check(false, "Trapped at %s walking towards %s" % [player.global_position, target])
			return

func _run() -> void:
	root.add_child(island)
	var ground := coast._generate_shore(island, 94., 43., 0., "ridge", Rect2())
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = ground.mesh.create_trimesh_shape()
	var floor_body := StaticBody3D.new()
	floor_body.add_child(floor_shape)
	floor_body.collision_layer = 8
	floor_body.collision_mask = 0
	island.add_child(floor_body)
	places.install(self, island, Vector3.ZERO)
	var garden := island.get_node("GardenPaths")
	var art := ShipInterior.new()
	await art.batch_static(garden)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.3
	capsule.radius = .25
	shape.shape = capsule
	shape.position.y = .65
	player.add_child(shape)
	player.collision_layer = 4
	player.collision_mask = 8
	player.floor_snap_length = .3
	root.add_child(player)
	await physics_frame
	await physics_frame
	_check(bounds.size() == Plan.PAVILIONS.size(), "Missing shelter flight bounds")
	climate.bind_lights(garden)
	_check(climate.porches.size() == Plan.LIGHTS.size() + Plan.PAVILIONS.size(), "Missing lanterns")
	var lamp_count := climate.porches.size()
	for day in [0., 1., .4]:
		climate.shade({"day":day, "light":Vector3.ONE}, 1.)
		for light in climate.porches:
			_check(light.visible == (day < .97), "Lamp did not switch")
	var marks := places.places
	_check(marks.size() == 2 * Plan.PAVILIONS.size() + Plan.BENCHES.size(), "Missing seating markers")
	for mark in marks:
		var approach := mark.to_global(mark.get_meta("approach"))
		var actual := _grade(approach)
		_check(places.closest(actual, .77) == mark, "Blocked seat %s" % mark.global_position)
		_check(mark.get_meta("rest") == "bench" and mark.get_meta("seat_edge") == .26, "Incorrect rest profile")
		_check(not player.test_move(Transform3D(Basis.IDENTITY, actual + Vector3.UP * .045),
			Vector3.ZERO, null, .001, true), "Blocked seat approach %s" % actual)
	for i in Plan.PAVILIONS.size():
		var building := garden.get_node("Pavilion%02d" % (i + 1)) as Node3D
		var frame := building.global_transform
		var view := building.get_node("Carpentry") as MeshInstance3D
		var proxy := building.get_node("Shade") as MeshInstance3D
		_check(view.mesh.get_surface_count() == 1 and view.material_override is ShaderMaterial, "Merged visible art")
		_check(proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
			"Shadow caster became visible after batching")
		var r := 0.
		for p: Vector3 in view.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			r = maxf(r, Vector2(p.x, p.z).length())
		_check(r <= 2.50, "Gazebo radius exceeds terrace")
		var route: Array[Vector3] = [Vector3(0, 0, 2.48), Vector3(0, 0, .52)]
		for mark in Park.seats(building):
			route.append(building.to_local(mark.to_global(mark.get_meta("approach"))))
		route.append_array([Vector3(0, 0, -1.35), Vector3(.26, 0, .7), Vector3(.26, 0, 2.48)])
		await _visit(frame, route)
		var start := frame * Vector3(0, .01, .0)
		_check(player.test_move(Transform3D(Basis.IDENTITY, start), frame.basis * Vector3(0, 0, -2.7)), "Missing rail")
	for trail in Plan.WALKS:
		var walk: Array[Vector3] = []
		for p: Vector2 in trail:
			walk.append(Vector3(p.x, coast.shore_height(p, 94., 0., "ridge"), p.y))
		await _visit(Transform3D.IDENTITY, walk)
		walk.reverse()
		await _visit(Transform3D.IDENTITY, walk)
	if errors.is_empty():
		print("PIER 03 PARK PASS · %d seats, %d lamps, %d shelters, %d trails, %d physics frames" % [
			marks.size(), lamp_count, bounds.size(), Plan.WALKS.size(), frames])
	climate.clear_lights()
	player.free()
	island.free()
	quit(0 if errors.is_empty() else 1)
