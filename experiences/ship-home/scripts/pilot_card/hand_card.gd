# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A short-lived visual, never an authority or an inventory item. Local and
## guest hands use the same restricted projection and the viewer's language.
const Career = preload("../registry/career.gd")
const Paper = preload("../world_paper.gd")
const Seal = preload("insignia.gd")
const Language = preload("../game_language.gd")
const MM := 0.001
const PINCH := Vector3(-54, -32, 0)
const GRIP := Transform3D(Basis.IDENTITY, Vector3(0, 0.054, 0.008))
const SHELL := Color("fff4d8")
const EDGE := Color("c6a575")
var _surface := SurfaceTool.new()


static func valid(packet: Variant) -> bool:
	if not packet is Dictionary or packet.size() > 4 or not packet.get("form") is String:
		return false
	for key: Variant in packet:
		if not key is String or key not in ["form", "rank", "title", "stage"]:
			return false
	if packet.form == "temporary":
		return packet.size() == 1
	if packet.form != "pilot" or packet.has("title") != packet.has("stage"):
		return false
	if packet.has("rank") and not Career.Ledger.whole(packet.rank, 0, Career.Catalog.LETTERS.size() - 1):
		return false
	if packet.has("title"):
		return packet.title is String and packet.title in Career.Catalog.IDS \
			and Career.Ledger.whole(packet.stage, 0, Career.Catalog.STEPS.size())
	return true


static func make(projection: Dictionary) -> Node3D:
	if not valid(projection):
		return null
	var builder := new()
	return builder._build(projection)


static func attach(skeleton: Skeleton3D, bone_name: String, projection: Dictionary,
		offset: Transform3D = GRIP) -> BoneAttachment3D:
	if not is_instance_valid(skeleton) or skeleton.find_bone(bone_name) < 0 or not offset.is_finite():
		return null
	var visual := make(projection)
	if visual == null:
		return null
	var socket := BoneAttachment3D.new()
	socket.name = "PilotPass"
	skeleton.add_child(socket)
	socket.bone_name = bone_name
	socket.add_child(visual)
	visual.transform = offset
	return socket


# Millimetres on the drawing. Local +Z faces the viewer, +Y is up. Origin
# at the lower left pinch, leaving the seal, title and trim clear of fingers.
func _vertex(point: Vector3, normal: Vector3, tint: Color) -> void:
	_surface.set_normal(normal)
	_surface.set_color(tint)
	_surface.add_vertex((point - PINCH) * MM)


func _triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, tint: Color) -> void:
	_vertex(a, normal, tint)
	_vertex(b, normal, tint)
	_vertex(c, normal, tint)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tint: Color) -> void:
	_triangle(a, b, c, normal, tint)
	_triangle(a, c, d, normal, tint)


func _slab(centre: Vector3, size: Vector2, radius: float, depth: float, tint: Color, rim: Color) -> void:
	var ring := PackedVector3Array()
	var inner := size * 0.5 - Vector2.ONE * radius
	for j: int in 4:
		var corner := Vector2(1 if j in [0, 3] else -1, 1 if j < 2 else -1) * inner
		for i: int in 5:
			var uv := corner + Vector2.from_angle((j + i * 0.25) * PI * 0.5) * radius
			ring.append(centre + Vector3(uv.x, uv.y, 0))
	var lift := Vector3.BACK * depth * 0.5
	for i: int in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		if a.distance_squared_to(b) < 0.0001:
			continue
		var outward := (b - a).cross(Vector3.BACK).normalized()
		_triangle(centre + lift, b + lift, a + lift, Vector3.BACK, tint)
		_triangle(centre - lift, a - lift, b - lift, Vector3.FORWARD, tint)
		_quad(a - lift, a + lift, b + lift, b - lift, outward, rim)


