# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Island-local resident clothes and hair. The camera selects a concrete
## mesh, independent of the animation shortlist and native index LOD bias.
## One cooperative builder per wardrobe, no process, tasks or scene copies.
const SLICE_US := 480
const MAX_BYTES := 10 * 1024 * 1024
const MIN_INDICES := 1800
const MIN_TOTAL := 9000
const MAX_VERTICES := 32000


# One indexed material surface. Work in the copy returned by
# surface_get_arrays(). A collapse always targets an existing neighbour.
# Never cluster spatially adjacent, topologically separate layers.
class Cut:
	enum { LINKS, REDUCE, PACK, TRIM, DONE }
	const MAX_RING := 16
	const MAX_CHAIN := 48
	var phase := LINKS
	var cursor := 0
	var arrays: Array
	var xyz: PackedVector3Array
	var normals: PackedVector3Array
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var dyes := PackedColorArray()
	var tangents := PackedFloat32Array()
	var bones: PackedInt32Array
	var weights: PackedFloat32Array
	var indices: PackedInt32Array
	var head := PackedInt32Array()
	var link := PackedInt32Array()
	var seen := PackedInt32Array()
	var around := PackedInt32Array()
	var fixed := PackedByteArray()
	var radius_sq: float
	var removed := 0
	var count := 0

	func begin(streams: Array, radius: float) -> bool:
		if streams.size() != Mesh.ARRAY_MAX or not is_finite(radius) or radius <= 0.:
			return false
		arrays = streams
		if not arrays[Mesh.ARRAY_INDEX] is PackedInt32Array or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			return false
		indices = arrays[Mesh.ARRAY_INDEX]
		xyz = arrays[Mesh.ARRAY_VERTEX]
		var n := xyz.size()
		if not n or indices.is_empty() or indices.size() % 3 or n > MAX_VERTICES:
			return false
		if indices.size() < MIN_INDICES:
			phase = DONE
			return true
		if not arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array or not arrays[Mesh.ARRAY_BONES] is PackedInt32Array \
				or not arrays[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
			return false
		bones = arrays[Mesh.ARRAY_BONES]
		weights = arrays[Mesh.ARRAY_WEIGHTS]
		normals = arrays[Mesh.ARRAY_NORMAL]
		if bones.size() != 4 * n or weights.size() != 4 * n or normals.size() != n:
			return false
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			uv = arrays[Mesh.ARRAY_TEX_UV]
		if arrays[Mesh.ARRAY_TEX_UV2] != null:
			uv2 = arrays[Mesh.ARRAY_TEX_UV2]
		if arrays[Mesh.ARRAY_COLOR] != null:
			dyes = arrays[Mesh.ARRAY_COLOR]
		if arrays[Mesh.ARRAY_TANGENT] != null:
			tangents = arrays[Mesh.ARRAY_TANGENT]
		if uv.size() not in [0,n] or uv2.size() not in [0,n] or dyes.size() not in [0,n] \
				or tangents.size() not in [0,4*n]:
			return false
		head.resize(n)
		head.fill(-1)
		link.resize(indices.size())
		around.resize(n)
		seen.resize(n)
		seen.fill(0)
		fixed.resize(n)
		fixed.fill(0)
		radius_sq = radius * radius
		return true

	func _compatible(a: int, b: int) -> bool:
		if normals[a].dot(normals[b]) < .94:
			return false
		if not uv.is_empty() and uv[a].distance_squared_to(uv[b]) > .0016:
			return false
		if not uv2.is_empty() and uv2[a].distance_squared_to(uv2[b]) > .0016:
			return false
		if not dyes.is_empty():
			var delta := dyes[a] - dyes[b]
			if absf(delta.r) + absf(delta.g) + absf(delta.b) + absf(delta.a) > .18:
				return false
		var ia := 4*a
		var ib := 4*b
		if bones[ia] != bones[ib] or (not tangents.is_empty() and tangents[ia+3] != tangents[ib+3]):
			return false
		# Upper bound on total change in the four influences, including
		# reordered secondary bones. Preserve the entire surviving tuple.
		var error := 0.
		for k in 4:
			var x := weights[ia+k]
			var y := weights[ib+k]
			error += absf(x-y) if bones[ia+k] == bones[ib+k] else x+y
		return error <= .065

	# Visit the other end of the edge. Extra common neighbours would
	# pinch another loop shut. A boundary vertex may receive a collapse
	# but is never moved itself.
	func _link_ok(v: int, target: int) -> bool:
		var c := head[target]
		var steps := 0
		while c >= 0:
			steps += 1
			if steps > MAX_CHAIN:
				return false
			var tri := c - c%3
			var a := indices[tri+(c+1)%3]
			var b := indices[tri+(c+2)%3]
			c = link[c]
			if a == b or a == target or b == target:
				continue
			if seen[a] == v+1 and around[a] != target and around[target] != a:
				return false
			if seen[b] == v+1 and around[b] != target and around[target] != b:
				return false
		return true

	func _faces_ok(v: int, target: int) -> bool:
		var a := around[target]
		while around[a] != target:
			var b := around[a]
			var edge := xyz[b] - xyz[a]
			var old := edge.cross(xyz[v] - xyz[a])
			var after := edge.cross(xyz[target] - xyz[a])
			var facing := old.dot(after)
			if facing <= old.length_squared() * .16 or facing*facing < .53 * old.length_squared() * after.length_squared():
				return false
			if not uv.is_empty():
				var seam := uv[b] - uv[a]
				var prior := seam.cross(uv[v] - uv[a])
				if absf(prior) > .000000001 and prior * seam.cross(uv[target] - uv[a]) <= 0.:
					return false
			a = b
		return true

	func _reduce(v: int) -> void:
		if fixed[v] or head[v] < 0:
			return
		# The directed fan must be one closed cycle, not a seam, border,
		# split UV island or non-manifold vertex. Lists store triangle
		# corners, so only the two endpoints need updating after a cut.
		var c := head[v]
		var last := c
		var first := -1
		var degree := 0
		var steps := 0
		while c >= 0:
			steps += 1
			if steps > MAX_CHAIN:
				return
			var tri := c - c%3
			var a := indices[tri+(c+1)%3]
			var b := indices[tri+(c+2)%3]
			last = c
			c = link[c]
			if a == b or a == v or b == v:
				continue
			if seen[a] == v+1 or degree == MAX_RING:
				return
			seen[a] = v+1
			around[a] = b
			first = a
			degree += 1
		if degree < 4:
			return
		var target := -1
		var best := radius_sq
		var u := first
		for i in degree:
			if seen[u] != v+1 or (i and u == first):
				return
			var d := xyz[v].distance_squared_to(xyz[u])
			if d < best and d > .000000000001 and _compatible(v,u):
				target = u
				best = d * (.6 if fixed[u] else 1.)
			u = around[u]
		if u != first or target < 0 or not _link_ok(v,target) or not _faces_ok(v,target):
			return
		c = head[v]
		while c >= 0:
			indices[c] = target
			c = link[c]
		link[last] = head[target]
		head[target] = head[v]
		head[v] = -1
		# No accumulated drift: a survivor never moves a second time.
		fixed[target] = 1
		fixed[v] = 2
		removed += 1

	# Compact every attribute in stable source order. A shorter index list
	# alone still asks the skinning path to transform unused vertices.
	func _pack(v: int) -> void:
		if fixed[v] == 2:
			return
		head[v] = count
		if count != v:
			xyz[count] = xyz[v]
			normals[count] = normals[v]
			if not uv.is_empty():
				uv[count] = uv[v]
			if not uv2.is_empty():
				uv2[count] = uv2[v]
			if not dyes.is_empty():
				dyes[count] = dyes[v]
			for k in 4:
				bones[count*4+k] = bones[v*4+k]
				weights[count*4+k] = weights[v*4+k]
				if not tangents.is_empty():
					tangents[count*4+k] = tangents[v*4+k]
		count += 1

	func _resize() -> void:
		xyz.resize(count)
		normals.resize(count)
		bones.resize(count*4)
		weights.resize(count*4)
		if not uv.is_empty():
			uv.resize(count)
		if not uv2.is_empty():
			uv2.resize(count)
		if not dyes.is_empty():
			dyes.resize(count)
		if not tangents.is_empty():
			tangents.resize(count*4)
		count = 0

	func block() -> bool:
		match phase:
			LINKS:
				var stop := mini(indices.size(), cursor + 240)
				for i in range(cursor,stop):
					var v := indices[i]
					if v < 0 or v >= head.size():
						return false
					link[i] = head[v]
					head[v] = i
				cursor = stop
				if cursor == indices.size():
					phase = REDUCE
					cursor = 0
			REDUCE:
				var stop := mini(xyz.size(), cursor + 12)
				for v in range(cursor,stop):
					_reduce(v)
				cursor = stop
				if cursor == xyz.size():
					phase = PACK if removed else DONE
					cursor = 0
			PACK:
				var stop := mini(xyz.size(), cursor + 48)
				for v in range(cursor,stop):
					_pack(v)
				cursor = stop
				if cursor == xyz.size():
					_resize()
					phase = TRIM
					cursor = 0
			TRIM:
				var stop := mini(indices.size(), cursor + 360)
				for i in range(cursor,stop,3):
					var a := indices[i]
					var b := indices[i+1]
					var c := indices[i+2]
					if a != b and b != c and c != a:
						indices[count] = head[a]
						indices[count+1] = head[b]
						indices[count+2] = head[c]
						count += 3
				cursor = stop
				if cursor == indices.size():
					if count <= 0 or count != indices.size() - 6*removed:
						return false
					indices.resize(count)
					arrays[Mesh.ARRAY_INDEX] = indices
					arrays[Mesh.ARRAY_VERTEX] = xyz
					arrays[Mesh.ARRAY_NORMAL] = normals
					arrays[Mesh.ARRAY_BONES] = bones
					arrays[Mesh.ARRAY_WEIGHTS] = weights
					if not uv.is_empty():
						arrays[Mesh.ARRAY_TEX_UV] = uv
					if not uv2.is_empty():
						arrays[Mesh.ARRAY_TEX_UV2] = uv2
					if not dyes.is_empty():
						arrays[Mesh.ARRAY_COLOR] = dyes
					if not tangents.is_empty():
						arrays[Mesh.ARRAY_TANGENT] = tangents
					phase = DONE
		return true


# Entries are shared across actors. Only the local outfit knows which
# nodes and material overrides belong to one resident.
class Entry:
	var source: ArrayMesh
	var far: ArrayMesh
	var tier: int
	var wanted := -1
	var done := false
	var before := 0
	var after := 0
	var bytes := 0

	func _init(mesh: ArrayMesh, level: int) -> void:
		source = mesh
		tier = level
		for i in mesh.get_surface_count():
			before += mesh.surface_get_array_index_len(i)


class Outfit:
	var nodes: Array[MeshInstance3D] = []
	var entries: Array[Entry] = []
	var height: float
	var level := 0
	var settled := true

	func restore() -> void:
		show_level(0, -1)

	func show_level(next: int, serial: int) -> void:
		if next == level and settled:
			return
		level = next
		settled = true
		for i in entries.size():
			var item := entries[i]
			var node := nodes[i]
			if not is_instance_valid(node) or not node.mesh or (node.mesh != item.source and node.mesh != item.far):
				continue
			if level >= item.tier and not item.done:
				item.wanted = serial
				settled = false
				continue
			var mesh := item.far if level >= item.tier and item.far else item.source
			if node.mesh == mesh:
				continue
			# Keep the colours assigned by Palette and StoryFinish, even
			# on a renderer which clears overrides when changing the mesh.
			var paints: Array[Material] = []
			for j in mesh.get_surface_count():
				paints.append(node.get_surface_override_material(j))
			node.mesh = mesh
			for j in paints.size():
				if node.get_surface_override_material(j) != paints[j]:
					node.set_surface_override_material(j, paints[j])


var _entries: Dictionary[ArrayMesh,Entry] = {}
var _serial := 0
var _view := Transform3D.IDENTITY
var _projection := Vector2.ZERO
var _ortho := false
var _pixels := 0.
var _border := 1.
var _last_frame := -1
var _demand := false
var _job: Entry
var _surface := 0
var _cut: Cut
var _building: ArrayMesh
var bytes := 0
var largest_slice_us := 0
var read_peak_us := 0
var upload_peak_us := 0
var cpu_peak_us := 0
var slices := 0
var work_us := 0


static func _eligible(mesh: ArrayMesh) -> bool:
	if not mesh or mesh.get_blend_shape_count() or mesh.shadow_mesh or not mesh.get_surface_count():
		return false
	var total := 0
	for i in mesh.get_surface_count():
		var format := mesh.surface_get_format(i)
		if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES \
				or mesh.surface_get_array_len(i) > MAX_VERTICES or not mesh.surface_get_array_index_len(i) \
				or format & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE \
				| Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | Mesh.ARRAY_FORMAT_CUSTOM2 | Mesh.ARRAY_FORMAT_CUSTOM3):
			return false
		total += mesh.surface_get_array_index_len(i)
	return total >= MIN_TOTAL


