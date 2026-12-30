# SPDX-License-Identifier: GPL-3.0-or-later
extends TextureRect
## One still per change, in the workbench's existing product window.
const Garment = preload("../fitting_garment.gd")
const Pieces = preload("../arrival_look/pieces.gd")
const WORN := [0, 1, 3, 5]
const BASE := ["shirt", "shorts", "shoes", "hat"]
# Camera centre and vertical span in the SDK's standing pose. Leave room
# for the widest brim, the wizard's crown and the toes when turning sideways.
const FRAMES := [Vector2(.55, .79), Vector2(.31, .66), Vector2(.16, .46),
		Vector2(.89, .61), Vector2(.565, 1.32)]
var view: SubViewport
var camera: Camera3D
var model: Node3D
var actor: Node3D
var item_only := false
var rig: Skeleton3D
var garment: Garment
var source := 0
var angle := -.32
var selection := Vector3i(-1, -1, -1)
var covered: Array[MeshInstance3D] = []
var hair: MeshInstance3D
var fitted_hair: MeshInstance3D
var checked_hair := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	hide()


func clear() -> void:
	hide()
	texture = null
	if is_instance_valid(view):
		view.queue_free()
	view = null
	model = null
	actor = null
	item_only = false
	rig = null
	garment = null
	camera = null
	hair = null
	fitted_hair = null
	checked_hair = false
	covered.clear()
	source = 0
	angle = -.32
	selection = Vector3i(-1, -1, -1)


static func pilot_id(ship) -> int:
	var walker = ship.walker
	if not is_instance_valid(walker) or ship.profile.is_empty() or walker.avatar_owner != ship.profile \
			or not is_instance_valid(walker.visual) or not is_instance_valid(walker.skeleton):
		return 0
	return walker.visual.get_instance_id()


func _copy(walker) -> void:
	var copy: Node3D = walker.fitting_copy()
	if not is_instance_valid(copy) or copy == walker.visual or copy.get_parent() != null:
		return
	var rigs := copy.find_children("*", "Skeleton3D", true, false)
	var skeleton := rigs[0] as Skeleton3D if not rigs.is_empty() else null
	var arrival := copy.find_child("ArrivalLook", true, false)
	if not skeleton or skeleton.find_bone("head") < 0 or (arrival and not arrival.has_meta(&"_arrival_still")):
		copy.free()
		return
	rig = skeleton
	actor = copy
	actor.transform = Transform3D.IDENTITY
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	# Do not bring tools or training equipment into the fitting.
	for socket in copy.find_children("*", "BoneAttachment3D", true, false):
		if is_instance_valid(socket):
			socket.free()


func _setup(ship) -> void:
	source = pilot_id(ship)
	if source:
		_copy(ship.walker)
	model = Node3D.new()
	if actor:
		model.add_child(actor)
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(480, 400)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	view.add_child(model)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	for spec in [[Vector3(-27, 33, 0), 1.23, Color("fff4df")],
			[Vector3(15, -55, 0), .69, Color("d5ecff")],
			[Vector3(-25, 165, 0), 1.4, Color("b0efff")]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_energy = spec[1]
		light.light_color = spec[2]
		view.add_child(light)
	texture = view.get_texture()


# Use the pack's fitted version of the same hairstyle. Keep the copy's
# original colours and restore its unfitted hair when leaving the hat slot.
func _fit_hair() -> void:
	if checked_hair:
		return
	checked_hair = true
	var eyes := ""
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree():
			continue
		var id := String(mesh.name)
		if id.begins_with("hair-"):
			hair = mesh
		elif id.begins_with("eyes-") and id.ends_with("-white"):
			eyes = id.trim_prefix("eyes-").trim_suffix("-white")
	if not hair or not hair.mesh or eyes.is_empty():
		return
	var key := String(hair.name)
	var pack := Pieces.new()
	if not pack.prepare({"hair": key.trim_prefix("hair-"), "eyes": eyes}, true, "workshop"):
		return
	var fitted: ArrayMesh = pack._meshes.get(key)
	if not fitted or fitted.get_surface_count() != hair.mesh.get_surface_count():
		return
	fitted_hair = MeshInstance3D.new()
	fitted_hair.mesh = fitted
	fitted_hair.skin = pack._skin
	fitted_hair.transform = hair.transform
	hair.get_parent().add_child(fitted_hair)
	fitted_hair.skeleton = hair.skeleton
	for i in fitted.get_surface_count():
		fitted_hair.set_surface_override_material(i, hair.get_active_material(i))


func _conceal(look: Dictionary, worn: Array) -> void:
	var names := []
	for slot in look:
		var i := Garment.SLOTS.find(slot)
		names.append(BASE[i])
		if WORN[i] < worn.size():
			var id := str(worn[WORN[i]])
			names.append(id)
			names.append(id.replace(".", "_"))
	if look.has("Hat") and (worn.size() <= WORN[3] or not str(worn[WORN[3]]).ends_with(".hat")):
		_fit_hair()
	if fitted_hair:
		fitted_hair.visible = look.has("Hat")
		hair.visible = not fitted_hair.visible
	for piece: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if piece.visible and String(piece.name) in names:
			covered.append(piece)
			piece.hide()


func source_changed(ship) -> bool:
	return visible and source != pilot_id(ship)


func present(ship, plan: int, part: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if source != pilot_id(ship):
		clear()
	if not view:
		_setup(ship)
	var wearing := is_instance_valid(rig) and not item_only
	var next := Vector3i(plan, part, int(wearing))
	if selection == next:
		return
	selection = next
	if garment:
		garment.release()
		garment.free()
	for piece in covered:
		piece.show()
	covered.clear()
	var style: String = Garment.STYLES[plan]
	var look := Garment.full_set(style) if part == Garment.SLOTS.size() else {Garment.SLOTS[part]: style}
	if actor:
		actor.visible = wearing
	if wearing:
		_conceal(look, ship.walker.worn_items)
	garment = Garment.new()
	model.add_child(garment)
	garment.build(look, rig if wearing else null)
	var frame: Vector2 = FRAMES[part]
	var target := Vector3.UP * frame.x
	if not wearing and part < Garment.SLOTS.size():
		var piece := garment.get_child(0) as MeshInstance3D
		target.y = piece.get_aabb().get_center().y
	camera.size = frame.y
	camera.position = target + Vector3(0, 0 if wearing else .78, 2.5)
	camera.look_at(target)
	show()
	turn(0)


func turn(step := 1) -> void:
	if not view:
		return
	angle = wrapf(angle + step * PI / 4, -PI, PI)
	model.rotation.y = angle
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
