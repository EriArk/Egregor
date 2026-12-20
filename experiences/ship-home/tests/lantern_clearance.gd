# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://tests/pier03_ferry.gd"
## Sweep the actual Willow through Lantern's geometry. The flight planner's
## inflated boxes leave no room for a moored launch, and walking colliders
## alone omit the crane, tanks, mast and overhead pier sign.
const SHELL := 1 << 24
const STEP := .10
var space: PhysicsDirectSpaceState3D

func obstacle(mesh: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = SHELL
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = mesh.mesh.create_trimesh_shape()
	shape.shape.backface_collision = true
	body.add_child(shape)
	mesh.add_child(body)

func swept(clock: int, direction: int, hull: Shape3D) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = SHELL | h.exterior.HULL_COLLISION | h.flight.WALK_LAYER
	query.shape = hull
	var start: Vector3 = h.flight.to_global(boat.cabin_origin(clock))
	var position := start
	var previous := Vector3.ZERO
	var leg := "departure" if direction > 0 else "arrival"
	check(start.distance_to(boat.global_position) < .01, "No jump at Willow " + leg)
	# Trace both legs from the pier outwards. Each chord is swept in full,
	# including the gaps between samples, without waiting out a crossing.
	for i in range(1, 121):
		var t := clock + direction*i*STEP
		var next: Vector3 = h.flight.to_global(boat.cabin_origin(t))
		query.transform = Transform3D(boat.global_basis, position)
		query.motion = next - position
		if not check((query.motion-previous).length() < .12 and (i>1 or query.motion.length()<.01),
				"Sudden change of speed on %s at %.2f" % [leg,t]):return
		if not space.intersect_shape(query,1).is_empty() or space.cast_motion(query)[0] < 1.:
			check(false,"Willow collision on %s at %.2f near %s" % [leg,t,h.flight.lantern_apron.to_local(position)])
			return
		previous = query.motion
		position = next
		if position.z-start.z > 35.:return
	check(false, "Willow failed to clear the terminal on " + leg)

func boarding(pier: MeshInstance3D) -> void:
	var bridge := boat.gangway as MeshInstance3D
	var plank := bridge.global_transform * bridge.get_aabb()
	var quay := pier.global_transform * pier.get_aabb()
	var hatch: Vector3 = boat.to_global(boat.EXIT)
	check(bridge.visible and plank.intersection(quay).size.x > .12, "Gangway lands on pier 02")
	check(absf(plank.end.y - boat.gate_world(0).y) < .13 and absf(plank.get_center().z-hatch.z)<.2
			and absf(plank.end.x-hatch.x)<.5, "Gangway joins the side hatch without a step")
	check(h.walker.is_on_floor() and h.nearby_pier()==0 and h._station()=="ferry_pier",
			"Standing at Willow's ticket machine after disembarking")

func run() -> void:
	h = load("res://main.tscn").instantiate()
	root.add_child(h)
	while not h.cabin_ready:await process_frame
	h.avatar_client.unavailable.disconnect(h._identity_lost)
	h.avatar_client.disconnect_host()
	h.store.directory = "user://willow-" + str(Time.get_ticks_usec())
	h._load_profile("rider")
	h._pause(false)
	h.flight.reset(0)
	h.store.berth = 0
	h.step_onto_pier(0)
	boat = h.lines[0]
	var pier: MeshInstance3D = boat.stops[0].get_node("Pier")
	obstacle(pier)
	for key in ["Apron", "Keel", "Portal", "House", "Siding"]:
		obstacle(h.flight.lantern_apron.get_node(key))
	var launch: MeshInstance3D = boat.get_node("Launch")
	var hull := launch.mesh.create_convex_shape(true, false)
	hull.margin = .02
	for i in 14:await physics_frame
	space = boat.get_world_3d().direct_space_state
	boarding(pier)
	var outbound := Line.service(0)
	var inbound := Line.service(outbound.arrive)
	swept(outbound.leave, 1, hull)
	swept(inbound.arrive, -1, hull)
	if errors == 0:print("PASS: Willow pier, boarding ramp, clear departure and approach at Lantern.")
	h._finish_exit(int(errors>0))
