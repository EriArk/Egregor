# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Test the owner, observer and ordinary travelling ships in the same world.
## Physics probes are in exterior coordinates, independent of the room scale.
const Exterior = preload("res://scripts/ship_exterior.gd")
const Model = preload("res://exterior.tscn")
const Flight = preload("res://scripts/egregore_flight.gd")
const Art = preload("res://scripts/interior.gd")
var errors: Array[String] = []
var owner: Exterior

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		errors.append(description)
		push_error(description)

func blocked(start: Vector3, end: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(start, end, Exterior.HULL_COLLISION)
	return not owner.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func refresh() -> void:
	await physics_frame
	await physics_frame

func traffic() -> void:
	var commuter := Model.instantiate() as Exterior
	root.add_child(commuter)
	var visitor := Model.instantiate() as Exterior
	visitor.detailed_ship = true
	root.add_child(visitor)
	check(commuter.get_node("Hull").find_children("*","MeshInstance3D",true,false).size()==1,
		"Ordinary traffic still uses just the proxy")
	check(commuter.wayfarer == null and visitor.wayfarer != null, "Detail is opt-in for the observer")
	check(visitor.dry_body == null and commuter.dry_body == null, "Only the owner has EVA collisions")
	check(owner.exhaust.multimesh.instance_count == 2, "Two independent exhaust mounts")
	check(owner.gravity.multimesh.instance_count == 16, "Four ring streams")
	for name: String in ["GravityForePort", "GravityForeStarboard", "GravityAftPort", "GravityAftStarboard", "ExhaustPort", "ExhaustStarboard"]:
		var a := owner.get_node("Hull").find_child(name,true,false) as Node3D
		var b := commuter.get_node("Hull").find_child(name,true,false) as Node3D
		check(a.global_transform.is_equal_approx(b.global_transform), "Unmoved "+name)
	for mesh: GeometryInstance3D in owner.find_children("*", "GeometryInstance3D", true, false):
		check(mesh.layers == Exterior.OWNER_HULL_LAYER, "Private layer on "+mesh.name)
	var pilot := owner.wayfarer.pilot
	check(not pilot.visible and not visitor.wayfarer.pilot.visible, "Empty pilot seats on entry")
	owner.set_helm_occupied(true)
	check(pilot.visible and not visitor.wayfarer.pilot.visible, "Only the occupied seat has a silhouette")
	check(pilot.layers == Exterior.OWNER_HULL_LAYER and pilot.visibility_range_end == 32.,
		"Pilot is visible only on the close exterior")
	owner.set_helm_occupied(false)
	check(not pilot.visible, "Leaving the controls clears the flight seat")
	visitor.set_bay(1.,1.)
	check(visitor.wayfarer.leaves.back().visible and not owner.wayfarer.leaves.back().visible,
		"Independent bay poses in the same world")
	visitor.queue_free()
	commuter.queue_free()

func clearance() -> void:
	await refresh()
	for i in 16:
		var at := Vector3(.56,0.,1.14) + Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16.)*.711
		check(not blocked(at+Vector3.DOWN*4.,at+Vector3.DOWN*1.21), "Open visitor shaft at "+str(at))
	for s in [-1.,1.]:
		check(blocked(Vector3(3.79*s,3.,5.),Vector3(3.79*s,.6,5.)), "Exposed drive bell")
		for z: float in [-3.72,4.24]:
			check(blocked(Vector3(3.92*s,-1.63,z),Vector3(3.92*s,-1.35,z)), "Lower gravity emitters")
		check(blocked(Vector3(6.61*s,-.48,.26),Vector3(6.03*s,-.48,.26)), "Dish rim")
		check(blocked(Vector3(2.71*s,1.94,4.45),Vector3(2.71*s,.39,4.45)), "Pylon shoe")
		check(blocked(Vector3(s*.511,-1.55,7.1),Vector3(s*.511,-1.55,4.)), "Sealed outer leaf")
		check(blocked(Vector3(s*.984,-1.6,2.65),Vector3(s*.984,-1.6,1.99)), "Sealed inner leaf")
	check(blocked(Vector3(0.,2.5,-1.5),Vector3(0.,.7,-1.5)), "Cockpit roof")
	owner.set_bay(.83,1.)
	check(not owner.wayfarer.leaves[0].visible, "Do not feed a plate through a moving door")
	owner.set_bay(0.,0.)
	owner.set_inner_door(1.)
	await refresh()
	for x in [-1.374,0.,1.374]:
		check(not blocked(Vector3(x,-1.6,2.65),Vector3(x,-1.6,2.04)), "Inner passage "+str(x))
	owner.set_inner_door(0.)
	owner.set_bay(1.,0.)
	await refresh()
	for x in [-1.45,-.56,.0,.56,1.45]:
		for y in [-2.421,-1.624,-.759]:
			check(not blocked(Vector3(x,y,2.425),Vector3(x,y,6.74)), "Launch passage "+str(Vector2(x,y)))
	check(not blocked(Vector3(.53,-2.63,8.6),Vector3(.53,-5.81,8.6)), "Kite leaves without a ramp")
	check(blocked(Vector3(.2,-2.45,4.54),Vector3(.2,-3.1,4.54)), "Real floor under the rack")

