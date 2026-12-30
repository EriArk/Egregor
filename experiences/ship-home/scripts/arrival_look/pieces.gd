# SPDX-License-Identifier: GPL-3.0-or-later
extends "../threshold_life/people/patterns.gd"
## Use the cast's installed-pack reader, integrity checks, inverse binds and
## vertex colour conversion. The editor imports a neutral catalogue. A
## confirmed fitting imports only the selected parts, with moving channels.
const Look = preload("adapter.gd")
const Palette = preload("../threshold_life/people/palette.gd")
const Finish = preload("../story_finish.gd")
const GARMENTS := ["everyday-tee", "denim-breeches", "sundress", "ankle-socks", "canvas-shoes"]
var _meshes: Dictionary[String, ArrayMesh] = {}
var _skin: Skin
var _bones := &""
var _paint := Palette.new()
var _finish := Finish.new()
var _inks := {}
var _wearing := {}
var _live := {}
var _keep_clothes := false
var _hat := ""


func _assemble() -> bool:
	root = location()
	if root.is_empty():
		return false
	var file := FileAccess.open(root.path_join("manifest.json"), FileAccess.READ)
	if not file or file.get_length() > 65536:
		return false
	var info: Variant = JSON.parse_string(file.get_as_text())
	if not info is Dictionary or info.get("schema") != 1 or info.get("pack") != Look.START.pack \
			or info.get("rig") != RIG or info.get("forward") != "+Z" or info.get("bodyNode") != 54 \
			or not info.get("template") is String or not info.get("files") is Dictionary \
			or not info.get("wearables") is Dictionary or not info.has("preparedBodyMesh"):
		return false
	manifest = info
	if not _open(manifest.template, manifest.files.get(manifest.template, "")):
		return false
	var nodes: Array = _source.nodes
	if nodes.size() < 56 or nodes[54].name != BODY or nodes[55].name != "Trainer_Rig":
		return false
	_data.nodes = nodes.slice(0, 56)
	_data.scenes[0].nodes.append(55)
	var skin: Dictionary = _source.skins[0].duplicate()
	skin.inverseBindMatrices = _access(skin.inverseBindMatrices)
	_data.skins.append(skin)
	# The walking body keeps its SDK weights and correctives. This neutral
	# body is the reference for the two still cameras and fitting copies.
	if _live.is_empty():
		for mesh: Dictionary in _source.meshes:
			mesh.erase("extras")
	else:
		face = _source.get("extras", {}).get("trainerFace", {})
		if face.get("schema") != 1 or not face.get("controls") is Array:
			return false
	var body_index := int(manifest.preparedBodyMesh)
	if body_index < 0 or body_index >= _source.meshes.size():
		return false
	_piece(body_index, BODY)
	var wanted := {}
	wanted[MOUTH] = true
	if _hat != "":
		if not manifest.get("hairNodes") is Dictionary or not manifest.hairNodes.has(_live.hair) \
				or not manifest.get("headwearFits") is Dictionary \
				or not _fit({"hair": _live.hair, "hair_mesh": "hair-" + _live.hair, "hat": _hat}):
			return false
	else:
		for hair: String in Look.CHOICES.hair:
			if _live.is_empty() or _live.hair == hair:
				wanted["hair-" + hair] = true
	for eyes: String in Look.CHOICES.eyes:
		if not _live.is_empty() and eyes != _live.eyes:
			continue
		for layer: String in EYES:
			wanted["eyes-" + eyes + "-" + layer] = true
		if not _live.is_empty():
			wanted["eyes-" + eyes + "-reactions"] = true
	for node: Dictionary in nodes:
		if wanted.erase(node.get("name", "")):
			var mesh_index := int(node.get("mesh", -1))
			if mesh_index < 0 or mesh_index >= _source.meshes.size():
				return false
			_piece(mesh_index, node.name)
	if not wanted.is_empty() or not failed.is_empty():
		return false
	_source = {}
	_bytes = PackedByteArray()
	for id: String in GARMENTS:
		if not _live.is_empty() and id not in selected(_live, _keep_clothes):
			continue
		var item: Dictionary = manifest.wearables.get(id, {})
		if not item.has_all(["file", "sha256"]) or not _open(item.file, item.sha256) \
				or _source.meshes.size() != 1:
			return false
		_piece(0, id)
	_source = {}
	_bytes = PackedByteArray()
	return failed.is_empty()


# Keep the cast reader's validated streams. Its extras normally use just
# conversational shapes. The player also needs glyphs, hair and fabric.
func _piece(index: int, label: String) -> void:
	super._piece(index, label)
	if _live.is_empty() or label == BODY or not failed.is_empty():
		return
	if label.begins_with("hair-") and _hat.ends_with("helmet"):
		return
	var original: Dictionary = _source.meshes[index]
	var names: Array = original.get("extras", {}).get("targetNames", [])
	var output: Dictionary = _data.meshes.back()
	for i in names.size():
		if names[i] in CONTROLS or not _moves(original, i):
			continue
		if not output.has("extras"):
			output.extras = {"targetNames": []}
			output.weights = []
		output.extras.targetNames.append(names[i])
		output.weights.append(0.0)
		for j in output.primitives.size():
			var p: Dictionary = output.primitives[j]
			if not p.has("targets"):
				p.targets = []
			p.targets.append(_attributes(original.primitives[j].targets[i]))


