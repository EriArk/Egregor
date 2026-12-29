# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the selected roofs and on-duty assemblies become resident.
const Wharf := preload("res://scripts/pier03/wharf/wharf.gd")
const Coat := preload("rainproof.gdshader")
const ROOT := "res://assets/frontier/"
# Enamel, piping, tent bows nearest and furthest from the ship.
const LIVERY := {
	"fen": ["d0644f", "45cbbe", 2, 0],
	"reed": ["259992", "f2af45", 1, 2],
	"orchard": ["dd5549", "379a95", 0, 2],
	"autumn": ["943854", "e9a235", 0, 1],
	"prism": ["6958ce", "51decf", 1, 1],
	"ember": ["e7542f", "3e93a8", 2, 2],
	"steppe": ["238eaa", "dd553e", 2, 1],
}
static var _contacts: WeakRef
var biome: String
var livery: Array
var paint := ShaderMaterial.new()

static func _rgb(colour: String) -> Vector3:
	var c := Color(colour)
	return Vector3(c.r, c.g, c.b)

func _init(stage: int, habitat: String, phase: float) -> void:
	biome = habitat if LIVERY.has(habitat) else "orchard"
	livery = LIVERY[biome]
	paint.shader = Coat
	paint.set_shader_parameter("paint", _rgb(livery[0]))
	paint.set_shader_parameter("piping", _rgb(livery[1]))
	paint.set_shader_parameter("phase", phase)
	paint.set_shader_parameter("grain", Wharf._map("grain"))
	# One mask per stage, with no ghost shadows from future construction.
	var shade := _contacts.get_ref() as Texture2D if _contacts else null
	if not shade:
		shade = ImageTexture.create_from_image(load(ROOT + "shade.res") as Image)
		_contacts = weakref(shade)
	paint.set_shader_parameter("deck_shade", shade)
	paint.set_shader_parameter("stage_channel", [Vector3.RIGHT, Vector3.UP, Vector3.BACK][stage])

func mount(parent: Node3D, key: String, at := Vector3.ZERO, dye := "", reach := 265.) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = key.to_pascal_case()
	piece.mesh = load(ROOT + key + ".res") as ArrayMesh
	piece.material_override = paint
	if dye != "":
		var other := paint.duplicate() as ShaderMaterial
		other.set_shader_parameter("paint", _rgb(dye))
		piece.material_override = other
	piece.lod_bias = .69
	piece.extra_cull_margin = .074
	piece.visibility_range_end = reach
	piece.visibility_range_end_margin = 3.
	piece.position = at
	parent.add_child(piece)
	return piece
