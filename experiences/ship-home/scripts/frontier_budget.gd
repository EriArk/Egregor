# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One landing borrows one Atlas signal. Keep the same meshes, materials,
## contacts and near/far bounds. Release before returning it to the Atlas.
const STRATA = preload("res://shaders/biome_strata.gdshader")
# The current survey places at most 14*6 fault pieces, 4*5 offshore,
# 22*3 scree and 6*3 under the shelf. Leave unfamiliar batches intact.
const MAX_ROCKS := 192


class Batch:
	var view: MultiMeshInstance3D
	var original: MultiMesh
	var subset := MultiMesh.new()
	var anchor: Transform3D
	var stones: Array[AABB] = []
	var slots := PackedInt32Array()

	func _init(node: MultiMeshInstance3D) -> void:
		view = node
		original = view.multimesh
		anchor = view.global_transform
		var box := original.mesh.get_aabb()
		for i in original.instance_count:
			var pose := anchor * original.get_instance_transform(i)
			stones.append((pose * box).grow(.25))
		slots.resize(stones.size())
		slots.fill(-1)
		subset.transform_format = MultiMesh.TRANSFORM_3D
		subset.use_custom_data = true
		subset.use_colors = original.use_colors
		subset.mesh = original.mesh
		subset.instance_count = stones.size()
		subset.custom_aabb = view.custom_aabb

	func intact() -> bool:
		return is_instance_valid(view) and view.is_inside_tree() and view.global_transform == anchor \
			and (view.multimesh == original or view.multimesh == subset)

	func restore() -> void:
		if is_instance_valid(view) and view.multimesh == subset:
			view.multimesh = original

	func clip(planes: Array[Plane]) -> void:
		var count := 0
		for i in stones.size():
			var box := stones[i]
			var outside := false
			for plane in planes:
				# Reject only if the innermost corner is outside this plane.
				if plane.is_point_over(box.get_support(-plane.normal)):
					outside = true
					break
			if outside:
				continue
			# Preserve order and avoid buffer writes while the set is stable.
			# The rock shader uses the original local origin and yaw.
			if slots[count] != i:
				slots[count] = i
				subset.set_instance_transform(count, original.get_instance_transform(i))
				subset.set_instance_custom_data(count, original.get_instance_custom_data(i))
				if subset.use_colors:
					subset.set_instance_color(count, original.get_instance_color(i))
			count += 1
		if subset.visible_instance_count != count:
			subset.visible_instance_count = count
		if view.multimesh != subset:
			view.multimesh = subset


var _site: Node3D
var _batches: Array[Batch] = []
var _planes: Array[Plane] = []
var _hall_camera: Camera3D


func mount(island: Node3D) -> void:
	release()
	if not is_instance_valid(island) or not island.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var remaining := MAX_ROCKS
	for child in island.get_children():
		var view := child as MultiMeshInstance3D
		if not view or not view.name.ends_with("0"):
			continue
		if not view.name.begins_with("Strata_") and view.name != "Shingle0":
			continue
		# Never compact a far level, shadow caster, density-controlled or
		# visibility-parented batch. These instances have static vertices.
		if view.visibility_range_begin > 0. or view.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		if not view.custom_aabb.has_volume() or not view.visibility_parent.is_empty():
			continue
		var paint := view.material_override as ShaderMaterial
		if not paint or paint.shader != STRATA or not paint.get_shader_parameter("outcrop"):
			continue
		var data := view.multimesh
		if not data or not data.mesh or not data.use_custom_data or data.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		if data.visible_instance_count != -1 or data.instance_count < 4 or data.instance_count > remaining:
			continue
		remaining -= data.instance_count
		_batches.append(Batch.new(view))
	if _batches.is_empty():
		return
	_watch(island)


func enclose(outer: Node3D) -> void:
	release()
	# Only the distant shell and transfer apron. The lift, residents,
	# panorama, rolling stock and contacts all belong to the room itself.
	if not is_instance_valid(outer) or not outer.is_inside_tree() or not outer.visible:
		return
	if not outer is MeshInstance3D or outer.name != "OuterPort" or not outer.has_node("TransferApron"):
		return
	_hall_camera = outer.get_viewport().get_camera_3d()
	if _hall_camera:
		_watch(outer)
		outer.hide()


func _watch(site: Node3D) -> void:
	_site = site
	site.tree_exiting.connect(release, CONNECT_ONE_SHOT)
	# Physics can precede a spring-arm update, film cut, or paused photo
	# camera. Sample the actual drawing frustum after those changes.
	RenderingServer.frame_pre_draw.connect(_prepare)


func _prepare() -> void:
	var viewport := _site.get_viewport()
	var eye := viewport.get_camera_3d()
	if _batches.is_empty():
		# A separate camera (e.g. photos) can leave the pressure hull.
		_site.visible = not is_instance_valid(_hall_camera) or eye != _hall_camera
		return
	if not eye or viewport.disable_3d:
		return
	# These bounds belong to a static landing only. On an unexpected
	# move or replacement, leave the caller's new resources alone.
	for batch in _batches:
		if not batch.intact():
			release()
			return
	var planes := eye.get_frustum()
	if _planes == planes:
		return
	_planes = planes
	for batch in _batches:
		batch.clip(planes)


func release() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_prepare):
		RenderingServer.frame_pre_draw.disconnect(_prepare)
	if is_instance_valid(_site):
		if _site.tree_exiting.is_connected(release):
			_site.tree_exiting.disconnect(release)
		if _batches.is_empty():
			_site.show()
	for batch in _batches:
		batch.restore()
	_batches.clear()
	_planes.clear()
	_site = null
	_hall_camera = null