func sweep() -> void:
	# Run the imported moving surfaces through the full bend. No part
	# of the roller door may pass through a waiting vehicle or side wall.
	var hull := owner.wayfarer
	for step in 17:
		owner.set_bay(step / 16., 0.)
		await refresh()
		for i in hull.doors.size():
			var node := hull.doors[i]
			var travel: float = node.get_instance_shader_parameter("leaf_feed")
			var safe := true
			for v: Vector3 in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var run := absf(v.x) + travel
				var bend := clampf((run-hull.RAIL.x)/hull.RAIL.y, 0., PI * .5)
				var point := hull.track(run) + v.z*Vector2(sin(bend),cos(bend))
				if point.x > 1.85 or (point.x <= 1.49 and hull.DOOR_Z + point.y < 5.50):
					safe = false
					break
			check(safe, "Physical load clearance at shutter step "+str(step))
			var x: float = hull.SIDES[i] * 1.425
			check(not blocked(Vector3(x,-1.61,2.425),Vector3(x,-1.61,5.48)),
				"Collision clearance for waiting load at step "+str(step))

func ramps() -> void:
	for ground: float in [-3.83, Flight.GROUND_Y+.245, Flight.GROUND_Y, Flight.GROUND_Y-.21, -5.91]:
		owner.set_bay(1.,1.,ground)
		await refresh()
		var toe := owner.wayfarer.leaves[2].transform * Vector3(0.,.002,2.39)
		var end := Vector3(0.,ground,Exterior.BAY_SILL.z+Exterior.BAY_RUN)
		check(toe.distance_to(end) < .0002, "Ramp end on the pad "+str(toe))
		check(is_equal_approx(Exterior.bay_height(toe.z+.1,ground),ground), "Pad after the ramp")
		check(is_equal_approx(Exterior.bay_height(Exterior.BAY_SILL.z-.1,ground),Exterior.BAY_SILL.y), "Floor before the ramp")
		var height := Exterior.BAY_SILL.y
		for i in range(1,241):
			var z := Exterior.BAY_SILL.z+Exterior.BAY_RUN*i/240.
			var y := Exterior.bay_height(z,ground)
			check(absf(y-height)<.038, "No discontinuity at "+str(z))
			height=y
		for i in 3:
			var leaf := owner.wayfarer.leaves[i]
			var p := leaf.transform*Vector3(.71,.005,1.19)
			check(absf(p.y-Exterior.bay_height(p.z,ground)) < .001,"Wheels on leaf "+str(i))
			check(blocked(p+Vector3.UP*.143,p+Vector3.DOWN*.143), "Collidable leaf "+str(i))
	for t: float in [.84,.48,.33,.02,0.]:
		owner.set_bay(1.,t)
		for i in 3:
			check(owner.wayfarer.leaves[i].visible != owner.wayfarer.boards[i].disabled, "Collisions follow each segment")
	owner.set_bay(0.,0.)
	await refresh()
	check(blocked(Vector3(.681,-1.602,6.85),Vector3(.681,-1.602,4.22)), "Bay resealed after deployment")

func model_switch() -> void:
	owner.set_bay(1.,1.)
	owner.set_propulsion(.21,.67,.8)
	var reference := owner.exhaust.multimesh.get_instance_transform(0)
	var rings := owner.ring_material.shader
	owner.answer_lights(.81)
	var beacon := owner.reply_lamps.mesh
	check(owner.reply_lamps.visible, "Mounted optical signal")
	owner.hardpoints_out = true
	owner._process(.82)
	var projector := owner.emitters.multimesh.mesh
	var mount := owner.emitters.multimesh.get_instance_transform(1)
	check(is_equal_approx(owner.hardpoint_travel,1.), "Projectors reached full extension")
	# Headless Godot uses a dummy MultiMesh storage, always returning identity.
	if DisplayServer.get_name() != "headless":
		check(mount.origin.is_equal_approx(Vector3(3.85,-.38,-5.35)), "Projector datum "+str(mount))
	var art := Art.new()
	owner.switch_model(true,art)
	check(not owner.get_node("Hull").visible and owner.dry_body.collision_layer==0, "Complete Wayfarer hidden on model change")
	check(owner.hauler_body.collision_layer==Exterior.HULL_COLLISION, "Bison collisions restored")
	check(owner.ring_material.shader == preload("res://shaders/gravity_rings.gdshader"), "Bison gravity material")
	check(owner.plume_material.shader == preload("res://shaders/drive_exhaust.gdshader"), "Bison plume material")
	check(owner.emitters.multimesh.mesh is CylinderMesh, "Bison emitters restored")
	check(owner.reply_lamps.mesh != beacon, "Bison optical lamps restored")
	owner.switch_model(false,art)
	check(owner.get_node("Hull").visible and owner.dry_body.collision_layer==Exterior.HULL_COLLISION,"Wayfarer restored")
	check(owner.ring_material.shader==rings and is_equal_approx(owner.plume_material.get_shader_parameter("power"),.67*.8), "Power survives switching")
	check(owner.exhaust.multimesh.get_instance_transform(0).is_equal_approx(reference),"Original nozzle restored")
	check(not owner.wayfarer.leaves[0].visible,"Stowed on return")
	check(owner.reply_lamps.mesh == beacon and owner.reply_lamps.visible, "Beacon still pulsing")
	check(owner.emitters.multimesh.mesh == projector and owner.emitters.visible, "Projectors still deployed")
	owner.answer_lights(0.)
	owner.hardpoints_out = false
	owner._process(.82)
	check(not owner.reply_lamps.visible and not owner.emitters.visible, "Communication and projection off")

func run() -> void:
	owner=Model.instantiate() as Exterior
	owner.local_ship=true
	root.add_child(owner)
	traffic()
	await clearance()
	await sweep()
	await ramps()
	model_switch()
	owner.queue_free()
	await process_frame
	print("WAYFARER HULL ", "PASS" if errors.is_empty() else "FAIL")
	quit(int(not errors.is_empty()))
