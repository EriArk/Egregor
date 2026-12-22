# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared GPU surfaces for the Lantern terminal, its landing apron and Willow.
## A single local coordinate system keeps floor contact and brass reflections
## continuous across separate, independently culled sections of the building.
const SURFACE = preload("res://scripts/lantern/terminal.gdshader")
const GLASS = preload("res://scripts/lantern/glass.gdshader")
const ROOT := "res://assets/lantern/"
static var paints := {}
static var maps := {}

static func _map(key: String) -> Texture2D:
	if maps.has(key):
		var cached := maps[key].get_ref() as Texture2D
		if cached:
			return cached
	var texture := ImageTexture.create_from_image(load(ROOT+key+".res") as Image)
	maps[key] = weakref(texture)
	return texture

static func material(glass: bool, anchored: bool) -> ShaderMaterial:
	var key := Vector2i(int(glass), int(anchored))
	if paints.has(key):
		var cached := paints[key].get_ref() as ShaderMaterial
		if cached:
			return cached
	var ink := ShaderMaterial.new()
	ink.shader = GLASS if glass else SURFACE
	ink.set_shader_parameter("anchored", anchored)
	# Share the Orchard's grain texture if the pier is already resident.
	ink.set_shader_parameter("grain", preload("res://scripts/pier03/wharf/wharf.gd")._map("grain"))
	ink.set_shader_parameter("radiance", _map("radiance"))
	if not glass and anchored:
		ink.set_shader_parameter("contacts", _map("contacts"))
	paints[key] = weakref(ink)
	return ink

static func mount(parent: Node3D, key: String, reach := 90.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := load(ROOT+key+".res") as ArrayMesh
	instance.name = key.get_file().to_pascal_case()
	instance.mesh = mesh
	var anchored := not key.get_file().begins_with("_")
	# Keep the full silhouette within arm's reach. Large shells and
	# furniture use the authored reduction levels independently.
	instance.lod_bias = .48 if anchored else .76
	for i in mesh.get_surface_count():
		instance.set_surface_override_material(i, material(mesh.surface_get_name(i) == "Crystal", anchored))
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = reach
	instance.visibility_range_end_margin = minf(6.0, reach * .09)
	parent.add_child(instance)
	return instance

static func box(parent: Node3D, at: Vector3, size: Vector3, window := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	if window:
		body.add_to_group(&"scanner_glass")
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	shape.shape = bounds
	body.add_child(shape)
	body.position = at
	parent.add_child(body)
	return body
const SHAFT := Vector2(-2.91, 16.12)
const HALF_SHAFT := .815
const SALON := 3.348

## Share the same cut-out between the ground floor ceiling and the gallery.
## Adjacent decks do not necessarily cover all four edges of the opening.
static func deck(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var slab := Rect2(at.x - size.x*.5, at.z - size.z*.5, size.x, size.z)
	var opening := slab.intersection(Rect2(SHAFT - Vector2.ONE * HALF_SHAFT, Vector2.ONE * HALF_SHAFT * 2.0))
	if not opening.has_area():
		box(parent, at, size)
		return
	var strips: Array[Rect2] = [
		Rect2(slab.position, Vector2(opening.position.x - slab.position.x, slab.size.y)),
		Rect2(opening.end.x, slab.position.y, slab.end.x - opening.end.x, slab.size.y),
		Rect2(opening.position.x, slab.position.y, opening.size.x, opening.position.y - slab.position.y),
		Rect2(opening.position.x, opening.end.y, opening.size.x, slab.end.y - opening.end.y)]
	for strip in strips:
		if strip.has_area():
			box(parent, Vector3(strip.get_center().x, at.y, strip.get_center().y),
					Vector3(strip.size.x, size.y, strip.size.y))
