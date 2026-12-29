# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the current exhibit, no world, avatar or simulation. The viewport
## renders once per actual appearance change and is released with the book.
const Art = preload("../armory_art/model.gd")
const Catalog = preload("../armory/catalog.gd")
const PLATES := {
	"scanner": preload("res://assets/field-kit/plates/field_scanner.png"),
	"rod": preload("res://assets/field-kit/plates/folding_rod.png"),
	"wand": preload("res://assets/field-kit/plates/tide_wand.png"),
	"hands": preload("res://assets/field-kit/hands.svg")
}
const SIZE := Vector2i(568, 224)
var _view: SubViewport
var _model: Node3D
var _key := {}
var texture: Texture2D


func clear() -> void:
	texture = null
	_key = {}
	if is_instance_valid(_view):
		_view.free()
	_view = null
	_model = null


func _studio(parent: Control) -> void:
	_view = SubViewport.new()
	_view.name = "KitPortrait"
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.size = SIZE
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	parent.add_child(_view)
	var camera := Camera3D.new()
	_view.add_child(camera)
	camera.position = Vector3(0, 0, 4)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.far = 9.0
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dde8f1")
	env.ambient_light_energy = 0.78
	camera.environment = env
	camera.make_current()
	for setup: Array in [[Vector3(0.48, -0.72, -0.92), "ffebd0", 1.18],
			[Vector3(-0.63, 0.11, -0.75), "c6e6ff", 0.52], [Vector3(-0.38, -0.49, 0.73), "ffddb4", 1.06]]:
		var light := DirectionalLight3D.new()
		_view.add_child(light)
		light.basis = Basis.looking_at(setup[0], Vector3.UP)
		light.light_color = Color(setup[1])
		light.light_energy = setup[2]


# Flexible weapons use a MultiMesh whose automatic AABB can be a frame late.
static func bounds(node: Node3D, parent: Transform3D) -> AABB:
	var box := AABB()
	for child: Node3D in node.get_children():
		if not child.visible or child is Marker3D:
			continue
		var pose := parent * child.transform
		var piece := AABB()
		if child is MultiMeshInstance3D:
			var batch: MultiMesh = child.multimesh
			for i: int in batch.instance_count:
				var instance := pose * batch.get_instance_transform(i) * batch.mesh.get_aabb()
				piece = instance if i == 0 else piece.merge(instance)
		elif child is MeshInstance3D:
			piece = pose * child.get_aabb()
		else:
			piece = bounds(child, pose)
		if piece.has_surface():
			box = box.merge(piece) if box.has_surface() else piece
	return box


static func attitude(sku: String) -> Basis:
	match sku:
		"shield": return Basis(Vector3.UP, 2.83)
		"crossbow": return Basis(Vector3.RIGHT, 0.84) * Basis(Vector3.UP, -1.09)
		"gauntlets", "bracers": return Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, -0.86)
	var tall := sku in Art.Workshop.BLADES or sku in Art.Workshop.SHAFTS or sku == "bow"
	return Basis(Vector3.BACK, -1.36 if tall else 0.12) * Basis(Vector3.RIGHT, 0.18) * Basis(Vector3.UP, -1.33)


func present(parent: Control, thing: Dictionary, sheathed: bool) -> void:
	if not parent.is_visible_in_tree() or DisplayServer.get_name() == "headless":
		return
	var sku: String = thing.get("sku", "")
	var finish := {"sku": sku, "pose": "sheathed" if sheathed else "wall"}
	for key: String in ["grip", "color", "sheath", "finish", "mods", "engraving", "ammo", "heat"]:
		if thing.has(key):
			finish[key] = thing[key]
	if finish == _key:
		return
	_key = finish.duplicate(true)
	if is_instance_valid(_model):
		_model.free()
	_model = null
	texture = PLATES.get(sku)
	if texture or not Art.supports(sku):
		return
	if not _view:
		_studio(parent)
	_model = Art.build(sku, finish)
	var capacity := Catalog.profile(sku).capacity
	var level := float(thing.get("ammo", capacity)) / capacity if capacity > 0 else 1.0
	Art.motion(_model, 0.0, "idle", level, float(thing.get("heat", 0.0)) / 100.0)
	var basis := attitude(sku)
	var box := bounds(_model, Transform3D(basis, Vector3.ZERO))
	var factor := minf(0.95 * SIZE.x / SIZE.y / maxf(box.size.x, 0.01), 0.93 / maxf(box.size.y, 0.01))
	_model.transform = Transform3D(basis.scaled(Vector3.ONE * factor), -box.get_center() * factor)
	_view.add_child(_model)
	texture = _view.get_texture()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
