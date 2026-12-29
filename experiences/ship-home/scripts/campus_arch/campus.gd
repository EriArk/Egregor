# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Additive to the two existing teaching rooms. Keep the shared street,
## sports apparatus, route graph, residents and lesson points with Grounds.
const K = preload("../nearshore_arch/joinery.gd")
const District = preload("../nearshore/district.gd")
const Parks = preload("../city_gardens/parks.gd")
const Plaza = preload("plaza.gd")
const Faculty = preload("faculty.gd")
const Theatre = preload("theatre.gd")
const Meridian = preload("meridian.gd")
const Gallery = preload("gallery.gd")
const Relay = preload("relay.gd")

const HALLS := {"plaza":Plaza,"faculty":Faculty,"theatre":Theatre,
		"meridian":Meridian,"gallery":Gallery,"relay":Relay}
const SOIL_Y := 6.26
const GARDENS := [
	Rect2(63,-46,7,7), Rect2(79,-46,7,7),
	Rect2(63,-32,7,7), Rect2(79,-32,7,7),
	Rect2(69,-1,8,9), Rect2(104,-21,13,9)]
const MID := 112.
const NEAR := 57.

func mount(parent: Node3D, layer: int) -> Dictionary:
	if not is_instance_valid(parent) or layer<=0 or layer>0xffffffff:
		push_error("College needs an island and a walking layer")
		return {}
	var root := Node3D.new()
	root.name = "TravellerCollege"
	var hulls: Array[AABB] = []
	# Sheet bounds and range culling stay local to a building. In particular
	# the equipment above the old lane never draws the far campus interior.
	for label: String in HALLS:
		var section: Script = HALLS[label]
		var kit := K.new("college_"+label,Transform3D.IDENTITY,layer,
				["137781","ffbf56","efdec7","ffcf88",.21])
		var part = section.new()
		part.k = kit
		if label=="plaza":
			part.build(District.LOTS,GARDENS,SOIL_Y)
		else:
			part.build()
		var installed := kit.install(root)
		hulls.append_array(installed.hulls)
		for view: MeshInstance3D in kit.root.find_children("*","MeshInstance3D",false,false):
			if view.name != &"Outline":
				view.add_to_group(&"scenery_lod")
			if view.name == &"Fretwork":
				view.visibility_range_end = MID
			elif view.name == &"Household":
				view.visibility_range_end = NEAR
	var planting := Parks.campus(root,layer,GARDENS,SOIL_Y)
	hulls.append_array(planting.hulls)
	parent.add_child(root)
	return {"root":root,"hulls":hulls}
