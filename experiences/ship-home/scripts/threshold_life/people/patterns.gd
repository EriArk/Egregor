# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local, in-memory glTF scene for the cast. This consumes the installed
## player art, not avatar.get, the wardrobe cache or any pilot descriptor.
## Pass only the selected geometry to Godot. The body alone has 46 fitting
## corrective targets on three surfaces; expanding those per extra would
## dwarf the rest of the island. Preserve skinning and the real facial rig.
const Presenter = preload("res://addons/avatar/avatar_presenter.gd")
const Cast = preload("cast.gd")
const RIG := "trainer-humanoid-54-v1"
const BODY := "Trainer_Body"
const MOUTH := "Face_Mouth"
const MAX_BYTES := 67108936
const EYES := ["white","iris","rim","brow"]
const CONTROLS := ["mouth_flat","mouth_smile","mouth_frown","mouth_smirk","mouth_open",
		"mouth_laugh","mouth_tense","mouth_cat_smile","brow_raise","brow_angry",
		"brow_worry","eyes_soft","eyes_wide","brow_asymmetric","eyes_half",
		"eyes_closed","gaze_left","gaze_right","gaze_up","gaze_down"]
var root := ""
var manifest := {}
var face := {}
var surfaces := {}
var binds := PackedByteArray()
var failed := ""
var _data := {"asset":{"version":"2.0"}, "scene":0, "scenes":[{"nodes":[]}],
		"nodes":[], "meshes":[], "skins":[], "materials":[], "accessors":[],
		"bufferViews":[], "buffers":[{"byteLength":0}]}
var _binary := PackedByteArray()
var _source := {}
var _bytes := PackedByteArray()
var _start := 0
var _views := {}
var _indices := {}
var _materials := {}

static func location() -> String:
	# The native launcher deliberately removes its own environment override.
	# In standalone builds godot(.exe) and avatar/ are always siblings.
	var bin_dir := OS.get_executable_path().get_base_dir()
	var paths := [bin_dir.path_join("avatar"), OS.get_environment("TRAINEROS_AVATAR_PACK"),
			ProjectSettings.globalize_path("res://").path_join("../avatar").simplify_path(),
			bin_dir.path_join("../share/traineros/avatar/packs/trainer-avatar-1").simplify_path()]
	for path: String in paths:
		if path.is_absolute_path() and FileAccess.file_exists(path.path_join("manifest.json")):
			return path
	return ""

func _read(file: String, digest: String) -> PackedByteArray:
	if file.is_empty() or file.get_file() != file or digest.length() != 64:
		return PackedByteArray()
	var path := root.path_join(file)
	if FileAccess.file_exists(path + ".tav"):
		path += ".tav"
	var stream := FileAccess.open(path, FileAccess.READ)
	if not stream or stream.get_length() > MAX_BYTES:
		return PackedByteArray()
	var bytes := stream.get_buffer(stream.get_length())
	if path.ends_with(".tav"):
		bytes = Presenter._resource_bytes(bytes)
	return bytes if _matches(bytes,digest) else PackedByteArray()

static func _matches(bytes: PackedByteArray, digest: String) -> bool:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	return not bytes.is_empty() and hash.update(bytes) == OK and hash.finish().hex_encode() == digest

func image(file: String, width: int) -> ImageTexture:
	var bytes := _read(file, manifest.files.get(file,""))
	var pixels := Image.new()
	if bytes.is_empty() or pixels.load_png_from_buffer(bytes) != OK:
		return null
	if pixels.get_width() > width:
		pixels.resize(width,width,Image.INTERPOLATE_BILINEAR)
	pixels.generate_mipmaps()
	return ImageTexture.create_from_image(pixels)

func _open(file: String, digest: String) -> bool:
	_views.clear()
	_indices.clear()
	_materials.clear()
	_source = {}
	_bytes = _read(file,digest)
	if _bytes.size() < 28 or _bytes.decode_u32(0) != 0x46546c67 or _bytes.decode_u32(4) != 2:
		return false
	_start = 28 + _bytes.decode_u32(12)
	if _start >= _bytes.size() or _bytes.decode_u32(8) != _bytes.size():
		return false
	var doc: Variant = JSON.parse_string(_bytes.slice(20,_start-8).get_string_from_utf8())
	if not doc is Dictionary or not doc.has_all(["skins","nodes","meshes","bufferViews","accessors","materials"]):
		return false
	_source = doc
	if doc.skins.size() != 1 or doc.skins[0].joints.size() != 54:
		return false
	var skin: Dictionary = doc.skins[0]
	var joints: Array = skin.joints
	var accessor: Dictionary = doc.accessors[int(skin.inverseBindMatrices)]
	var view: Dictionary = doc.bufferViews[int(accessor.bufferView)]
	var offset: int = _start + view.get("byteOffset",0)
	var matrices := _bytes.slice(offset,offset + int(view.byteLength))
	if matrices.size() != 54 * 64:
		return false
	if binds.is_empty():
		binds = matrices
	else:
		if binds != matrices:
			return false
		for i in joints.size():
			if doc.nodes[int(joints[i])].name != _data.nodes[int(_data.skins[0].joints[i])].name:
				return false
	return true