func prepare(live_look: Dictionary = {}, keep_clothes := false, hat := "") -> bool:
	_live = live_look.duplicate()
	_keep_clothes = keep_clothes
	_hat = hat
	var source := scene()
	if not source:
		return false
	var complete := _capture(source)
	source.free()
	if not complete or not _paint.setup(self):
		return false
	# One material of each kind belongs solely to this fitting. Reuse the
	# island shader for painted skin, the eyelid transition and the iris.
	var neutral := {"skin": Color.WHITE, "iris": Color.WHITE, "fabric": Color.WHITE}
	for role: String in ["Body", "Face skin transition", "Original painted iris"]:
		_inks[role] = _paint._portrait(role, neutral)
	return true


func _capture(source: Node3D) -> bool:
	var rigs := source.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		return false
	var rig := rigs[0] as Skeleton3D
	if rig.get_bone_count() != 54:
		return false
	_bones = StringName(rig.get_concatenated_bone_names())
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var id := String(part.name)
		if not surfaces.has(id) or not part.skin or part.skin.get_bind_count() != 54 \
				or not part.mesh is ArrayMesh or part.mesh.get_surface_count() != surfaces[id].size():
			return false
		if id == BODY:
			_skin = part.skin
		_meshes[id] = part.mesh
	return _skin != null and _meshes.size() == surfaces.size()


## fitting_copy removes FlightOutfit and resets the pose. Its meshes may
## still share materials, dynamic face buffers and metadata with the pilot.
## Keep only the detached bare skeleton. No copied attachments enter play.
func fitting_rig(walker) -> Skeleton3D:
	if not is_instance_valid(walker) or not walker.has_method("fitting_copy") \
			or not is_instance_valid(walker.get("visual")):
		return null
	var copy: Node3D = walker.fitting_copy()
	if not is_instance_valid(copy) or copy == walker or copy == walker.visual or copy.get_parent() != null:
		return null
	var rig: Skeleton3D
	for candidate: Skeleton3D in copy.find_children("*", "Skeleton3D", true, false):
		if candidate.get_concatenated_bone_names() == _bones and not candidate.has_node("FlightOutfit"):
			rig = candidate
			break
	if rig:
		rig.get_parent().remove_child(rig)
		for child: Node in rig.get_children():
			child.free()
		rig.transform = Transform3D.IDENTITY
		rig.reset_bone_poses()
		rig.show()
	copy.free()
	return rig


static func _linear(hex: String) -> Vector3:
	var colour := Color(hex).srgb_to_linear()
	return Vector3(colour.r, colour.g, colour.b)


func _tint(part: MeshInstance3D, id: String, look: Dictionary, contrast: float) -> void:
	var garment: Dictionary = manifest.wearables.get(id, {})
	var tint: String = garment.get("tintMaterial", "ivory" if id == "ankle-socks" else "")
	for i in part.mesh.get_surface_count():
		var role: String = surfaces[id][i]
		if _inks.has(role):
			part.set_surface_override_material(i, _inks[role])
			continue
		var base := part.mesh.surface_get_material(i) as BaseMaterial3D
		if not base:
			continue
		var paint: Color
		if id.begins_with("hair-"):
			paint = Color(look.hairColor)
		elif role == tint and not garment.is_empty():
			paint = Color(look[garment.get("tintRole", "socksColor")])
		elif role in ["Warm brown eyebrow", "Mouth Contour", "Soft warm eyelid"]:
			paint = Color(look.hairColor) if role == "Warm brown eyebrow" else base.albedo_color
			paint = paint.srgb_to_linear().darkened(1.0 - contrast).linear_to_srgb()
		else:
			continue
		# Eye variants share their source materials. Keep one dyed copy
		# per source and shade, independent of browsing history.
		var mat := _paint._dye(str(base.get_instance_id()) + "/", base, paint)
		part.set_surface_override_material(i, mat)


static func selected(look: Dictionary, keep_clothes := false) -> Array:
	var ids := [BODY, MOUTH, "hair-" + look.hair]
	if not keep_clothes:
		ids.append_array([look.top, look.socks, look.shoes])
		if look.top != "sundress":
			ids.append(look.bottom)
	for layer: String in EYES:
		ids.append("eyes-" + look.eyes + "-" + layer)
	return ids


func colours(look: Dictionary) -> float:
	for mat: ShaderMaterial in _inks.values():
		mat.set_shader_parameter("complexion", _linear(look.skinColor))
		mat.set_shader_parameter("iris", _linear(look.eyeColor))
		mat.set_shader_parameter("bottom", _linear(look.shortsColor))
	var light := Color(look.skinColor).srgb_to_linear().get_luminance()
	var contrast := clampf(sqrt(light / Color("f7d8bf").srgb_to_linear().get_luminance()), 0.12, 1.0)
	return contrast


func dress(rig: Skeleton3D, look: Dictionary) -> void:
	var ids := selected(look)
	for id: String in _wearing.keys():
		if id not in ids:
			_wearing[id].free()
			_wearing.erase(id)
	var contrast := colours(look)
	for id: String in ids:
		if not _wearing.has(id):
			var node := MeshInstance3D.new()
			node.name = id
			node.mesh = _meshes[id]
			node.skin = _skin
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rig.add_child(node)
			node.skeleton = NodePath("..")
			_wearing[id] = node
		_tint(_wearing[id], id, look, contrast)
	_finish.pilot(rig)
