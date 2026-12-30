# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Call sync(h, search.field(h)) after wildlife.tick and after each action.
## This renderer never asks the journal to advance or invents a second POI.
const Case = preload("case.gd")
const Trail = preload("trail.gd")
const Kit = preload("kit.gd")
const Survivor = preload("survivor.gd")
const PierPlan = preload("../pier03/plan.gd")
const ROOT := "SearchParty"
var _root: Node3D
var _pilot := ""
var _kit := Kit.new()
var _person: Survivor
var _target := Vector3.INF
var _boots: Array[MeshInstance3D] = []
var _bag: MeshInstance3D
var _gauge: MeshInstance3D
var _slip: MeshInstance3D

func clear() -> void:
	if is_instance_valid(_root): _root.free()
	_root = null
	_pilot = ""
	_target = Vector3.INF
	_person = null
	_bag = null
	_gauge = null
	_slip = null
	_boots.clear()

static func _live(node) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion() and node.is_visible_in_tree()

func _active() -> bool:
	if not _live(_root) or not _live(_root.get_parent_node_3d()): return false
	var camera := _root.get_viewport().get_camera_3d()
	return is_instance_valid(camera) and camera.get_cull_mask_value(1)

## For meet/study/relay only. Search still verifies identity, reach and sight.
func actor() -> Node3D:
	return _person if _active() and _live(_person) else null

## World point for the existing beacon. Never fall back to the scientist.
func target() -> Vector3:
	return _root.to_global(_target) if _target.is_finite() and _active() else Vector3.INF

func sync(h, field: Dictionary) -> void:
	if field.get("stage", "") not in ["search", "decide", "return", "done"]:
		clear()
		return
	var land = h.wildlife.ranges
	if not _live(land) or not land.initialized or land.contact != Case.SITE or land.model.key != Case.PLACE \
			or land.biome != "orchard" or not h.is_ancestor_of(land):
		clear()
		return
	var camera: Camera3D = land.get_viewport().get_camera_3d()
	if not camera or not camera.get_cull_mask_value(1) or not _matches(land, field):
		clear()
		return
	if not is_instance_valid(_root) or _root.get_parent() != land or h.profile != _pilot:
		clear()
		# No second draw tree if two consumers poll the same shore.
		if land.has_node(ROOT): return
		_pilot = h.profile
		_root = Node3D.new()
		_root.name = ROOT
		land.add_child(_root)
	var video := _root.get_node_or_null("/root/GameDisplay")
	var detail: float = video.scenery_scale() if video else 1.
	var eye := _root.to_local(camera.global_position)
	var visitor := _root.to_local(h.walker.global_position)
	var spring := _root.to_local(field.spring)
	var feet := _root.to_local(field.person)
	var hint: String = field.hint
	var point: Vector3 = field.target
	_target = _root.to_local(point) if hint != "" and point.is_finite() else Vector3.INF
	var search: bool = field.stage == "search"
	_tracks(land, field.boots if search else [], eye, 12. + 6. * detail)
	# Equipment stays with the loaded refuge. No second tree, pool, herd,
	# passenger, flower seller or automatic scanner discovery.
	var bower := _root.to_local(field.bower)
	var bag_open: bool = search or (field.stage == "done" and hint == "rain-bower")
	var water_open: bool = (search and hint == "person") or field.stage in ["decide", "return"] \
			or (field.stage == "done" and hint == "herd-spring")
	_bag = _equipment(land, _bag, bag_open, false, bower, spring, eye, detail)
	_gauge = _equipment(land, _gauge, water_open, true, spring, feet, eye, detail)
	_counter(h, field, search and hint == "witness", eye)
	var limit := 17. + 15. * detail + (4. if is_instance_valid(_person) else .0)
	if eye.distance_squared_to(feet) > limit * limit:
		if is_instance_valid(_person): _person.free()
		_person = null
	elif not is_instance_valid(_person):
		_person = Survivor.new()
		_root.add_child(_person)
		_person.position = feet
		_person.install(_kit, land.plan, spring, visitor, field.stage)
	else:
		_person.attend(visitor, field.stage)
	if is_instance_valid(_person) and h.walker is CharacterBody3D:
		_person.bind_walker(h.walker)

static func _matches(land, field: Dictionary) -> bool:
	for key: String in ["person", "bower", "spring"]:
		var p: Variant = field.get(key)
		if not p is Vector3 or not p.is_finite(): return false
		if key == "person": continue
		var i: int = land.rhythm.spring if key == "spring" else land.rhythm.bower
		if i < 0 or i >= land.model.points.size() or land.to_local(p).distance_to(land.model.points[i]) > .04:
			return false
	return true

