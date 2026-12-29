# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Append assembly(shore) after the resident finish cuts have been installed.
## No SceneTree scan, global coordinates, per-frame work or extra geometry.
const District = preload("../nearshore/district.gd")
const Field = preload("penumbra.gd")
const Contacts = preload("contacts.gd")
const Coat = preload("coat.gd")
const RECEIVERS := {
	"college":[^"TravellerCollege",^"NearshoreCollegePlaza"],
	"residence":[^"NorthTerraces",^"NearshoreCourts"],
	"forge":[^"WesternShipbuilding",^"NearshoreRunout"],
	"utility":[^"TideAndSun",^"NearshoreEnergyWalk"]
}
# Centres used by Paving._platform. Retrieve their actual sizes and top Y
# from the matching structural slab, not the adjacent boarding ramps.
const PLATFORMS := {"yard":Vector2(-47.4,42.),"wharf":Vector2(-11.5,48.)}
const CUTS := [&"Outline",&"Fretwork",&"Household"]

class Batch:
	var receivers: Array[WeakRef] = []
	var original: ShaderMaterial
	var shaded: ShaderMaterial

	func switch(on: bool) -> void:
		for slot in receivers:
			var view := slot.get_ref() as MeshInstance3D
			if view and view.material_override==(original if on else shaded):
				view.material_override = shaded if on else original

var _enabled := true
var _batches: Array[Batch] = []
var _shader: Shader
var _generation := 0
var _shore: WeakRef

func assembly(shore: Node3D) -> Array[Callable]:
	unmount()
	var work: Array[Callable] = []
	if not is_instance_valid(shore):
		return work
	_shore = weakref(shore)
	for key: String in RECEIVERS:
		work.append(_district.bind(_generation,key))
	for key: String in PLATFORMS:
		work.append(_platform.bind(_generation,key))
	return work

func set_enabled(on: bool) -> void:
	_enabled = on
	for batch in _batches:
		batch.switch(on)

func unmount() -> void:
	_generation += 1
	for batch in _batches:
		batch.switch(false)
	_batches.clear()
	_shore = null
	_shader = null

func _district(ticket: int, key: String) -> void:
	if ticket!=_generation:
		return
	var shore := _shore.get_ref() as Node3D
	if not shore:
		return
	var sector := shore.get_node_or_null(RECEIVERS[key][0]) as Node3D
	if not sector:
		return
	var paving := sector.get_node_or_null(RECEIVERS[key][1]) as Node3D
	if not paving:
		return
	var area: Rect2 = District.LOTS[key][0]
	if key=="college":
		area = area.merge(District.LOTS.campus[0])
	_apply(sector,paving,sector.transform*paving.transform,Field.new(area,District.LOTS[key][1]))

func _platform(ticket: int, key: String) -> void:
	if ticket!=_generation:
		return
	var shore := _shore.get_ref() as Node3D
	if not shore:
		return
	var slip := shore.get_node_or_null("NearshoreSlipway") as Node3D
	var road := shore.get_node_or_null("NearshoreStairsAndPaving") as Node3D
	if not slip or not road:
		return
	var centre: Vector2 = PLATFORMS[key]
	for child in road.get_children():
		var lane := child as Node3D
		if not lane or not String(lane.name).begins_with("NearshoreLane"):
			continue
		var body := lane.get_node_or_null("Joinery") as StaticBody3D
		if not body:
			continue
		var frame := road.transform*lane.transform
		for piece in body.get_children():
			var node := piece as CollisionShape3D
			if not node or node.disabled or not (node.shape is BoxShape3D):
				continue
			var at := frame*body.transform*node.transform
			if not Vector2(at.origin.x,at.origin.z).is_equal_approx(centre) or not at.basis.is_equal_approx(Basis.IDENTITY):
				continue
			var size := (node.shape as BoxShape3D).size
			var span := Vector2(size.x,size.z)
			var area := Rect2(centre-span*.5,span)
			var level := at.origin.y+size.y*.5
			_apply(slip,lane,frame,Field.new(area,level,5.))
			return

func _apply(source: Node3D, paving: Node3D, frame: Transform3D, field: Field) -> void:
	# Receivers have baked XZ and either a translated datum or baked Y.
	# A district moved together with its island needs no material update.
	if not frame.basis.is_equal_approx(Basis.IDENTITY):
		return
	var batch := Batch.new()
	batch.original = Coat.Finish.shared()
	for cut in paving.get_children():
		var view := cut as MeshInstance3D
		if view and view.name in CUTS and view.material_override==batch.original and view.transform.is_equal_approx(Transform3D.IDENTITY):
			batch.receivers.append(weakref(view))
	if batch.receivers.is_empty():
		return
	Contacts.collect(field,source)
	if field.marks==0:
		return
	if not _shader:
		_shader = Coat.variant()
	if not _shader:
		return
	batch.shaded = Coat.bind_field(_shader,batch.original,field,frame.origin)
	_batches.append(batch)
	batch.switch(_enabled)
