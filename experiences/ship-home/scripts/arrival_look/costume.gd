# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One reversible set of local presentation changes on one SDK model.
## Keep the original body, its patched skin, corrective proxies, animation
## targets and every attachment on the live skeleton.
const Pieces = preload("pieces.gd")
const Presenter = Pieces.Presenter
const GROUP := "ArrivalLook"
const PART := &"_arrival_part"
var model: Node3D
var rig: Skeleton3D
var body: MeshInstance3D
var group: Node3D
var pack: Pieces
var look := {}
var styled := false
var _concealed: Array[MeshInstance3D] = []
var _original := []
var _skin := []
var _bindings := {}
var _faces := {}
var _correctives := {}
var _saved_bindings := {}
var _saved_faces := {}
var _saved_weights := {}
var _paused := {}


static func _attached(part: Node, root: Node) -> bool:
	var p := part.get_parent()
	while p and p != root:
		if p is BoneAttachment3D:
			return true
		p = p.get_parent()
	return false


static func find_body(root: Node3D) -> MeshInstance3D:
	for part: MeshInstance3D in root.find_children(Pieces.BODY, "MeshInstance3D", true, false):
		if part.mesh and part.skin and part.skin.get_bind_count() == 54 and not _attached(part, root):
			return part
	return null


func _replaced(part: MeshInstance3D) -> bool:
	if part == body or not part.mesh or _attached(part, model) or group.is_ancestor_of(part):
		return false
	var id := String(part.name)
	if id == Pieces.MOUTH or id.begins_with("eyes-") or id.begins_with("hair-"):
		return true
	if styled or id == Pieces.Look.FlightSet.NODE:
		return false
	# Workshop SKUs contain dots. Imported node names can have a sanitised
	# separator. Match the installed garment, never a hand/head attachment.
	return id in ["shirt", "shorts", "shoes"] or pack.manifest.wearables.has(id) \
			or pack.manifest.wearables.has(id.replace("_", "."))


# Keep the node names the existing fitting station and shop use to mask a
# slot. The mesh and local choice still have their own canonical part ID.
func _slot(id: String, worn: Array) -> String:
	var slot: String = pack.manifest.wearables.get(id, {}).get("slot", "")
	var index := ["top", "bottom", "socks", "shoes"].find(slot)
	if index < 0 or index >= worn.size():
		return id
	var prior := String(worn[index])
	if prior in ["tank", "base-shorts", "sandals"]:
		return prior
	if pack.manifest.wearables.has(prior) and pack.manifest.wearables[prior].slot == slot:
		return prior.replace(".", "_")
	return ["shirt", "shorts", id, "shoes"][index]


func stage(source: Node3D, skeleton: Skeleton3D, pieces: Pieces, value: Dictionary,
		keep_clothes: bool, worn: Array, still := false) -> bool:
	model = source
	rig = skeleton
	body = find_body(model)
	pack = pieces
	look = value.duplicate()
	styled = keep_clothes
	if not body or body.material_override or rig.get_concatenated_bone_names() != pack._bones \
			or body.mesh.get_surface_count() != pack.surfaces[Pieces.BODY].size():
		return false
	# A changed palette must not recolour an existing actor or an older
	# portrait while the next set is still being prepared.
	for role: String in pack._inks:
		pack._inks[role] = pack._inks[role].duplicate()
	var contrast := pack.colours(look)
	for role: String in pack.surfaces[Pieces.BODY]:
		if not pack._inks.has(role):
			return false
		_skin.append(pack._inks[role])
	group = Node3D.new()
	group.name = GROUP
	var ids := Pieces.selected(look, styled)
	ids.erase(Pieces.BODY)
	if not still:
		ids.append("eyes-" + look.eyes + "-reactions")
	for id: String in ids:
		if not pack._meshes.has(id):
			dispose()
			return false
		var part := MeshInstance3D.new()
		part.name = _slot(id, worn)
		part.set_meta(PART, id)
		part.mesh = pack._meshes[id]
		part.skin = pack._skin
		part.layers = body.layers
		part.cast_shadow = body.cast_shadow
		part.custom_aabb = AABB(Vector3(-.65, -.32, -.68), Vector3(1.30, 1.56, 1.38))
		group.add_child(part)
		part.skeleton = NodePath("../..")
		pack._tint(part, id, look, contrast)
	pack._finish.pilot(group)
	if not still and model is Presenter and not _animate(model):
		dispose()
		return false
	return true