func _tracks(land, signs: Array, eye: Vector3, reach: float) -> void:
	var keep: Array[MeshInstance3D] = []
	var inverse := _root.global_basis.inverse()
	for sign: Dictionary in signs:
		if keep.size() >= Trail.MAX_PRINTS: break
		if sign.kind != "boot" or sign.age < 0 or sign.age >= Case.PRINT_LIFE: continue
		var p := _root.to_local(sign.point)
		if not p.is_finite() or eye.distance_squared_to(p) > reach * reach: continue
		var heading: Vector3 = (inverse * sign.direction).slide(Vector3.UP).normalized()
		if not heading.is_finite() or heading.is_zero_approx(): continue
		# An older print can disappear at the head of the list. Key by its
		# ground position and bearing, never by its index or current age.
		var item: MeshInstance3D
		for existing in _boots:
			if not is_instance_valid(existing): continue
			var delta := (existing.position - p).slide(Vector3.UP)
			if delta.length_squared() < .0004 and existing.basis.z.dot(heading) > .999:
				item = existing
				break
		if not item:
			p.y = land.plan.floor_height(Vector2(p.x, p.z))
			if not p.is_finite(): continue
			item = _kit.boot(_root, land.plan, Transform3D(Basis.looking_at(-heading), p))
			if not item: continue
			_boots.append(item)
		if item in keep: continue
		_kit.weather(item, sign.age)
		keep.append(item)
	for old in _boots:
		if is_instance_valid(old) and old not in keep: old.free()
	_boots = keep

func _equipment(land, item: MeshInstance3D, enabled: bool, water: bool, origin: Vector3,
		avoid: Vector3, eye: Vector3, detail: float) -> MeshInstance3D:
	var idx: int = land.rhythm.spring if water else land.rhythm.bower
	var place = land.refuges.sites.get(idx)
	var reach := 10. + 9. * detail + (2. if is_instance_valid(item) else .0)
	if not enabled or eye.distance_squared_to(origin) > reach * reach or not _live(place) \
			or place.water != water or place.global_position.distance_to(_root.to_global(origin)) > .05:
		if is_instance_valid(item): item.free()
		return null
	if is_instance_valid(item): return item
	# Gaps between the actual six flower clusters and three bower trunks.
	# Stay clear of both the drinking ring and the path into the refuge.
	var away := (origin - avoid).slide(Vector3.UP).normalized()
	var offsets: Array[Vector3] = []
	var count := 6 if water else 3
	for i in count:
		var ray := Vector3.BACK.rotated(Vector3.UP, i * TAU / count)
		if water:
			if (origin + ray * 2.17).distance_to(avoid) < 1.15: continue
		elif ray.dot(away) < -.4: continue
		offsets.append(ray)
	# The gauge belongs within sight of the observer, beside the last
	# approach. The case belongs at the back of the canopy.
	var preference := -away if water else away
	offsets.sort_custom(func(a: Vector3, b: Vector3): return a.dot(preference) > b.dot(preference))
	for ray in offsets:
		var p := origin + ray * (2.17 if water else 1.57)
		var flat := Vector2(p.x, p.z)
		p.y = land.plan.floor_height(flat)
		if not p.is_finite(): continue
		if not land.plan.safe(flat, .36): continue
		var front := (avoid - p).slide(Vector3.UP).normalized() if water else -ray
		var frame := Transform3D(Basis.looking_at(-front), p)
		var result := _kit.equipment(_root, land.plan, frame, water)
		if result: return result
	return null

func _counter(h, field: Dictionary, enabled: bool, eye: Vector3) -> void:
	var worker = h.flight.quay_workers.get(h.visit_berth())
	if enabled and field.has("witness") and worker is Node3D and _live(worker) \
			and worker.identity == "orchard/florist" and _live(worker.person):
		var quay: Node3D = worker.get_parent_node_3d()
		var point: Vector3 = field.witness
		if _live(quay) and quay.to_global(PierPlan.TILL).distance_to(point) < .05 \
				and _root.to_local(point).distance_squared_to(eye) < 12. * 12.:
			if not is_instance_valid(_slip):
				var awning := Transform3D(Basis(Vector3.UP, Kit.Pier.STALL_YAW), Kit.Pier.STALL)
				_slip = _kit.testimony(_root, _root.global_transform.affine_inverse() * quay.global_transform * awning)
			return
	if is_instance_valid(_slip): _slip.free()
	_slip = null
