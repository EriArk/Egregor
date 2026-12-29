# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Resources live with the island, not with the current pilot. There is no
## live template in the tree and no rig or facial state shared by actors.
const Patterns = preload("patterns.gd")
const Presenter = Patterns.Presenter
const Cast = Patterns.Cast
const Palette = preload("palette.gd")
const Insignia = preload("insignia.gd")
const Finish = preload("../../story_finish.gd")
const Clips = preload("clips.gd")
const Actor = preload("actor.gd")
const EYE_HEIGHT := ShipWalker.AVATAR_EYE_HEIGHT
var stock := Actor.Work.Stock.new()
var wardrobe_lod := Actor.WardrobeLOD.new()
var clips := Clips.new()
var palette := Palette.new()
var _finish := Finish.new()
var meshes: Dictionary[String,ArrayMesh] = {}
var eye_height := 0.
var face := {}
var problem := ""
var _morphs: Dictionary[ArrayMesh,Dictionary] = {}
var _skin: Skin
var _kit_skin: Skin
var _kit_finish := StandardMaterial3D.new()
var _bones := PackedStringArray()
var _parents := PackedInt32Array()
var _rest: Array[Transform3D] = []

func prepare(host: Node3D) -> bool:
	if not problem.is_empty():
		return false
	if _skin:
		return true
	var pack := Patterns.new()
	var model := pack.scene()
	if not model:
		problem = "missing player art: " + pack.failed
	elif not palette.setup(pack):
		problem = "missing player atlas"
	elif not _capture(model,pack):
		problem = "incomplete player skin"
	elif not clips.build(host,model):
		problem = "incomplete locomotion library"
	if model:
		model.free()
	if not problem.is_empty():
		push_error("Threshold: " + problem + ". Check the installed avatar pack and SDK.")
		return false
	return true

func _capture(model: Node3D, pack: Patterns) -> bool:
	var rigs := model.find_children("*","Skeleton3D",true,false)
	if rigs.size() != 1:
		return false
	var rig := rigs[0] as Skeleton3D
	if rig.get_bone_count() != 54:
		return false
	for i in rig.get_bone_count():
		_bones.append(rig.get_bone_name(i))
		_parents.append(rig.get_bone_parent(i))
		_rest.append(rig.get_bone_rest(i))
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var id := str(part.name)
		if not pack.surfaces.has(id) or part.skin == null or part.skin.get_bind_count() != 54:
			return false
		var mesh := part.mesh as ArrayMesh
		if not mesh or mesh.get_surface_count() != pack.surfaces[id].size():
			return false
		if id == Patterns.BODY:
			_skin = part.skin
			mesh = _with_lod(mesh)
		meshes[id] = mesh
	if not _skin or meshes.size() != pack.surfaces.size():
		return false
	eye_height = pack.manifest.eyeHeight
	face = pack.face
	_kit_skin = rig.create_skin_from_rest_transforms()
	_kit_finish.vertex_color_use_as_albedo = true
	_kit_finish.vertex_color_is_srgb = true
	_kit_finish.roughness = .48
	_kit_finish.metallic = .18
	return eye_height > .5

# Supply a shared coarser index buffer for the 99k triangle skin. Keep UV
# seams separate and use only original weighted vertices. No resampling of
# normals, joints or weights. Small inset surfaces stay intact at all ranges.
static func _with_lod(mesh: ArrayMesh) -> ArrayMesh:
	if DisplayServer.get_name() == "headless":
		return mesh
	var result := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var lods := {}
		if mesh.surface_get_array_index_len(i) > 90000:
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var src: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var bones: Variant = arrays[Mesh.ARRAY_BONES]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var remap := PackedInt32Array()
			remap.resize(points.size())
			var clusters := {}
			for j in points.size():
				var cell := Vector3i((points[j] * 70.).round())
				var first: int = clusters.get(cell,-1)
				if first == -1:
					clusters[cell] = j
					first = j
				# Avoid welding knuckles together or folding opposite sides of
				# the ear into each other when elbows and hands are animated.
				var same: bool = bones[j*4] == bones[first*4] and normals[j].dot(normals[first]) > .73
				remap[j] = first if same and uv[j].distance_squared_to(uv[first]) < .004 else j
			var dst := PackedInt32Array()
			for j in range(0,src.size(),3):
				var a := remap[src[j]]
				var b := remap[src[j+1]]
				var c := remap[src[j+2]]
				if a != b and a != c and b != c:
					dst.append(a)
					dst.append(b)
					dst.append(c)
			if dst.size() > 0 and dst.size() < src.size():
				lods[.014] = dst
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
		result.surface_set_material(i,mesh.surface_get_material(i))
	return result