func bind(rig: Skeleton3D, look: Dictionary, eye_height: float) -> Outfit:
	var outfit := Outfit.new()
	outfit.height = eye_height * 1.22
	var ids: Array = look.clothes.duplicate()
	ids.append(look.hair_mesh)
	for id: String in ids:
		if id in ["Trainer_Body","DutyKit"] or id.begins_with("eyes-") or id.begins_with("Face_"):
			continue
		var part := rig.get_node_or_null(NodePath(id)) as MeshInstance3D
		if not part or not part.skin or part.skin.get_bind_count() != 54 \
				or part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var mesh := part.mesh as ArrayMesh
		if not mesh:
			continue
		if not _entries.has(mesh):
			if not _eligible(mesh):
				continue
			_entries[mesh] = Entry.new(mesh, 2 if id == look.hair_mesh else 1)
		outfit.nodes.append(part)
		outfit.entries.append(_entries[mesh])
	return outfit


# One sample per Company.tick, not per actor. Flight can own a SubViewport,
# while GameDisplay applies the scenery setting to the enclosing window.
func begin(host: Node3D) -> void:
	_serial += 1
	_demand = false
	_pixels = 0.
	if not is_instance_valid(host) or not host.is_inside_tree() or not host.is_visible_in_tree():
		return
	var view := host.get_viewport()
	var camera := view.get_camera_3d()
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return
	var window := host.get_window()
	var height := float((view as SubViewport).size.y) if view is SubViewport else float(window.size.y)
	if height <= 0. or window.mesh_lod_threshold <= 0.:
		return
	var proj := camera.get_camera_projection()
	_view = camera.get_camera_transform().affine_inverse()
	_projection = Vector2(absf(proj.x.x), absf(proj.y.y))
	_ortho = camera.projection == Camera3D.PROJECTION_ORTHOGONAL
	_pixels = .5 * height * view.scaling_3d_scale * _projection.y
	_border = clampf(1. + (window.mesh_lod_threshold - 1.) * .14, 1., 1.28)


