# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Metres throughout. Profile coordinates are (forward, height), seen from +X.
## Each rigid assembly becomes one indexed surface, including its different metals.
enum {
	INK, GUN, IRON, STEEL, DAMASK, HONED, BRASS, COPPER, BONE, WOOD, LEATHER,
	CORD, OXBLOOD, JADE, SEA, PAINT, GLASS, QUARTZ, AMBER, RUBBER, LINEN, FIELD, HOT
}
const RGB := [
	"19262d","334650","64747b","9faeb2","728891","d6dfdb","d3a061","af6744",
	"e2cea3","915438","593831","ba8452","8f4233","31766c","284c5c","9eb6bf",
	"367589","70cdda","eba351","28262a","ceb789","75e5ee","ff9a51"
]
# Roughness, metallic response, cut pattern. Small colour changes are in object
# space. Fade the cutter pitch before a period falls below the pixel footprint.
const SURFACE := [
	Vector3(.52,.38,1), Vector3(.41,.57,1), Vector3(.43,.62,1),
	Vector3(.33,.67,1), Vector3(.38,.62,2), Vector3(.26,.69,1),
	Vector3(.34,.62,1), Vector3(.43,.53,1), Vector3(.38,.04,3),
	Vector3(.52,.02,3), Vector3(.70,0,4), Vector3(.76,0,4),
	Vector3(.46,.14,0), Vector3(.36,.19,0), Vector3(.39,.32,1),
	Vector3(.42,.25,1), Vector3(.19,.35,0), Vector3(.24,.24,0),
	Vector3(.26,.26,0), Vector3(.81,0,0), Vector3(.79,0,4),
	Vector3(.28,.18,5), Vector3(.37,.18,5)
]
const CUT := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 pos;
varying vec3 base;
float line_wave(float phase) {
	return sin(phase) * (1.0 - smoothstep(1.25, 3.05, fwidth(phase)));
}
void vertex() {
	pos = VERTEX;
	base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	float kind = UV2.x;
	float variation = 0.0;
	float grain = pos.y - pos.z * .31 + pos.x * .55;
	if (kind < .5) {
		variation = 0.0;
	} else if (kind < 1.5) {
		variation = .032 * line_wave(3200.0 * grain);
	} else if (kind < 2.5) {
		float fold = pos.z + .007 * sin(pos.y * 24.0) + .0025 * sin(pos.y * 63.0 + pos.z * 115.0);
		variation = .078 * line_wave(fold * 920.0) + .043 * line_wave(fold * 1880.0);
	} else if (kind < 3.5) {
		float growth = pos.x * .74 + pos.z * .21 + pos.y + .004 * sin(pos.z * 47.0 + pos.y * 12.0);
		variation = .059 * line_wave(760.0 * growth) + .038 * line_wave(1510.0 * growth);
	} else if (kind < 4.5) {
		variation = .055 * line_wave(grain * 1510.0) * line_wave((pos.x + pos.z) * 1790.0);
	}
	ALBEDO = base * (1.0 + variation);
	ROUGHNESS = clamp(UV.x + .56 * variation, .16, .91);
	METALLIC = UV.y;
	SPECULAR = .42;
	EMISSION = base * UV2.y;
}
"""
static var stock: ShaderMaterial
var colors := PackedColorArray()
var texture_cut := PackedVector2Array()
var surface_kind := PackedVector2Array()
var frame := Transform3D.IDENTITY
var pivot := Vector3.ZERO
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _tones := PackedColorArray()
var _cuts := PackedVector2Array()
var _kinds := PackedVector2Array()
var _indices := PackedInt32Array()


func palette(paint: Color, finish: String) -> void:
	if stock == null:
		var shader := Shader.new()
		shader.code = CUT
		stock = ShaderMaterial.new()
		stock.resource_name = "Nearshore • worked surfaces"
		stock.shader = shader
	for i in RGB.size():
		var trait_row: Vector3 = SURFACE[i]
		var rough := trait_row.x
		if i in [PAINT, SEA, OXBLOOD, JADE, WOOD, GUN, LEATHER, BONE]:
			if finish == "matte":
				rough = minf(.85, rough + .26)
			elif finish == "lacquer":
				rough = .22
		texture_cut.append(Vector2(rough, trait_row.y))
		surface_kind.append(Vector2(trait_row.z, .42 if i in [FIELD, HOT] else 0.0))
		colors.append(paint if i == PAINT else Color(RGB[i]))


func bake() -> ArrayMesh:
	if _points.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _tones
	arrays[Mesh.ARRAY_TEX_UV] = _cuts
	arrays[Mesh.ARRAY_TEX_UV2] = _kinds
	arrays[Mesh.ARRAY_INDEX] = _indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, stock)
	_points = PackedVector3Array()
	_normals = PackedVector3Array()
	_tones = PackedColorArray()
	_cuts = PackedVector2Array()
	_kinds = PackedVector2Array()
	_indices = PackedInt32Array()
	return result


static func p(forward: float, height: float, side := 0.0) -> Vector3:
	return Vector3(side, height, -forward)


static func axis(z: Vector3) -> Basis:
	var along := z.normalized()
	var guide := Vector3.RIGHT if absf(along.x) < .94 else Vector3.UP
	var up := along.cross(guide).normalized()
	return Basis(up.cross(along), up, along)


func _vertex(v: Vector3, normal: Vector3, tint: int) -> void:
	_points.append(frame * v - pivot)
	_normals.append(normal)
	_tones.append(colors[tint])
	_cuts.append(texture_cut[tint])
	_kinds.append(surface_kind[tint])


# Right-hand modelling order, reversed indices for Godot's clockwise fronts.
func face(a: Vector3, b: Vector3, c: Vector3, tint: int, d := Vector3.INF) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-20:
		return
	normal = frame.basis * normal.normalized()
	var index := _points.size()
	_vertex(a, normal, tint)
	_vertex(b, normal, tint)
	_vertex(c, normal, tint)
	_indices.append(index)
	_indices.append(index + 2)
	_indices.append(index + 1)
	if d != Vector3.INF:
		_vertex(d, normal, tint)
		_indices.append(index)
		_indices.append(index + 3)
		_indices.append(index + 2)


func join(a: PackedVector3Array, b: PackedVector3Array, tint: int) -> void:
	for i in a.size():
		var j := (i + 1) % a.size()
		face(a[i], a[j], b[j], tint, b[i])


func cap(rim: PackedVector3Array, center: Vector3, tint: int, reverse := false) -> void:
	for i in rim.size():
		var j := (i + 1) % rim.size()
		if reverse:
			face(center, rim[j], rim[i], tint)
		else:
			face(center, rim[i], rim[j], tint)


static func circle(at: Vector3, basis: Basis, radius: float, n: int, oval := 1.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		ring.append(at + (basis.x * cos(a) + basis.y * sin(a) * oval) * radius)
	return ring


func rod(a: Vector3, b: Vector3, radius: float, tint: int, n := 10, end := -1.0, bevel := 0.0) -> void:
	if end < 0.0:
		end = radius
	var local := axis(b - a)
	var step := minf(bevel, minf(a.distance_to(b) * .36, minf(radius, end) * .45))
	var start := circle(a, local, radius - step, n)
	var stop := circle(b, local, end - step, n)
	cap(start, a, tint, true)
	cap(stop, b, tint)
	if step > 0.0:
		var first := circle(a + local.z * step, local, radius, n)
		var last := circle(b - local.z * step, local, end, n)
		join(start, first, tint)
		join(first, last, tint)
		join(last, stop, tint)
	else:
		join(start, stop, tint)


# A genuine bore, also used for hollow cuffs and sockets.
func tube(a: Vector3, b: Vector3, outer: float, inner: float, tint: int, n := 14,
		flare := 1.0, oval := 1.0) -> void:
	var basis := axis(b - a)
	var start := circle(a, basis, outer, n, oval)
	var stop := circle(b, basis, outer * flare, n, oval)
	var mouth := circle(b, basis, inner * flare, n, oval)
	var throat := circle(a, basis, inner, n, oval)
	join(start, stop, tint)
	join(stop, mouth, tint)
	join(mouth, throat, INK)
	join(throat, start, tint)


# Parallel transported sections keep bent pipes and woven cords continuous.
func sweep(path: PackedVector3Array, r: float, tint: int, n := 7, end := -1.0,
		closed := false) -> void:
	var count := path.size()
	if end < 0.0:
		end = r
	var along := (path[1] - path[-1 if closed else 0]).normalized()
	var x := axis(along).x
	var first: PackedVector3Array
	var last: PackedVector3Array
	for i in count:
		var a := path[(i + count - 1) % count if closed else maxi(0, i - 1)]
		var b := path[(i + 1) % count if closed else mini(count - 1, i + 1)]
		along = (b - a).normalized()
		var y := along.cross(x).normalized()
		x = y.cross(along)
		var ring := circle(path[i], Basis(x, y, along), lerpf(r, end, float(i)/(count - 1)), n)
		if i > 0:
			join(last, ring, tint)
		else:
			first = ring
		last = ring
	if closed:
		join(last, first, tint)
	else:
		cap(first, path[0], tint, true)
		cap(last, path[-1], tint)


func hoop(c: Vector3, normal: Vector3, radius: float, section: float, tint: int,
		oval := 1.0, n := 20, facets := 6) -> void:
	sweep(circle(c, axis(normal), radius, n, oval), section, tint, facets, -1.0, true)


# Bevel using a bounded mitre at each profile vertex. Triangulate concave cuts
# (thumb holes, hooks, grip heels) instead of fanning them across the opening.
func plate(points: Array, width: float, tint: int, bevel := .003, side := 0.0,
		edge := -1) -> void:
	var cut := PackedVector2Array()
	for i in range(0, points.size(), 2):
		cut.append(Vector2(points[i], points[i + 1]))
	if Geometry2D.is_polygon_clockwise(cut):
		cut.reverse()
	var back := PackedVector3Array()
	var front := PackedVector3Array()
	var inset := PackedVector2Array()
	var h := width * .5
	var step := minf(h * .7, bevel)
	for i in cut.size():
		var v := cut[i]
		var before := v - cut[i - 1]
		var after := cut[(i + 1) % cut.size()] - v
		var left := -before.normalized().orthogonal()
		var right := -after.normalized().orthogonal()
		var limit := minf(step, .26 * minf(before.length(), after.length()))
		var shift := (left + right) * (limit / maxf(.55, 1.0 + left.dot(right)))
		inset.append(v + shift)
		front.append(p(v.x, v.y, side + h - step))
		back.append(p(v.x, v.y, side - h + step))
	var indices := Geometry2D.triangulate_polygon(inset)
	if indices.is_empty():
		inset = cut
		indices = Geometry2D.triangulate_polygon(inset)
	var top := PackedVector3Array()
	var bottom := PackedVector3Array()
	for v in inset:
		top.append(p(v.x, v.y, side + h))
		bottom.append(p(v.x, v.y, side - h))
	join(back, front, tint)
	if step > 0.0:
		join(front, top, tint if edge < 0 else edge)
		join(bottom, back, tint if edge < 0 else edge)
	for k in range(0, indices.size(), 3):
		var i := indices[k]
		var j := indices[k + 1]
		var l := indices[k + 2]
		face(top[i], top[j], top[l], tint)
		face(bottom[l], bottom[j], bottom[i], tint)


func block(c: Vector3, size: Vector3, tint: int, bevel := .002) -> void:
	var f := -c.z
	var y := c.y
	var h := size.y * .5
	var w := size.z * .5
	var r := minf(bevel, minf(w, h) * .65)
	if r > 0.0:
		plate([f-w+r,y-h, f+w-r,y-h, f+w,y-h+r, f+w,y+h-r,
			f+w-r,y+h, f-w+r,y+h, f-w,y+h-r, f-w,y-h+r], size.x, tint, r, c.x)
	else:
		plate([f-w,y-h, f+w,y-h, f+w,y+h, f-w,y+h], size.x, tint, 0., c.x)


func pin(c: Vector3, width: float, radius := .004, metal := BRASS) -> void:
	var d := Vector3.RIGHT * (width * .5)
	rod(c-d, c+d, radius, metal, 8)
	if radius >= .005:
		rod(c-d*1.025, c+d*1.025, radius*.43, INK, 6)