# Give the SDK a staging root containing only the new parts. In particular,
# never call _prepare_cpu_correctives on the active presenter a second time:
# that would rewrite its clips and convert its existing proxies again.
func _animate(live: Presenter) -> bool:
	var helper := Presenter.new()
	helper.add_child(group)
	var paints := {}
	for part: MeshInstance3D in group.get_children():
		var materials := []
		for i in part.mesh.get_surface_count():
			materials.append(part.get_active_material(i))
		paints[part.get_instance_id()] = materials
	helper.animation_player = AnimationPlayer.new()
	helper.add_child(helper.animation_player)
	helper._prepare_cpu_correctives(pack.face.controls)
	helper._bind_face(pack.face)
	_bindings = helper._face_bindings
	_faces = helper._cpu_faces
	_correctives = helper._cpu_correctives
	# CPU face and garment meshes lose their override slots on rebuild.
	# Both the current output and future surfaces must use the local paint.
	for entries: Dictionary in [_faces, _correctives]:
		for id in entries:
			var entry: Dictionary = entries[id]
			for i in entry.surfaces.size():
				entry.surfaces[i].material = paints[id][i]
				entry.mesh.surface_set_material(i, paints[id][i])
				entry.instance.set_surface_override_material(i, paints[id][i])
	if live._head:
		helper._head = live._head
		helper._bind_hair(rig)
		var hair := helper.get_node_or_null("HairMotion")
		if hair:
			hair.reparent(group, false)
	helper.remove_child(group)
	# The helper's own pre-draw connection dies here. The active presenter
	# already drives the compatibility buffers for its original body.
	helper.free()
	return not _bindings.is_empty() and live._face_values.has_all(_bindings.keys()) \
			and (_correctives.is_empty() or not live._cpu_correctives.is_empty())


# The SDK has already tinted the two small inset surfaces in vertex colours.
# Undo the original/reference colour ratio on these surfaces only. Sampling
# matching vertices also works with a local descriptor without a profile.
func _inset(i: int) -> Material:
	var reference := pack._meshes[Pieces.BODY].surface_get_arrays(i)
	var arrays := body.mesh.surface_get_arrays(i)
	if reference.size() < Mesh.ARRAY_MAX or arrays.size() < Mesh.ARRAY_MAX \
			or reference[Mesh.ARRAY_COLOR] == null or arrays[Mesh.ARRAY_COLOR] == null \
			or reference[Mesh.ARRAY_INDEX] == null or reference[Mesh.ARRAY_INDEX].is_empty():
		return _skin[i]
	var base: PackedColorArray = reference[Mesh.ARRAY_COLOR]
	var dyed: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if dyed.is_empty() or base.size() != dyed.size():
		return _skin[i]
	var index: int = reference[Mesh.ARRAY_INDEX][0]
	if index < 0 or index >= base.size():
		return _skin[i]
	var a := base[index]
	var b := dyed[index]
	if a == b:
		return _skin[i]
	if DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		a = a.srgb_to_linear()
		b = b.srgb_to_linear()
	var ratio := Vector3(a.r / maxf(.001, b.r), a.g / maxf(.001, b.g), a.b / maxf(.001, b.b))
	var material := _skin[i].duplicate() as ShaderMaterial
	var tone: Vector3 = material.get_shader_parameter("complexion")
	material.set_shader_parameter("complexion", tone * ratio)
	return material


func _body_materials(restoring: bool) -> void:
	var cpu := {}
	if model is Presenter:
		cpu = model._cpu_correctives.get(body.get_instance_id(), {})
	# The live mesh, its next CPU rebuild and the instance finish can differ.
	# Capture every slot before changing any surface, and set overrides last.
	if not restoring:
		for i in _skin.size():
			_original.append([body.get_surface_override_material(i), body.mesh.surface_get_material(i),
				null if cpu.is_empty() else cpu.surfaces[i].material])
	var overrides := []
	for i in _skin.size():
		var paint: Material = _original[i][0] if restoring else (_skin[i] if i == 0 else _inset(i))
		overrides.append(paint)
		if not cpu.is_empty():
			cpu.surfaces[i].material = _original[i][2] if restoring else paint
			cpu.mesh.surface_set_material(i, _original[i][1] if restoring else paint)
	for i in overrides.size():
		body.set_surface_override_material(i, overrides[i])


