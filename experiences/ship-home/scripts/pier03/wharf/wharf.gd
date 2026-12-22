# SPDX-License-Identifier: GPL-3.0-or-later
## The promenade, ticket arch and nursery share nine finishes and a contact bake.
## Mesh and image resources are loaded only while Echo Orchard is resident.
extends Node3D

const Fixtures := preload("footprints.gd")
const Gulls := preload("gulls.gd")
const Finish := preload("pier.gdshader")
const ASSETS := "res://assets/pier03/wharf/"
const MATERIALS := ["Cedar", "Bronze", "Enamel", "Sailcloth", "Opal glass", "Orchard", "Hawser", "Stoneware", "Kiln-fired clay"]

# The two buildings share GPU textures. Weak references let them go again
# with the island, independent of the lifetime of the loaded scripts.
static var maps := {}
var cedar: ShaderMaterial

static func _map(label: String) -> Texture2D:
	if maps.has(label):
		var cached := maps[label].get_ref() as Texture2D
		if cached:
			return cached
	var texture := ImageTexture.create_from_image(load(ASSETS + label + ".res") as Image)
	maps[label] = weakref(texture)
	return texture

static func on_deck(at: Vector3) -> bool:
	return Fixtures.on_deck(at)

func _ready() -> void:
	var body := Fixtures.new()
	body.name = "Timber"
	add_child(body)
	cedar = install_art(self, false)
	var gulls := Gulls.new()
	gulls.name = "HarbourGulls"
	add_child(gulls)

static func install_art(site: Node3D, workshop: bool) -> ShaderMaterial:
	var wood := _map("grain")
	var shade := _map("contacts")
	var finishes := {}
	for i in MATERIALS.size():
		var mat := ShaderMaterial.new()
		mat.shader = Finish
		mat.resource_name = MATERIALS[i]
		mat.set_shader_parameter("finish", i)
		mat.set_shader_parameter("cooperative", workshop)
		mat.set_shader_parameter("material_field", wood)
		mat.set_shader_parameter("contact_field", shade)
		finishes[MATERIALS[i]] = mat
	var parts := ["promenade", "packing"] if workshop else ["deck", "approach", "gate", "nursery", "cart"]
	for part: String in parts:
		var geometry := load(ASSETS + part + ".res") as ArrayMesh
		var view := MeshInstance3D.new()
		view.name = part.capitalize()
		view.mesh = geometry
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in geometry.get_surface_count():
			view.set_surface_override_material(i, finishes[geometry.surface_get_name(i)])
		view.extra_cull_margin = 0.12
		view.visibility_range_end = 780.0
		site.add_child(view)
	# A single opaque caster keeps the moving sun without drawing the
	# fasteners and the individual leaves into each shadow cascade.
	var caster := MeshInstance3D.new()
	caster.name = "WharfShadows"
	# Keep the shadow-only node out of ShipInterior.batch_static.
	caster.set_meta("collision_only", true)
	caster.mesh = load(ASSETS + ("awning.res" if workshop else "shade.res")) as ArrayMesh
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var opaque := StandardMaterial3D.new()
	opaque.cull_mode = BaseMaterial3D.CULL_DISABLED
	caster.material_override = opaque
	caster.visibility_range_end = 105.0
	site.add_child(caster)
	return finishes["Cedar"]
