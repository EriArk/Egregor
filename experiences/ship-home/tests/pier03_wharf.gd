# SPDX-License-Identifier: GPL-3.0-or-later
## A swept player capsule through the pier, with the actual quay transform.
## Include --fixed-fps 60 and append -- --walk for an actual move_and_slide traversal.
extends SceneTree
const Wharf := preload("res://scripts/pier03/wharf/wharf.gd")
const Plan := preload("res://scripts/pier03/plan.gd")
const HUB := Vector3(-3.8, 0, -13)
const MARKET := Vector3(-7.4, 0, -13.95)
const TICKET_STOP := Vector3(-1.56, 0, -18.13)
const LINE := Vector3(-3.8, 0, -15.34)
const FISH_TURN := Vector3(-4.5, 0, -15.34)
const TURN := Vector3(-1.75, 0, -15.34)
const SIGHT := Vector3(-2.7, 0, -15.92)
var errors: Array[String] = []
var pier := Wharf.new()
var player := CharacterBody3D.new()
var probes := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		errors.append(why)
		push_error(why)

func _floor_at(at: Vector3) -> bool:
	var origin := pier.to_global(at)
	var query := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.15, origin + Vector3.DOWN * 0.3, 8)
	var hit := pier.get_world_3d().direct_space_state.intersect_ray(query)
	probes += 1
	return not hit.is_empty() and absf(hit.position.y - origin.y) < 0.006 and hit.normal.y > 0.99

func _sweep(a: Vector3, b: Vector3, clear: bool) -> void:
	var start := Transform3D(Basis.IDENTITY, pier.to_global(a) + Vector3.UP * 0.008)
	var delta := pier.global_basis * (b - a)
	var collision := KinematicCollision3D.new()
	var blocked := player.test_move(start, delta, collision, 0.001, true)
	_check(blocked != clear, "Unexpected sweep %s to %s" % [a, b])

func _walk(path: Array[Vector3]) -> void:
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		_sweep(a, b, true)
		_sweep(b, a, true)
		var steps := ceili(a.distance_to(b) / 0.14)
		for j in steps + 1:
			var point := a.lerp(b, float(j) / steps)
			_check(Wharf.on_deck(point) and _floor_at(point), "Missing walkable deck at %s" % point)

func _travel(points: Array[Vector3]) -> void:
	var frames := 0
	player.floor_snap_length = 0.3
	player.global_position = pier.to_global(points[0]) + Vector3.UP * 0.006
	for i in range(1, points.size()):
		var target := pier.to_global(points[i])
		for step in 8 * Engine.physics_ticks_per_second:
			await physics_frame
			frames += 1
			var gap := (target - player.global_position).slide(Vector3.UP)
			if gap.length() < 0.015:
				break
			var speed := minf(3.45, gap.length() * Engine.physics_ticks_per_second)
			player.velocity = gap.normalized() * speed + Vector3.DOWN * 0.2
			player.move_and_slide()
			if is_equal_approx(points[i - 1].y, points[i].y) and absf(player.global_position.y - target.y) > 0.013:
				_check(false, "Unexpected height change at %s" % pier.to_local(player.global_position))
				return
		if player.global_position.distance_to(target) > 0.03:
			_check(false, "Blocked heading to %s at %s" % [points[i], pier.to_local(player.global_position)])
			return
	print("Continuous walk · %d physics frames" % frames)

func _workroom() -> void:
	var art := ShipInterior.new()
	var room := preload("res://scripts/pier03/wharf/cooperative.gd").new()
	var path := Node3D.new()
	path.position = Plan.WORKS
	root.add_child(path)
	room.install(path, art, 8, 1, {"output": 0, "id": "nursery", "color": "367462"})
	# The game's static batcher must never convert shadow geometry to visible
	# grey faces. Exercise the actual batcher on both buildings.
	await art.batch_static(path)
	await art.batch_static(pier)
	for site: Node3D in [room.parent, pier]:
		var proxy := site.get_node_or_null("WharfShadows") as MeshInstance3D
		_check(proxy != null and proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
			"Shadow-only proxy merged into visible geometry at %s" % site.name)
	await physics_frame
	_check(room.target().is_equal_approx(path.to_global(room.OFFSET + room.BENCH)), "Workroom service moved")
	_check(not room.packer and not room.pilot and not room.parcel.visible, "Vacant workroom must be clear")
	var stand := path.to_global(Vector3(11.94, 0, -3.04))
	_check(stand.distance_to(room.target()) < 1.5, "Press out of reach")
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = player.get_child(0).shape
	clearance.collision_mask = 8
	var space := path.get_world_3d().direct_space_state
	for i in 26:
		var p := path.to_global(Vector3(0.25 + i * 0.47, 0, -3.48))
		clearance.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.714)
		_check(space.intersect_shape(clearance, 1).is_empty(), "Blocked workroom access at %d" % i)
		var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.37, p + Vector3.DOWN * 0.15, 8)
		var hit := space.intersect_ray(query)
		_check(not hit.is_empty() and hit.position.distance_to(p) <= 0.035, "Workroom floor at %d" % i)
	for i in 20:
		var t := (i + 0.5) / 20.0
		var point := path.to_global(Vector3(lerpf(-2., 0., t), -0.105 * (1. - t), -3.48))
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.2, point + Vector3.DOWN * 0.2, 8)
		var hit := space.intersect_ray(query)
		_check(not hit.is_empty() and hit.position.distance_to(point) < 0.003, "Ramp shoulder at %d" % i)
	if "--walk" in OS.get_cmdline_user_args():
		player.global_position = path.to_global(Vector3(-1.93, -0.092, -3.48))
		for x: float in [11.94, -1.87]:
			for step in 7 * Engine.physics_ticks_per_second:
				await physics_frame
				var local := path.to_local(player.global_position)
				var h := 0.0525 * minf(0., local.x)
				if absf(local.y - h) > 0.017 or absf(local.z + 3.48) > 0.025:
					_check(false, "Packing-house ramp mismatch at %s" % local)
					break
				if absf(local.x - x) < 0.035:
					break
				var speed := clampf((x - local.x) * Engine.physics_ticks_per_second, -3.45, 3.45)
				player.velocity = Vector3(speed, -0.2, 0)
				player.move_and_slide()
			_check(absf(path.to_local(player.global_position).x - x) < 0.035, "Workroom walk blocked")
	path.free()

