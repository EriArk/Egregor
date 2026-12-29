# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/joinery.gd"
## Two opaque island-local batches. Flight registers the raised pieces
## separately. Low turf and tidal stone never turn into a wall across a pen.
const Survey = preload("survey.gd")
const JADE := Color("166d72")
const DEEP := Color("264c54")
const TAR := Color("253238")
const BRASS := Color("c38547")
const STRAW := Color("f6bc56")
const LIME := Color("dfcba6")
const MINT := Color("84e7d9")
const GRANITE := Color("847775")
const WET := Color("395559")
var land: Survey
var reserved: Array[Rect2] = []


func _init(layer: int, site: Survey) -> void:
	super("InnerQuay", Transform3D.IDENTITY, layer, ["166d72","f6bc56","dfcba6","84e7d9",.38])
	root.name = "InnerQuay"
	body.name = "MooringFeet"
	land = site


# One seal per fitting or short stand. Use the real bounds of both LODs.
func end_piece() -> void:
	var before := hulls.size()
	seal()
	if hulls.size() > before:
		var bounds: AABB = hulls.back()
		reserved.append(Survey.rect(bounds))
		if bounds.end.y <= .03:
			hulls.pop_back()
	place()
	use(FRAME)


func publish(parent: Node3D) -> Dictionary:
	var coat := Finish.shared()
	for i: int in [FRAME, CARVING]:
		var data := sheets[i]
		if data.indices.is_empty():
			continue
		var view := MeshInstance3D.new()
		view.name = "QuayProfile" if i == FRAME else "QuayFittings"
		view.mesh = data.mesh()
		view.material_override = coat
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.visibility_range_end = 380. if i == FRAME else 108.
		view.visibility_range_end_margin = 4.
		view.add_to_group(&"scenery_lod")
		root.add_child(view)
	parent.add_child(root)
	return {"root":root, "hulls":hulls}
