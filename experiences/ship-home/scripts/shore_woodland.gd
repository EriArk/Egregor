# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Trees on resident coasts keep their surveyed roots and use the same
## layered timber, canopy, fruit sockets and wind as the outer Atlas.
const Plants = preload("biome_botany.gd")
const Focus = preload("fruit_focus.gd")
const Shade = preload("scenery_lod.gd")
const BREAKS := [104., 260., 578., 1720.]
const PATCH := 79.

static func plant(shore: Node3D, coast, terrain: Array, trees: Array[Transform3D], climate) -> ShaderMaterial:
	if trees.is_empty():
		return null
	var grove := Node3D.new()
	grove.name = "CoastalWoodland"
	shore.add_child(grove)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/biome_leaves.gdshader")
	ink.set_shader_parameter("sprays",preload("leaf_spray.gd").texture())
	ink.set_shader_parameter("ripples",preload("res://assets/pier03/coast/ripples.res"))
	ink.set_shader_parameter("leaf_tint",Color(climate.recipe.leaf))
	ink.set_shader_parameter("orchard",climate.id == "orchard")
	Plants.timber(ink,climate.id)
	var cells := {}
	for tree in trees:
		# Store each pose in shore metres so a ship translation or a change
		# of sector cannot change the branch form or wind phase.
		var local := Transform3D(tree.basis,tree.origin-shore.position)
		var p := Vector2(local.origin.x, local.origin.z)
		var cell := Vector2i((p / PATCH).floor())
		if not cells.has(cell):
			var batch: Array[Transform3D] = []
			cells[cell] = batch
		cells[cell].append(local)
	for cell: Vector2i in cells:
		var form := Plants.tree_form(climate.tile_seed,cell)
		_stand(grove,coast,terrain,cells[cell],climate.id,form,ink)
	climate.fruit = Focus.new()
	climate.fruit.add(grove,false,climate.canopies)
	return ink

static func _stand(grove: Node3D, coast, terrain: Array, frames: Array[Transform3D],
		biome: String, form: int, ink: ShaderMaterial) -> void:
	var models: Array[Mesh] = []
	var envelope := AABB()
	for level in BREAKS.size():
		var model := Plants.model(biome,"tree",level,form)
		models.append(model)
		envelope = envelope.merge(model.get_aabb())
	var toes: PackedVector3Array = models[0].get_meta(&"root_tips")
	var bounds := AABB(frames[0].origin, Vector3.ZERO)
	var drops := PackedFloat32Array()
	for f in frames:
		var extra := 0.
		# Only sink the tapered end of a root. Lowering the whole tree
		# moves the crown off its collision and flight survey on a slope.
		for toe in toes:
			var pos := f*toe
			var y: float = coast.shore_height(Vector2(pos.x,pos.z),terrain[0],terrain[1],terrain[2])
			if is_finite(y):
				extra = maxf(extra,pos.y+.035-y)
		drops.append(extra/f.basis.y.length())
		var box := f*envelope
		bounds = bounds.merge(box.expand(box.position-Vector3.UP*extra))
	for level in models.size():
		var view := Plants.planted_batch("ShoreTree"+str(level),models[level],frames,ink,drops)
		Shade.band(view,bounds.grow(.31),0. if not level else BREAKS[level-1],BREAKS[level])
		grove.add_child(view)
		if not level:
			Focus.mark(view,frames,drops)
