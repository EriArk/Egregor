# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Keep distance levels 0..3, their shared bounds and the flight batches.
## While on foot, at most two fruit-bearing trees near the lens trade places
## with the finer shape. All streams are mirrored when a tree changes slot.
const Plants = preload("biome_botany.gd")
const SITES := &"fruit_sites"
const CAP := 2
const ENTER := 6.
const EXIT := 8.
const PERIOD := .12


# At construction time we already have each matrix and its exact toe drop.
# No GPU reads, scene-tree queries per frame or per-instance node creation.
static func mark(view: MultiMeshInstance3D, frames: Array, drops: PackedFloat32Array) -> void:
	var model := view.multimesh.mesh
	if frames.size()==drops.size() and model.has_meta(SITES):
		view.set_meta(SITES,[frames,drops])


class Grove:
	var view: MultiMeshInstance3D
	var data: MultiMesh
	var frames: Array
	var drops: PackedFloat32Array
	var sites: PackedVector3Array
	var species: String
	var form: int
	var selected := PackedInt32Array()
	var extra: MultiMeshInstance3D
	var active := PackedInt32Array()

	var skins:Dictionary
	var filters:Array

	func _init(base: MultiMeshInstance3D, pool:Dictionary, shading:Array) -> void:
		skins=pool
		filters=shading
		view=base
		data=base.multimesh
		var batch: Array=view.get_meta(SITES)
		frames=batch[0]
		drops=batch[1]
		var recipe: Array=data.mesh.get_meta(SITES)
		sites=recipe[0]
		species=recipe[1]
		form=recipe[2]

	func _skin() -> Mesh:
		# A cutout on the leaf surface can leave speckled gaps in a solid
		# fruit on compatibility renderers. Keep both surfaces in the same
		# instance stream. Cache per landing so dusk follows this grove.
		var canopy:=view.material_override as ShaderMaterial
		var key:=[species,form,canopy]
		if skins.has(key):return skins[key]
		var solid:=ShaderMaterial.new()
		solid.shader=preload("res://shaders/biome_fruit.gdshader")
		if canopy and canopy.shader:
			for tag in ["bast","cuticle","ripples","bark_surface","bark_cut","orchard","light_filter"]:
				var value:Variant=canopy.get_shader_parameter(tag)
				if value!=null:solid.set_shader_parameter(tag,value)
		filters.append(solid)
		var plant:=Plants.Trees.new(true).grow(species,0,form,Plants.DYES[species],true,solid)
		plant.surface_set_material(0,canopy)
		skins[key]=plant
		return plant

	func _build() -> void:
		var close := MultiMesh.new()
		close.transform_format=MultiMesh.TRANSFORM_3D
		close.use_custom_data=true
		close.use_colors=data.use_colors
		close.mesh=_skin()
		close.instance_count=CAP
		close.visible_instance_count=0
		extra=MultiMeshInstance3D.new()
		extra.name="FruitStudy"
		extra.multimesh=close
		extra.layers=view.layers
		extra.cast_shadow=view.cast_shadow
		extra.custom_aabb=view.custom_aabb
		extra.visibility_range_end=view.visibility_range_end
		extra.visibility_range_end_margin=view.visibility_range_end_margin
		var parent := view.get_node_or_null(view.visibility_parent) if not view.visibility_parent.is_empty() else null
		view.add_child(extra)
		if parent:
			extra.visibility_parent=extra.get_path_to(parent)

	func _write(target: MultiMesh, at: int, index: int) -> void:
		var pose: Transform3D = frames[index]
		var p := pose.origin
		target.set_instance_transform(at,pose)
		if target.use_colors:
			target.set_instance_color(at,Color.WHITE)
		target.set_instance_custom_data(at,Color(p.x,drops[index],p.z,atan2(pose.basis.z.x,pose.basis.z.z)))

	func apply() -> void:
		if not is_instance_valid(view):
			return
		if extra:
			extra.visibility_range_end=view.visibility_range_end
			extra.visibility_range_end_margin=view.visibility_range_end_margin
		selected.sort()
		if active==selected:
			return
		# Restore the original packed order first. At most two interior
		# holes were filled with tail instances on the previous change.
		for i in active:
			_write(data,i,i)
		if selected.is_empty():
			if extra:
				extra.multimesh.visible_instance_count=0
				extra.hide()
			data.visible_instance_count=-1
		else:
			if not extra:
				_build()
			var front:=frames.size()-selected.size()
			var tail:=frames.size()-1
			for k in selected.size():
				var index := selected[k]
				_write(extra.multimesh,k,index)
				if index>=front:
					continue
				while tail in selected:
					tail-=1
				_write(data,index,tail)
				tail-=1
			data.visible_instance_count=front
			extra.multimesh.visible_instance_count=selected.size()
			extra.show()
		active=selected.duplicate()

	func reset() -> void:
		selected.clear()
		apply()
		if is_instance_valid(extra):
			extra.free()
		extra=null


var _groves: Array[Grove] = []
var _skins:Dictionary = {}
var _elapsed := PERIOD
var _eye := Vector3.INF
var _first: Grove
var _next: Grove
var _one := -1
var _two := -1
var _best := INF
var _runner_up := INF


func add(root: Node3D, nested := false, shading:Array = []) -> void:
	for node in root.find_children("*","MultiMeshInstance3D",nested,false):
		if node.has_meta(SITES):
			_groves.append(Grove.new(node,_skins,shading))
	_elapsed=PERIOD


func release() -> void:
	for batch in _groves:
		batch.reset()
	_groves.clear()
	_skins.clear()
	_first=null
	_next=null
	_eye=Vector3.INF


func _visit(batch: Grove, eye: Vector3) -> void:
	if not is_instance_valid(batch.view) or not batch.view.is_visible_in_tree():
		return
	var p:=batch.view.to_local(eye)
	var bounds:=batch.view.custom_aabb
	var far:=batch.view.visibility_range_end
	if far>0. and bounds.get_center().distance_squared_to(p)>=far*far:
		return
	if not bounds.grow(EXIT).has_point(p):
		return
	for i in batch.frames.size():
		var pose: Transform3D=batch.frames[i]
		var limit:=EXIT if i in batch.active else ENTER
		var d:=limit*limit
		var radius:=limit+pose.basis.y.length()*1.8
		if p.distance_squared_to(pose.origin)>radius*radius:
			continue
		for fruit in batch.sites:
			d=minf(d,p.distance_squared_to(pose*fruit))
		if d>=limit*limit:
			continue
		# A small lead prevents swapping back and forth in overlapping rows.
		if i in batch.active:
			d*=.77
		if d<_best:
			_runner_up=_best
			_next=_first
			_two=_one
			_first=batch
			_one=i
			_best=d
		elif d<_runner_up:
			_next=batch
			_two=i
			_runner_up=d


func tick(dt: float, eye: Vector3) -> void:
	if _groves.is_empty():
		return
	_elapsed+=dt
	if _elapsed<PERIOD and _eye.distance_squared_to(eye)<1.:
		return
	_eye=eye
	_elapsed=0.
	_best=INF
	_runner_up=INF
	_first=null
	_next=null
	for batch in _groves:
		batch.selected.clear()
		_visit(batch,eye)
	if _first:
		_first.selected.append(_one)
	if _next:
		_next.selected.append(_two)
	for batch in _groves:
		if not batch.active.is_empty() or not batch.selected.is_empty():
			batch.apply()
