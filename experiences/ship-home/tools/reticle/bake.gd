# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Orthographic soundings of the two real FieldLanding exteriors. No GPU,
## viewport, second ship or mesh readback needed in the game.
const Wayfarer := preload("res://scripts/wayfarer_hull.gd")
const Bison := preload("res://scripts/bison.gd")
const Interior := preload("res://scripts/interior.gd")
const N := 512
const SCALE := N / 16.0 # square, centred on the hull origin, -Z at the top
const AIR := -10.
const KEY := Vector3(-.45, .62, -.64)
var _height := PackedFloat32Array()
var _light := PackedFloat32Array()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_environment("RETICLE_BUILD")
	if not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out) != OK:
		push_error("Set RETICLE_BUILD to an absolute output directory")
		quit(1)
		return
	for heavy in [false, true]:
		var key := "bison" if heavy else "wayfarer"
		_height.resize(N * N)
		_light.resize(N * N)
		_height.fill(AIR)
		_light.fill(0.)
		if heavy:
			var ship := Node3D.new()
			root.add_child(ship)
			Bison.new().build(ship, Interior.new())
			for part: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
				_project(part.mesh, part.global_transform, part.material_override)
			ship.free()
		else:
			for part in ["shell", "canopy", "nacelles", "tunnel"]:
				_project(load(Wayfarer.ASSETS + part + ".res"), Transform3D.IDENTITY, null)
		var relief := _relief()
		var path := out.path_join(key + ".res")
		relief.resource_name = "Touchdown / " + key
		relief.resource_scene_unique_id = "Image_" + key
		relief.generate_mipmaps()
		var uid := ("Touchdown/01/" + key).sha256_text().left(15).hex_to_int()
		if ResourceSaver.save(relief, path, ResourceSaver.FLAG_COMPRESS) != OK \
				or ResourceSaver.set_uid(path, uid) != OK:
			push_error("Cannot save " + path)
			quit(1)
			return
		print(key, " · ", N * N - _height.count(AIR), " samples · ", path)
	quit()


func _project(mesh: Mesh, pose: Transform3D, ink: Material) -> void:
	var paint := Color.WHITE
	if ink is StandardMaterial3D:
		paint = ink.albedo_color
	elif ink is ShaderMaterial:
		paint = ink.get_shader_parameter("dye")
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = pose * arrays[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var glass: bool = mesh is ArrayMesh and mesh.surface_get_name(i) == "Crystal"
		for j in range(0, faces.size(), 3):
			var shade := paint.get_luminance()
			var cheek := false
			if arrays[Mesh.ARRAY_COLOR] != null:
				var dye: Color = arrays[Mesh.ARRAY_COLOR][faces[j]]
				shade = dye.get_luminance()
				cheek = roundi(dye.a * 255.) == 6
			_face(points[faces[j]], points[faces[j+1]], points[faces[j+2]], .07 if glass else shade, cheek)


func _face(a: Vector3, b: Vector3, c: Vector3, shade: float, cheek: bool) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if absf(normal.y) < .0001:
		return
	var p := Vector2(a.x, a.z) * SCALE + Vector2.ONE * (N * .5 - .5)
	var u := Vector2(b.x - a.x, b.z - a.z) * SCALE
	var v := Vector2(c.x - a.x, c.z - a.z) * SCALE
	var det := u.cross(v)
	if absf(det) < .00001:
		return
	var lo := Vector2i(p.min(p+u).min(p+v).ceil())
	var hi := Vector2i(p.max(p+u).max(p+v).floor())
	var light := clampf(.08 + .62 * shade + .36 * signf(normal.y) * normal.dot(KEY), .035, 1.)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var d := Vector2(x, y) - p
			var s := d.cross(v) / det
			var t := u.cross(d) / det
			if s < -.00001 or t < -.00001 or s + t > 1.00001:
				continue
			var h := a.y + s * (b.y - a.y) + t * (c.y - a.y)
			var k := x + y * N
			if h > _height[k]:
				_height[k] = h
				_light[k] = light
				if cheek:
					# The two ribbons on finish 6 are painted by wayfarer_hull.gdshader.
					var z := (y + .5) / SCALE - 8.
					var path := 1.32 + 3.73*smoothstep(-6.35, -.38, z) - 2.91*smoothstep(.34, 5.9, z)
					var width := .372 + .111*smoothstep(-6.22, -1.37, z)
					if absf(absf((x + .5) / SCALE - 8.) - path) < width:
						_light[k] *= .42


# Two chamfer sweeps from the boundary yield an antialiasable contour.
# The other channels carry relief, diffuse value and raised panel edges.
func _relief() -> Image:
	var dist := PackedFloat32Array()
	dist.resize(N*N)
	dist.fill(SCALE)
	for i in range(N+1, N*(N-1)-1):
		if _height[i] == AIR:
			continue
		for j in [i-1, i+1, i-N, i+N]:
			if _height[j] == AIR:
				dist[i] = .5
				dist[j] = .5
	for s in [1, -1]:
		for j in range(N+1, N*(N-1)-1):
			var i: int = j if s > 0 else N*N-1-j
			var a: int = i-N*s
			dist[i] = minf(dist[i], minf(1. + minf(dist[a], dist[i-s]),
					sqrt(2.) + minf(dist[a-1],dist[a+1])))
	var image := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	for i in range(N+1, N*(N-1)-1):
		var h := _height[i]
		var d := dist[i] * (1. if h != AIR else -1.) / SCALE
		var drop := h - minf(minf(_height[i-1], _height[i+1]), minf(_height[i-N], _height[i+N]))
		var seam := _light[i] - minf(minf(_light[i-1], _light[i+1]), minf(_light[i-N], _light[i+N]))
		var edge := maxf(smoothstep(.027, .15, drop), smoothstep(.10, .46, seam))
		image.set_pixel(i % N, floori(i / float(N)), Color(.5 + d * .5,
				clampf((h + .66) / 3., 0., 1.), _light[i], edge))
	return image