func _line(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var normal := Vector3.BACK if a.z > 0 else Vector3.FORWARD
	var side := (b - a).cross(normal).normalized() * width * 0.5
	_quad(a - side, b - side, b + side, a + side, normal, tint)


func _portal(centre: Vector3, scale: float, ink: Color) -> void:
	var previous := Vector3.ZERO
	for i: int in 24:
		var direction := Vector2.from_angle((-0.15 + i * 1.30 / 23.0) * PI)
		var p := centre + Vector3(direction.x, direction.y, 0) * scale * 0.82
		if i > 0:
			_line(previous, p, scale * 0.11, ink)
		previous = p
	for j: int in 2:
		for i: int in 19:
			var x := i / 9.0 - 1.0
			var p := centre + Vector3(x, sin(PI * x) * 0.10 - 0.08 - j * 0.26, 0) * scale
			if i > 0:
				_line(previous, p, scale * 0.11, ink)
			previous = p
	for d: int in [-1, 1]:
		_line(centre + Vector3(0, 0.51, 0) * scale, centre + Vector3(0.31 * d, 0.11, 0) * scale,
			scale * 0.14, ink)


func _label(root: Node3D, at: Vector3, text: String, width: float, height: float, ink: Color) -> void:
	var label := Label3D.new()
	label.font = Paper.face(1000)
	label.font_size = 64
	label.outline_size = 0
	label.modulate = ink
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.text = text
	var measured := label.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
	label.pixel_size = MM * minf(width / maxf(1.0, measured.x), height / maxf(1.0, measured.y))
	label.position = (at - PINCH) * MM
	root.add_child(label)


func _build(packet: Dictionary) -> Node3D:
	var root := MeshInstance3D.new()
	root.name = "PilotCard"
	var permanent: bool = packet.form == "pilot"
	var color := Seal.BINDING if permanent else Seal.COPPER
	var rank := int(packet.get("rank", -1))
	var accent := Seal.tone(rank) if rank >= 0 else color
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Bound back, cut paper edges, coloured hinge and two short saddle stitches.
	_slab(Vector3.ZERO, Vector2(152, 98), 8, 3.0, color, color.darkened(0.22))
	_slab(Vector3(3, 0, 2.15), Vector2(139, 92), 6, 1.9, SHELL, EDGE)
	_slab(Vector3(-68, 0, 1.35), Vector2(11, 94), 4, 4.0, color.lightened(0.18), color)
	for side: int in [-1, 1]:
		_line(Vector3(-68, 17 * side, 3.65), Vector3(-68, 36 * side, 3.65), 1.5, Seal.LIGHT)
		_line(Vector3(-59, 41 * side, 3.45), Vector3(66, 41 * side, 3.45), 1.45, Seal.BRASS)
		_slab(Vector3(67, 39 * side, 3.3), Vector2(6, 6), 3, 1.25, Seal.LIGHT, Seal.BRASS)
	_portal(Vector3(0, -6, -1.85), 35, Seal.LIGHT)
	_slab(Vector3(-30, 7, 3.65), Vector2(52, 52), 26, 1.0, Seal.BRASS, EDGE)
	_slab(Vector3(-30, 7, 4.45), Vector2(46, 46), 23, 0.85, accent, Seal.LIGHT)
	if rank >= 0:
		_label(root, Vector3(-30, 7, 5.45), Career.rank_letter(rank), 27, 39, Seal.LIGHT)
		for n: int in rank + 1:
			var x := (float(n) - rank * 0.5) * 4.2
			_line(Vector3(x - 31.3, -9, 5.2), Vector3(x - 28.7, -9, 5.2), 2.0, Seal.LIGHT)
	else:
		_portal(Vector3(-30, 4, 5.28), 18, Seal.LIGHT)
	var caption := Language.t("Independent pilot" if permanent else "Temporary pass", "pilot-card")
	_label(root, Vector3(32, 21, 3.8), caption, 63, 16, color)
	_portal(Vector3(32, -5, 3.8), 15, color)
	_slab(Vector3(4, -30, 3.7), Vector2(126, 16), 4, 0.8, color, Seal.BRASS)
	var title := Language.t("Threshold Isle", "pilot-card")
	if packet.has("title"):
		title = Career.stage_title(packet.title, int(packet.stage))
	_label(root, Vector3(4, -30, 4.8), title, 118, 15, SHELL)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.57
	finish.metallic = 0.12
	_surface.set_material(finish)
	_surface.index()
	root.mesh = _surface.commit()
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