# Compatibility rebuilds clear every surface, including instance overrides.
# In particular Story can have finished the two eyelid insets as skin.
static func _remember(entry: Dictionary, slots: Array) -> void:
	var part: MeshInstance3D = entry.instance
	for i in entry.surfaces.size():
		var material := part.get_surface_override_material(i)
		if material:
			slots.append([part, i, material])


static func _restore_slots(slots: Array) -> void:
	for slot: Array in slots:
		slot[0].set_surface_override_material(slot[1], slot[2])


static func settle_restored(live: Presenter) -> void:
	# Rebinding the original pose marks its corrective buffers dirty. Flush
	# these once before handing the model back, with no deferred callbacks.
	var slots := []
	for entry: Dictionary in live._cpu_correctives.values():
		if entry.proxy.dirty:
			_remember(entry, slots)
	if not slots.is_empty():
		live._update_cpu_correctives()
		_restore_slots(slots)


func _face(live: Presenter, bindings: Dictionary, outputs: Dictionary, previous := {}) -> void:
	live._face_bindings = bindings
	live._cpu_faces = outputs
	var dirty := {}
	for key: String in bindings:
		var weight: float = live._face_values.get(key, 0.0)
		if previous.has(key) and previous[key] == weight:
			continue
		for pair: Array in bindings[key]:
			var id: int = pair[0].get_instance_id()
			if outputs.has(id):
				dirty[id] = true
			else:
				pair[0].set_blend_shape_value(pair[1], weight)
	if not dirty.is_empty():
		var slots := []
		for id in dirty:
			_remember(outputs[id], slots)
		live._update_cpu_faces(dirty)
		_restore_slots(slots)


func install() -> void:
	for part: MeshInstance3D in model.get_child(0).find_children("*", "MeshInstance3D", true, false):
		if part.visible and _replaced(part):
			_concealed.append(part)
			part.hide()
			# The compatibility renderer rebuilds dirty meshes even while
			# hidden. Keep the SDK proxies intact but park their buffers.
			var id := part.get_instance_id()
			if model is Presenter and model._cpu_correctives.has(id):
				_paused[id] = model._cpu_correctives[id]
				model._cpu_correctives.erase(id)
	_body_materials(false)
	rig.add_child(group)
	if model is Presenter:
		_saved_bindings = model._face_bindings
		_saved_faces = model._cpu_faces
		_saved_weights = model._face_values.duplicate()
		model._cpu_correctives.merge(_correctives)
		_face(model, _bindings, _faces)


func dispose() -> void:
	if is_instance_valid(group):
		group.free()
	group = null


func restore() -> void:
	if is_instance_valid(model) and is_instance_valid(body):
		if model is Presenter:
			for id in _correctives:
				model._cpu_correctives.erase(id)
			model._cpu_correctives.merge(_paused)
			_face(model, _saved_bindings, _saved_faces, _saved_weights)
		_body_materials(true)
		for part in _concealed:
			if is_instance_valid(part) and model.is_ancestor_of(part):
				part.show()
	dispose()


# A fitting duplicate must not borrow a live CPU output buffer. The
# reference mesh has zero motion and the original (untinted) vertex colours.
func freeze(copy: Node3D) -> void:
	var portrait_body := find_body(copy)
	if not portrait_body:
		return
	var branch := copy.find_child(String(GROUP), true, false)
	if not branch:
		return
	branch.set_meta(&"_arrival_still", true)
	for socket: BoneAttachment3D in copy.find_children("CourtPack", "BoneAttachment3D", true, false):
		socket.free()
	portrait_body.mesh = pack._meshes[Pieces.BODY]
	portrait_body.skin = pack._skin
	for i in _skin.size():
		portrait_body.set_surface_override_material(i, _skin[i])
	for original in group.get_children():
		if not original is MeshInstance3D:
			continue
		var id: String = original.get_meta(PART, "")
		var piece := branch.get_node_or_null(NodePath(String(original.name))) as MeshInstance3D
		if not piece or not pack._meshes.has(id):
			continue
		piece.mesh = pack._meshes[id]
		piece.skin = pack._skin
		for i in piece.get_blend_shape_count():
			piece.set_blend_shape_value(i, 0.0)
		for i in piece.mesh.get_surface_count():
			piece.set_surface_override_material(i, original.get_active_material(i))