func _skeleton() -> Skeleton3D:
	var rig := Skeleton3D.new()
	rig.name = "Skeleton3D"
	for bone in _bones:
		rig.add_bone(bone)
	for i in _bones.size():
		rig.set_bone_parent(i,_parents[i])
		rig.set_bone_rest(i,_rest[i])
	rig.reset_bone_poses()
	return rig

func _attach(rig: Skeleton3D, id: String, mesh: ArrayMesh, skin: Skin) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = mesh
	node.skin = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-.62,-.25,-.55),Vector3(1.24,1.48,1.21))
	rig.add_child(node)
	node.skeleton = NodePath("..")
	return node

# On Compatibility the SDK evaluates small facial meshes on the CPU. A
# second actor with this mesh can reuse the immutable sparse changes. Give
# the SDK its own output buffer and material slots for each performance.
func _reuse(model: Presenter, part: MeshInstance3D, mesh: ArrayMesh) -> void:
	if not _morphs.has(mesh):
		return
	var cached := _morphs[mesh]
	var surfaces := []
	for surface: Dictionary in cached.surfaces:
		surfaces.append(surface.duplicate())
	var output := ArrayMesh.new()
	model._cpu_faces[part.get_instance_id()] = {"instance":part,"mesh":output,
			"names":cached.names,"surfaces":surfaces}
	part.mesh = output

func _remember(model: Presenter, part: MeshInstance3D, mesh: ArrayMesh) -> void:
	var cpu: Dictionary = model._cpu_faces.get(part.get_instance_id(),{})
	if cpu.is_empty():
		return
	if not _morphs.has(mesh):
		var surfaces := []
		for surface: Dictionary in cpu.surfaces:
			surfaces.append(surface.duplicate())
		_morphs[mesh] = {"names":cpu.names,"surfaces":surfaces}
	# Rebuilding the dynamic mesh after a blink can clear its override slots.
	# Keep the same material inside the actor's CPU output, too.
	for i in cpu.surfaces.size():
		cpu.surfaces[i].material = part.get_active_material(i)

func present(parent: Node3D, look: Dictionary) -> Presenter:
	var model := Presenter.new()
	model.name = "Wanderer"
	model.eye_height = eye_height
	model.scale = Vector3.ONE * (EYE_HEIGHT * float(look.size) / eye_height)
	var rig := _skeleton()
	model.add_child(rig)
	var selected: Array = [Patterns.BODY,Patterns.MOUTH,look.hair_mesh]
	for suffix: String in Patterns.EYES:
		selected.append("eyes-"+look.eyes+"-"+suffix)
	selected.append_array(look.clothes)
	for id: String in selected:
		var part := _attach(rig,id,meshes[id],_skin)
		_reuse(model,part,meshes[id])
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.add_animation_library(&"",clips.library)
	model.add_child(player)
	model.animation_player = player
	# Use the SDK's facial binding including its compatibility-renderer
	# mouth and eyelid fallback. Overrides belong to these instances only.
	model._bind_face(face)
	for id: String in selected:
		var part := rig.get_node(NodePath(id)) as MeshInstance3D
		palette.dress(part,meshes[id],id,look)
		_remember(model,part,meshes[id])
	# Preserve the game's existing pilot light response on clothes and hair.
	_finish.pilot(model)
	var extra := _attach(rig,"DutyKit",Insignia.new().build(rig,look),_kit_skin)
	extra.material_override = _kit_finish
	if parent is Actor:
		var actor := parent as Actor
		actor.stock = stock
		actor.far_outfit = wardrobe_lod.bind(rig, look, EYE_HEIGHT * float(look.size))
	parent.add_child(model)
	model.set_expression(look.expression,.46,0.)
	model.set_process(false)
	return model
