# SPDX-License-Identifier: GPL-3.0-or-later
## Offline orthographic wardrobe renders. Run with Godot 4 and a graphics driver.
## The two arguments are a raw SDK pack and an existing output directory.
extends SceneTree

var meshes := {}
var stage := SubViewport.new()
var camera := Camera3D.new()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(2)
		return
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("manifest.json")))
	stage.size = Vector2i(768, 768)
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(stage)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f2f3ff")
	env.ambient_light_energy = 0.43
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	for spec in [[-38,-35,0.77], [-22,126,1.15], [-48,50,0.22]]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.rotation_degrees = Vector3(spec[0], spec[1], 0)
		light.light_energy = spec[2]
	for key in manifest.wearables:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(args[0].path_join(manifest.wearables[key].file), state) != OK:
			quit(1)
			return
		# Use the bind geometry directly. No pose, body or camera from the GLB.
		var parts := state.get_meshes()
		if parts.size() != 1:
			printerr("Expected a single garment mesh for ", key)
			quit(1)
			return
		var part := MeshInstance3D.new()
		part.mesh = parts[0].mesh.get_mesh()
		# Match the tint used when equipping a new garment, including both
		# panels of a one-piece swimsuit.
		var entry:Dictionary=manifest.wearables[key]
		if entry.has("defaultColor") and entry.has("tintMaterial"):
			for i in part.mesh.get_surface_count():
				var fabric:=part.mesh.surface_get_material(i) as BaseMaterial3D
				if fabric and fabric.resource_name==entry.tintMaterial:
					fabric.albedo_color=Color(entry.defaultColor)
		# No hands are resting on the standalone wardrobe piece.
		for side in ["L", "R"]:
			var release := part.find_blend_shape_by_name("ValancePalm." + side)
			if release >= 0:
				part.set_blend_shape_value(release, 1.0)
		stage.add_child(part)
		part.visible = false
		meshes[key] = part
		if not await render([part], args[1].path_join(key + ".png"), 256, manifest.wearables[key].slot == "shoes"):
			quit(1)
			return
	var swim := await capture([meshes["reef-top"],meshes["reef-shorts"]],256,false)
	if swim.save_png(args[1].path_join("reef-set.png")) != OK:
		quit(1)
		return
	var styles := ["traveller", "mage", "merchant", "captain", "botanist", "polar"]
	var sheet := Image.create(1600,320*styles.size(),false,Image.FORMAT_RGBA8)
	var row := 0
	for style in styles:
		var parts := []
		for slot in ["top","bottom","boots","hat"]:
			parts.append(meshes[style+"."+slot])
		for col in 5:
			var image := await capture(parts if col == 0 else [parts[col-1]],320,col==3)
			sheet.blit_rect(image,Rect2i(0,0,320,320),Vector2i(col*320,row*320))
		row += 1
	if sheet.save_png(args[1].path_join("garments.png")) != OK:
		quit(1)
		return
	print("Rendered ", meshes.size(), " wearable icons and ",styles.size()," workshop outfits")
	quit()

func render(parts: Array, path: String, side: int, shoes: bool) -> bool:
	var image := await capture(parts,side,shoes)
	return image.save_png(path) == OK

func icon_bounds(part: MeshInstance3D) -> AABB:
	# The two tiers can spread over raised knees. Imported morph bounds
	# include that pose and would shrink both icons by a quarter.
	if part.find_blend_shape_by_name("ValancePalm.L") < 0:
		return part.mesh.get_aabb()
	var points: PackedVector3Array
	for i in part.mesh.get_surface_count():
		points.append_array(part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	var bind := AABB(points[0], Vector3.ZERO)
	for point in points:
		bind = bind.expand(point)
	return bind

func capture(parts: Array, side: int, shoes: bool) -> Image:
	var bounds: AABB = icon_bounds(parts[0])
	for part in parts:
		part.visible = true
		bounds = bounds.merge(icon_bounds(part))
	var center := bounds.get_center()
	camera.position = center + Vector3(1.07 if shoes else 0.45,0.52,2)
	camera.look_at(center)
	camera.size = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z)) * 1.22
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := stage.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(side,side,Image.INTERPOLATE_LANCZOS)
	for part in parts:
		part.visible = false
	return image