static func tier(pixels: float, depth: float, prior: int, border: float) -> int:
	if not is_finite(pixels) or not is_finite(depth) or depth < (4.8 if prior else 5.6):
		return 0
	if pixels <= border * (82. if prior == 2 else 70.):
		return 2
	if pixels <= border * (116. if prior else 98.):
		return 1
	return 0


func observe(outfit: Outfit, feet: Vector3, close: bool) -> void:
	if not outfit:
		return
	if close or _pixels <= 0. or not feet.is_finite():
		outfit.restore()
		return
	var p := _view * (feet + Vector3.UP * (.5 * outfit.height))
	var depth := -p.z
	if depth < 4.8:
		outfit.restore()
		return
	var divisor := 1. if _ortho else depth
	# Do not schedule work for people behind the observer. This is only
	# a preparation budget, not a visibility or simulation decision.
	if (absf(p.x) - outfit.height) * _projection.x > divisor \
			or (absf(p.y) - outfit.height) * _projection.y > divisor:
		return
	outfit.show_level(tier(_pixels * outfit.height / divisor, depth, outfit.level, _border), _serial)
	_demand = _demand or not outfit.settled


func _finish(ok: bool) -> void:
	if ok and _job.after * 10 <= _job.before * 9 and bytes + _job.bytes <= MAX_BYTES:
		_job.far = _building
		bytes += _job.bytes
	_job.done = true
	_cut = null
	_building = null
	_job = null