func _run() -> void:
	pier.transform = Plan.LOCAL.translated(Vector3(107, 12, -376))
	root.add_child(pier)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.3
	capsule.radius = 0.25
	shape.shape = capsule
	shape.position.y = 0.65
	player.add_child(shape)
	player.collision_layer = 4
	player.collision_mask = 8
	root.add_child(player)
	await physics_frame
	await physics_frame
	_check(pier.get_node("Timber").collision_layer == 8, "Wharf colliders belong to the shore")
	for label in ["Deck", "Approach", "Gate", "Nursery", "Cart", "WharfShadows"]:
		var view := pier.get_node(label) as MeshInstance3D
		_check(view.mesh.get_surface_count() > 0, "Missing pier geometry " + label)
		for i in view.mesh.get_surface_count():
			_check(view.get_active_material(i) != null, "Missing material on " + label)
	_walk([Plan.RAMP + Vector3.FORWARD * 0.12, HUB, LINE, TURN, Plan.GATE])
	_walk([HUB, MARKET, Vector3(-10.8, 0, -12.8)])
	_walk([LINE, SIGHT])
	_walk([LINE, FISH_TURN, Plan.FISH])
	_walk([TURN, TICKET_STOP])
	_walk([Vector3(-3.8, 0, Plan.RECORDER.z), Plan.RECORDER + Vector3.LEFT * 0.79])
	var booth := Transform3D(Basis(Vector3.UP, Wharf.Fixtures.STALL_YAW), Wharf.Fixtures.STALL)
	var aisle := booth * Vector3(2.53, 0, -1.24)
	var storage := booth * Vector3(-1.13, 0, -1.24)
	_walk([Vector3(-5.33, 0, -16.62), aisle])
	_check(_floor_at(Plan.FLORIST), "Florist must stand on the timber riser")
	_sweep(Plan.FLORIST, booth * Vector3(.42, .29, -1.24), true)
	_sweep(MARKET, Plan.FLORIST, false)
	_sweep(TICKET_STOP, Plan.TICKET, false)
	_sweep(Vector3(-3.8, 0, Plan.RECORDER.z), Plan.RECORDER, false)
	_sweep(Vector3(-3.8, 0, -4.22), Vector3(-5.45, 0, -4.22), false)
	_sweep(Vector3(-8.55, 0, -12.75), Vector3(-8.55, 0, -10.95), false)
	_sweep(Vector3(-1.86, 0, -17.72), Vector3(-0.85, 0, -17.72), false)
	_sweep(Vector3(0, 0, -16), Vector3(0, 0, -18.25), false)
	_sweep(Plan.GATE, Plan.GATE + Vector3.RIGHT * 1.5, true)
	_sweep(Plan.FISH, Plan.FISH + Vector3.FORWARD, true)
	for point: Vector3 in [Vector3(-1.65, 0, -1), Vector3(-2.33, 0, -10), Vector3(-13.37, 0, -14)]:
		_check(Wharf.on_deck(point) and _floor_at(point), "Edge does not follow the boards at %s" % point)
	for point: Vector3 in [Vector3(-1.65, 0, -10), Vector3(-5.73, 0, -7), Vector3(-5, 0, -20.61)]:
		_check(not Wharf.on_deck(point) and not _floor_at(point), "Collision hangs over water at %s" % point)
	if "--walk" in OS.get_cmdline_user_args():
		await _travel([aisle, Plan.FLORIST, storage, Plan.FLORIST, aisle])
		var shore := Plan.RAMP + Vector3.FORWARD * 0.12
		await _travel([shore, HUB, MARKET, Vector3(-10.8, 0, -12.8), MARKET, HUB,
			LINE, SIGHT, TURN, TICKET_STOP, TURN, Plan.GATE, LINE, FISH_TURN, Plan.FISH,
			FISH_TURN, LINE, HUB, shore])
	await _workroom()
	if errors.is_empty():
		print("PIER 03 WHARF PASS · %d probes, swept approach, shop, punch, gate, fishing, aisle, cooperative ramp and return" % probes)
	player.free()
	pier.free()
	quit(0 if errors.is_empty() else 1)
