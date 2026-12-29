# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single opaque walking-distance surface. No route state, floor,
## fixtures, navigation nodes or per-frame work belong to this pass.
const Crossings = preload("crossings.gd")
const Plan = Crossings.Plan
const Mosaic = preload("mosaic.gd")
const K = Mosaic.K


static func mount(origin: Node3D, trail: Plan) -> MeshInstance3D:
	var work := Mosaic.new()
	for mark: Crossings.Inlay in Crossings.survey(trail):
		work.stamp(mark)
	if work.sheet.indices.is_empty():
		return null
	var view := MeshInstance3D.new()
	view.name = "CrossingEnamels"
	view.mesh = work.sheet.mesh()
	view.material_override = K.Finish.shared()
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Near halves the end range, measured from the centre of the batch.
	var extent := view.mesh.get_aabb().size
	view.visibility_range_end = Vector2(extent.x, extent.z).length() + 36.
	view.visibility_range_end_margin = 3.
	view.add_to_group(&"scenery_lod")
	origin.add_child(view)
	return view
