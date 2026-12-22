# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Flush wayfinding inlays point towards arrivals. Clearance and four stream
## circles remain the responsibility of the ship's approach controller.
static func build(apron: Node3D) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 3:
		var z := .45 + row * 1.27
		for side: float in [-1., 1.]:
			var p := Vector3(0, .038, z)
			var vector := Vector3(side * 1.24, 0, -.61)
			var edge := Vector3(0., 0., .184)
			for v: Vector3 in [p, p+vector, p+edge, p+vector, p+vector+edge*.65, p+edge]:
				surface.add_vertex(v)
	var path := MeshInstance3D.new()
	path.name = "ToArrivals"
	path.mesh = surface.commit()
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	path.visibility_range_end = 330.
	apron.add_child(path)
	var coating := StandardMaterial3D.new()
	coating.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coating.cull_mode = BaseMaterial3D.CULL_DISABLED
	coating.albedo_color = Color("99fadd")
	path.mesh.surface_set_material(0,coating)