func _view(index: int) -> int:
	if not _views.has(index):
		var view: Dictionary = _source.bufferViews[index].duplicate()
		var begin: int = _start + view.get("byteOffset",0)
		var end := begin + int(view.byteLength)
		if begin < _start or end > _bytes.size() or view.buffer != 0:
			failed = "buffer range"
			return -1
		view.byteOffset = _binary.size()
		_binary.append_array(_bytes.slice(begin,end))
		while _binary.size() % 4:
			_binary.append(0)
		_views[index] = _data.bufferViews.size()
		_data.bufferViews.append(view)
	return _views[index]

func _access(index: int) -> int:
	if not _indices.has(index):
		var entry: Dictionary = _source.accessors[index].duplicate(true)
		if entry.has("bufferView"):
			entry.bufferView = _view(entry.bufferView)
		if entry.has("sparse"):
			for key: String in ["indices","values"]:
				entry.sparse[key].bufferView = _view(entry.sparse[key].bufferView)
		_indices[index] = _data.accessors.size()
		_data.accessors.append(entry)
	return _indices[index]

func _attributes(attrs: Dictionary) -> Dictionary:
	var result := {}
	for key: String in attrs:
		result[key] = _access(attrs[key])
	return result

func _material(index: int) -> int:
	if not _materials.has(index):
		var mat: Dictionary = _source.materials[index].duplicate(true)
		# Atlas and iris use one shared texture and mask each, with per-role
		# shader parameters. No duplicated 2048-pixel image for each coat.
		mat.erase("normalTexture")
		mat.get("pbrMetallicRoughness",{}).erase("baseColorTexture")
		_materials[index] = _data.materials.size()
		_data.materials.append(mat)
	return _materials[index]

# A shape without either a view or sparse data is an all-zero placeholder
# on that part, e.g. brow_raise on both whites. Keep the full channels on
# the meshes they actually move. Avoid CPU morph work on unrelated parts.
func _moves(source: Dictionary, index: int) -> bool:
	for primitive: Dictionary in source.primitives:
		for id in primitive.targets[index].values():
			var stream: Dictionary = _source.accessors[int(id)]
			if stream.has("bufferView") or stream.has("sparse"):
				return true
	return false

func _piece(index: int, label: String) -> void:
	var source: Dictionary = _source.meshes[index]
	var mesh := {"name":label, "primitives":[]}
	var shape_ids: Array[int] = []
	var names: Array = source.get("extras",{}).get("targetNames",[])
	var kept: Array[String] = []
	for i in names.size():
		if names[i] in CONTROLS and _moves(source,i):
			shape_ids.append(i)
			kept.append(names[i])
	if not kept.is_empty():
		mesh.extras = {"targetNames":kept}
		var weights := []
		weights.resize(kept.size())
		weights.fill(0.)
		mesh.weights = weights
	var dyes: Array[String] = []
	for p: Dictionary in source.primitives:
		var part := {"attributes":_attributes(p.attributes), "indices":_access(p.indices),
				"material":_material(p.material)}
		dyes.append(_source.materials[int(p.material)].name)
		if not shape_ids.is_empty():
			var targets := []
			for i in shape_ids:
				targets.append(_attributes(p.targets[i]))
			part.targets = targets
		mesh.primitives.append(part)
	surfaces[label] = dyes
	var node := {"name":label,"mesh":_data.meshes.size(),"skin":0}
	_data.meshes.append(mesh)
	if label == BODY:
		_data.nodes[int(manifest.bodyNode)] = node
	else:
		_data.scenes[0].nodes.append(_data.nodes.size())
		_data.nodes.append(node)

# The player pack's own greeting has 54 rotation channels. Leave the
# corrective weights and all translation/scale demonstration tracks out.
func _wave() -> bool:
	for clip: Dictionary in _source.animations:
		if clip.name != manifest.actions.wave:
			continue
		var wave := {"name":"Wave","channels":[],"samplers":[]}
		for channel: Dictionary in clip.channels:
			if channel.target.path != "rotation":
				continue
			var sampler: Dictionary = clip.samplers[int(channel.sampler)].duplicate()
			sampler.input = _access(sampler.input)
			sampler.output = _access(sampler.output)
			wave.channels.append({"target":channel.target,"sampler":wave.samplers.size()})
			wave.samplers.append(sampler)
		_data.animations = [wave]
		return wave.channels.size() == 54
	return false