func _store() -> void:
	var src := _job.source
	_building.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _cut.arrays)
	if _building.get_surface_count() != _surface + 1:
		_finish(false)
		return
	_building.surface_set_material(_surface, src.surface_get_material(_surface))
	_building.surface_set_name(_surface, src.surface_get_name(_surface))
	var n := _building.surface_get_array_len(_surface)
	var indices := _building.surface_get_array_index_len(_surface)
	_job.after += indices
	_job.bytes += 64*n + 4*indices
	_surface += 1
	_cut = null
	if _surface == src.get_surface_count():
		_finish(true)


# Each readback or upload is one indivisible engine call. Isolate those
# from the time-sliced CPU work and record the real peak for the lead.
func advance() -> void:
	if not _demand:
		return
	var frame := Engine.get_process_frames()
	if _last_frame == frame or _pixels <= 0.:
		return
	_last_frame = frame
	var start := Time.get_ticks_usec()
	if not _job:
		for key: ArrayMesh in _entries:
			var item := _entries[key]
			if not item.done and item.wanted == _serial and (not _job or item.before > _job.before):
				_job = item
		if not _job:
			return
		_surface = 0
		_building = ArrayMesh.new()
	var reading := not _cut
	var uploading := not reading and _cut.phase == Cut.DONE
	if reading:
		_cut = Cut.new()
		if not _cut.begin(_job.source.surface_get_arrays(_surface), .012 if _job.tier == 1 else .009):
			_finish(false)
	elif uploading:
		_store()
	else:
		while _cut.phase != Cut.DONE and Time.get_ticks_usec() - start < SLICE_US:
			if not _cut.block():
				_finish(false)
				break
	var elapsed := Time.get_ticks_usec() - start
	if reading:
		read_peak_us = maxi(read_peak_us, elapsed)
	elif uploading:
		upload_peak_us = maxi(upload_peak_us, elapsed)
	else:
		cpu_peak_us = maxi(cpu_peak_us, elapsed)
	slices += 1
	largest_slice_us = maxi(largest_slice_us, elapsed)
	work_us += elapsed
