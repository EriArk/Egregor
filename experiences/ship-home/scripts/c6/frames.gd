# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## C6 fixed metalwork. One indexed surface per finish per level. Only the
## ink and diffuser films are non-structural. No physics on the EVA layer.
const CABIN_LAYER := 1 << 17
const WALK_LAYER := 1
enum { TREAD, PAINT, METAL, GLASS, INK, LIGHT }
const FINISH := ["Tread", "Enamel", "Alloy", "Glazing", "Inlay", "Diffusers"]
const RUBBER := Color("243340")
const SLATE := Color("41535c")
const SILVER := Color("98a5a6")
const MILK := Color("e5dfce")
const JADE := Color("26666a")
const OXIDE := Color("bc6135")
const HONEY := Color("f7b34b")
const WARM := Color("ffe2ab")
const ICE := Color("94eee4")

var batches: Array[SurfaceTool] = []
var contact := PackedVector3Array()


func _init() -> void:
	for i in FINISH.size():
		batches.append(null)


func _finish(kind: int) -> Material:
	if kind == GLASS:
		var pane := ShaderMaterial.new()
		pane.shader = preload("res://shaders/cabin_glazing.gdshader")
		pane.set_shader_parameter("light_detail", 0)
		return pane
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.metallic = .56 if kind == METAL else (.12 if kind == PAINT else 0.)
	mat.roughness = .34 if kind == METAL else (.86 if kind == TREAD else .58)
	if kind == LIGHT:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func install(parent: Node3D, title: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = WALK_LAYER
	body.collision_mask = 0
	var mesh := ArrayMesh.new()
	for kind in batches.size():
		var batch := batches[kind]
		if not batch:
			continue
		batch.index()
		batch.commit(mesh)
		var slot := mesh.get_surface_count() - 1
		mesh.surface_set_name(slot, FINISH[kind])
		mesh.surface_set_material(slot, _finish(kind))
	var skin := MeshInstance3D.new()
	skin.name = "Skin"
	skin.layers = CABIN_LAYER
	skin.mesh = mesh
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(skin)
	var walls := ConcavePolygonShape3D.new()
	walls.backface_collision = true
	walls.set_faces(contact)
	var boundary := CollisionShape3D.new()
	boundary.name = "Boundary"
	boundary.shape = walls
	body.add_child(boundary)
	parent.add_child(body)
	return body


# Godot's visible side is clockwise. Use the same winding and unquantised
# positions in the shape, including the seams of non-planar loft panels.
func triangle(a: Vector3, b: Vector3, c: Vector3, inward: Vector3, tone: Color,
		kind := PAINT) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1.0e-16:
		return
	if normal.dot(inward) < 0.:
		var swap := c
		c = b
		b = swap
		normal = -normal
	var batch := batches[kind]
	if not batch:
		batch = SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[kind] = batch
	batch.set_normal(normal.normalized())
	batch.set_color(tone)
	for p: Vector3 in [a, b, c]:
		if kind == GLASS:
			# The laminated edge follows the common sill and brow, never
			# the diagonals of the panes or the joints in the rounded bows.
			batch.set_uv(Vector2(.5, inverse_lerp(.52, 1.41, p.y)))
		batch.add_vertex(p)
		if kind < INK:
			contact.append(p)


func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inward: Vector3,
		tone: Color, kind := PAINT) -> void:
	triangle(a, b, c, inward, tone, kind)
	triangle(a, c, d, inward, tone, kind)


# Folded section with a broad land, two bevels and closed end cheeks.
# a,b run along the back of the member. Depth points into the room.
func rail(a: Vector3, b: Vector3, inward: Vector3, width: float, depth: float,
		tone: Color, kind := METAL) -> void:
	var axis := a.direction_to(b)
	var n := inward.slide(axis).normalized()
	var lip := axis.cross(n) * (.5 * width)
	var crown := lip * .71
	var rise := n * depth
	var p := a + rise
	var q := b + rise
	face(a - lip, b - lip, q - crown, p - crown, n, tone.darkened(.24), kind)
	face(p - crown, q - crown, q + crown, p + crown, n, tone, kind)
	face(p + crown, q + crown, b + lip, a + lip, n, tone.lightened(.14), kind)
	face(a - lip, p - crown, p + crown, a + lip, -axis, tone.darkened(.22), kind)
	face(b - lip, q - crown, q + crown, b + lip, axis, tone.darkened(.22), kind)
	face(a - lip, b - lip, b + lip, a + lip, -n, tone.darkened(.38), kind)


# Use only on an existing surface. Raised paint has no edge for a foot or
# camera to snag. Diffusers are passive trim, with no per-part light nodes.
func stripe(a: Vector3, b: Vector3, n: Vector3, width: float, tone: Color,
		lit := false, relief := .0015) -> void:
	var half := a.direction_to(b).cross(n).normalized() * (.5 * width)
	var offset := n * relief
	face(a - half + offset, b - half + offset, b + half + offset, a + half + offset,
		n, tone, LIGHT if lit else INK)