# The SDK ships separate strands under a cap. Fit just this copy of the
# hairstyle, preserving both the bare style and all joint and UV streams.
func _fit(look: Dictionary) -> bool:
	var key: String = look.hat+"/"+look.hair
	var rules: Array = manifest.headwearFits.get(key,[])
	var hair: Dictionary = _source.nodes[int(manifest.hairNodes[look.hair])]
	if rules.is_empty() or hair.name != "hair-"+look.hair:
		return false
	var normal := _indices.duplicate()
	for patch: Dictionary in rules:
		var index := int(patch.accessor)
		var entry: Dictionary = _source.accessors[index].duplicate()
		var view: Dictionary = _source.bufferViews[int(entry.bufferView)]
		var data := _read(patch.file,patch.sha256)
		var start: int = _start + view.get("byteOffset",0) + entry.get("byteOffset",0)
		if data.size() != int(entry.count)*12 or entry.type != "VEC3" or entry.componentType != 5126 \
				or not _matches(_bytes.slice(start,start+data.size()),patch.sourceSha256):
			return false
		entry.byteOffset = 0
		entry.bufferView = _data.bufferViews.size()
		if entry.has("min"):
			entry.min = patch.min
			entry.max = patch.max
		_data.bufferViews.append({"buffer":0,"byteOffset":_binary.size(),"byteLength":data.size()})
		_binary.append_array(data)
		_indices[index] = _data.accessors.size()
		_data.accessors.append(entry)
	_piece(hair.mesh,look.hair_mesh)
	_indices = normal
	return true

func _base() -> bool:
	if not _open(manifest.template,manifest.files.get(manifest.template,"")):
		return false
	var g := _source
	if g.nodes.size() < 56 or int(manifest.bodyNode) != 54 or g.nodes[54].name != BODY \
			or g.nodes[55].name != "Trainer_Rig":
		return false
	# Preserve the complete named hierarchy, its parent and the inverse binds.
	_data.nodes = g.nodes.slice(0,56)
	_data.scenes[0].nodes.append(55)
	var skin: Dictionary = g.skins[0].duplicate()
	skin.inverseBindMatrices = _access(skin.inverseBindMatrices)
	_data.skins.append(skin)
	face = g.extras.trainerFace.duplicate(true)
	face.controls = CONTROLS.duplicate()
	_piece(manifest.preparedBodyMesh,BODY)
	var selected := {}
	selected[MOUTH] = true
	for id: String in Cast.PEOPLE:
		var look := Cast.look(id)
		selected["hair-"+look.hair] = true
		for suffix: String in EYES:
			selected["eyes-"+look.eyes+"-"+suffix] = true
	for node: Dictionary in g.nodes:
		if selected.has(node.name):
			_piece(node.mesh,node.name)
			selected.erase(node.name)
	for id: String in Cast.HATS:
		if not _fit(Cast.look(id)):
			return false
	return selected.is_empty() and _wave() and failed.is_empty()

func _assemble() -> bool:
	root = location()
	if root.is_empty():
		failed = "installed avatar directory"
		return false
	var file := FileAccess.open(root.path_join("manifest.json"),FileAccess.READ)
	if not file or file.get_length() > 65536:
		return false
	var value: Variant = JSON.parse_string(file.get_as_text())
	if not value is Dictionary or value.get("pack") != "trainer-avatar-1" or value.get("rig") != RIG \
			or value.get("forward") != "+Z" or value.get("schema") != 1 \
			or not value.has_all(["eyeHeight","template","bodyNode","preparedBodyMesh","files",
				"wearables","hairNodes","headwearFits","actions"]):
		return false
	manifest = value
	if not _base():
		failed = "player template or facial surfaces"
		return false
	_bytes = PackedByteArray()
	for person: String in Cast.PEOPLE:
		for id: String in Cast.look(person).clothes:
			if surfaces.has(id):
				continue
			var item: Dictionary = manifest.wearables.get(id,{})
			if item.is_empty() or not _open(item.file,item.sha256) or _source.meshes.size() != 1:
				failed = "fitted garment " + id
				return false
			_piece(0,id)
	_source = {}
	_bytes = PackedByteArray()
	return failed.is_empty()

func scene() -> Node3D:
	if not _assemble():
		return null
	_data.buffers[0].byteLength = _binary.size()
	var json := JSON.stringify(_data,"",false,true).to_utf8_buffer()
	while json.size() % 4:
		json.append(32)
	var glb := PackedByteArray()
	glb.resize(20)
	glb.encode_u32(0,0x46546c67)
	glb.encode_u32(4,2)
	glb.encode_u32(8,28+json.size()+_binary.size())
	glb.encode_u32(12,json.size())
	glb.encode_u32(16,0x4e4f534a)
	glb.append_array(json)
	var end := glb.size()
	glb.resize(end+8)
	glb.encode_u32(end,_binary.size())
	glb.encode_u32(end+4,0x004e4942)
	glb.append_array(_binary)
	_binary = PackedByteArray()
	_data = {}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(glb,"",state) != OK:
		failed = "in-memory glTF"
		return null
	var model := doc.generate_scene(state) as Node3D
	if not model or not Presenter._prepare_vertex_colors(model):
		if model:
			model.free()
		failed = "player vertex colours"
		return null
	return model
