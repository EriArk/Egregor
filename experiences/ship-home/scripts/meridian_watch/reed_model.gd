# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Optical reduction of Pier 03 in its underway configuration. The display
## owns the position, heading and exposure. The prow is local +Z.
const Forming := preload("../nearshore_arch/forming.gd")
const LENGTH := .36
const SILVER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform float strength : hint_range(0., 1.) = 0.;
varying float upward;
void vertex() {
	upward = NORMAL.y;
}
void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = 1. - clamp(dot(n, VIEW), 0., 1.);
	float shade = .78 + .19 * upward + .13 * dot(n, vec3(-.48, .72, .5));
	vec3 ink = COLOR.rgb * shade;
	// Joinery stores GLASS (6) and LIT (4) in UV2.x. The silvered panes
	// catch a broad strip of light without a second glass pass.
	if (UV2.x > 5.5) {
		float horizon = reflect(-VIEW, n).y;
		float glint = 1. - smoothstep(.025, .17, abs(horizon - .23));
		ink = mix(vec3(.055,.14,.21), COLOR.rgb, smoothstep(-.52,.6,horizon));
		ink += vec3(.42,.39,.25) * glint;
	} else if (UV2.x > 3.5) {
		ink = COLOR.rgb * (1.12 + .52 * strength);
	}
	ink *= .81 + .25 * strength;
	ink += vec3(.28, .96, .86) * (.035 + .055 * strength + edge * edge * (.30 + .24 * strength));
	ALBEDO = OUTPUT_IS_SRGB ? ink : ink * ink;
}
"""

static var _shape: ArrayMesh
static var _silver: Shader
var _coat := ShaderMaterial.new()
var _strength := 0.


func _init() -> void:
	name = "Reed03"
	if not _shape:
		_shape = Tram.new().cast_hull()
		_silver = Shader.new()
		_silver.code = SILVER
	_coat.shader = _silver
	var image := MeshInstance3D.new()
	image.name = "Reflection"
	image.mesh = _shape
	image.material_override = _coat
	image.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	image.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(image)


func illuminate(strength: float) -> void:
	var level := clampf(strength, 0., 1.) if is_finite(strength) else 0.
	if level != _strength:
		_strength = level
		_coat.set_shader_parameter("strength", level)


# Sample the stations of tools/pier03/ferry/{fairing,coach}.gd in their
# original metres. The bake tools themselves are excluded from the game.
class Tram extends Forming:
	const STEM := 2.45
	const AFT := 9.87
	const BAY := 5.65
	const HALF := PI * .5
	const LINTEL := 2.68
	const SEA := Color("23554c")
	const POOL := Color("538775")
	const SHELL := Color("ece0cb")
	const GLASS := Color("6898a2")
	const RUBY := Color("fe6b3c")

	func cast_hull() -> ArrayMesh:
		k = K.new("reed", Transform3D.IDENTITY, 0, [SEA, K.GOLD, SHELL, MINT, 0.])
		_body()
		for side: float in K.SIDES:
			_coach(side)
			_placard(side)
			_lamps(side)
		_roof()
		var points := k.sheet.vertices
		var bounds := AABB(points[0], Vector3.ZERO)
		for p in points:
			bounds = bounds.expand(p)
		var centre := bounds.get_center()
		var ratio := LENGTH / bounds.size.z
		for i in points.size():
			points[i] = (points[i] - centre) * ratio
		k.sheet.vertices = points
		k.root.free()
		return k.sheet.mesh()

	# Each horizontal course has two elliptical ends and straight gunwales.
	# Heights, half-beam, fore and aft reaches, then finish to the next row.
	func _sweep(rows: Array, stern: float) -> void:
		var courses: Array[Course] = []
		for row: Array in rows:
			var ring := Course.new()
			var h: float = row[0]
			var w: float = row[1]
			for end in 2:
				var bow := end == 0
				var z := -STEM if bow else -stern
				var reach: float = row[2 + end]
				# On the short shell both arcs share their endpoints.
				var inset := 1 if not bow and stern == STEM else 0
				for i in range(inset, 13 - inset):
					var a := PI * (i / 12. - .5 + end)
					var x := w * sin(a)
					var y := h
					# Recess the panoramic screen under its arched visor.
					if bow and h == LINTEL:
						y = 1.51 + 1.24 * sqrt(maxf(0., 1. - pow(absf(a) / 1.47, 2.33)))
						x -= .40 * cos(a) * sin(a)
					ring.points.append(Vector3(x, y, z + reach * cos(a)))
					ring.tangent.append(Vector3(w * cos(a), 0., -reach * sin(a)))
				if stern == AFT:
					# The visor returns to lintel height before the first pane.
					ring.points.append(Vector3(w if bow else -w, h, -2.82))
					ring.tangent.append(-Z if bow else Z)
			courses.append(ring)
		_skin(courses, rows, true, true, 4)
		for i: int in [0, -1]:
			var centre := Vector3(0., rows[i][0], -(STEM + stern) * .5)
			_cap(courses[i], centre, Y, rows[i][4], rows[i][5], i == -1)

	func _body() -> void:
		_sweep([
			[-.91, 1.93, .91, 1.50, GASKET, K.ENAMEL],
			[-.39, 2.53, 1.20, 1.91, JADE, K.ENAMEL],
			[.09, 2.64, 1.04, 2.02, K.GOLD, K.METAL],
			[.32, 2.68, 1.04, 2.06, SEA, K.ENAMEL],
			[1.16, 2.65, 1.73, 2.04, K.GOLD, K.METAL],
			[1.36, 2.65, 2.02, 2.04, GLASS, K.GLASS],
			[LINTEL, 2.65, 1.63, 2.04, SHELL, K.ENAMEL],
			[2.92, 2.65, 1.69, 2.04, SEA, K.ENAMEL],
			[3.15, 2.68, 1.73, 2.13, K.GOLD, K.METAL],
			[3.34, 2.75, 1.78, 2.20, POOL, K.ENAMEL],
			[3.58, 2.44, 1.58, 1.88, POOL, K.ENAMEL],
			[3.76, 1.67, 1.08, 1.29, POOL, K.ENAMEL],
			[3.87, .52, .33, .41, POOL, K.ENAMEL]], AFT)
		# The ivory impact shell returns immediately behind the cheeks.
		_sweep([
			[-.32, 2.09, 1.34, .26, IVORY, K.ENAMEL],
			[-.06, 2.79, 2.17, .26, SHELL, K.ENAMEL],
			[.56, 3.09, 2.53, .26, SHELL, K.ENAMEL],
			[1.08, 2.96, 2.39, .26, SHELL, K.ENAMEL],
			[1.31, 2.72, 2.12, .26, GASKET, K.ENAMEL],
			[1.40, 2.65, 2.06, .26, GASKET, K.ENAMEL]], STEM)
		_lens(Vector3(0., 3.035, -.73), Basis.IDENTITY, SOFT)
		plate(Vector3(0., .91, -12.02), Vector3(1.36, .39, .54), .18,
				BRONZE, K.METAL, Basis(Y, PI), 1)

	func _coach(s: float) -> void:
		# Closed cream leaves at the real boarding bay, between unequal bays.
		k.place(Vector3(2.65 * s, 0., -BAY), s * HALF)
		for d: float in [2.61, 3.33, 7.97, 9.84]:
			k.box(Vector3((d - BAY) * s, 2., 0.), Vector3(.18, 1.43, .17), SEA, K.ENAMEL)
		k.box(Vector3(0., 1.47, .04), Vector3(2.36, 2.32, .22), SHELL, K.ENAMEL)
		for j: float in K.SIDES:
			var pane := Vector3(.56 * j, 1.84, .15)
			plate(pane, Vector3(.84, 1.32, .086), .16, GLASS, K.GLASS, Basis.IDENTITY, 1)
		k.box(Vector3(0., 1.46, .15), Vector3(.088, 2.29, .058), BRONZE, K.METAL)
		k.box(Vector3(0., .43, .15), Vector3(2.36, .19, .07), JADE, K.ENAMEL)
		k.place()
		# Two front mullions and five panes around the curved stern.
		k.beam(Vector3(2.30 * s, 1.36, -1.44), Vector3(2.13 * s, 2.46, -1.63),
				.11, .11, K.GOLD, K.METAL, Vector3(.8 * s, 0., .6))
		for a: float in [.314, .942]:
			var p := Vector3(2.65 * s * sin(a), 2., -AFT - 2.04 * cos(a))
			k.box(p, Vector3(.145, 1.45, .14), SEA, K.ENAMEL, Basis(Y, -s * a))

	func _placard(s: float) -> void:
		# Keep the luminous digits of the cast 03 readable at dial scale.
		k.place(Vector3(2.99 * s, 3.02, -3.195), s * 1.15)
		form(Vector3.ZERO, Basis.IDENTITY, [
			[.68, .37, .14, -.46, SEA, K.ENAMEL],
			[.72, .40, .15, -.06, K.GOLD, K.METAL],
			[.64, .32, .12, .01, GASKET, K.ENAMEL]], 1)
		_stroke(Vector3(-.232, 0., .025), Vector2(.143, .208), 0., TAU, 12)
		_stroke(Vector3(.193, .104, .025), Vector2(.14, .104), -HALF, PI * .87, 7)
		_stroke(Vector3(.193, -.104, .025), Vector2(.14, .104), -PI * .87, HALF, 7)
		k.place()

	func _stroke(p: Vector3, r: Vector2, start: float, stop: float, cuts: int) -> void:
		var a: Vector3
		var b: Vector3
		for i in cuts + 1:
			var u := Vector2.from_angle(lerpf(start, stop, float(i) / cuts))
			var outer := p + Vector3((r.x + .047) * u.x, (r.y + .047) * u.y, 0.)
			var inner := p + Vector3((r.x - .047) * u.x, (r.y - .047) * u.y, 0.)
			if i > 0:
				k.face(a, outer, inner, b, SOFT, K.LIT)
			a = outer
			b = inner

	func _lamps(s: float) -> void:
		_lens(Vector3(s * 1.86, 1.01, -.55), Basis(Y, s * .56) * Basis(X, -.49), AMBER)
		_lens(Vector3(s * 1.81, .91, -11.39), Basis(Y, PI - s * .61), RUBY)

	func _lens(p: Vector3, axes: Basis, dye: Color) -> void:
		form(p, axes, [
			[.395, .18, .14, -.14, GASKET, K.ENAMEL],
			[.395, .18, .14, .047, K.GOLD, K.METAL],
			[.31, .111, .09, .116, dye, K.LIT]], 1)

	func _roof() -> void:
		for s: float in K.SIDES:
			var tilt := Basis(Z, -.106 * s)
			for d: float in [4.96, 8.06]:
				var vent := Vector3(1.354 * s, 3.76, -d)
				k.box(vent, Vector3(.93, .18, 1.68), K.GOLD, K.METAL, tilt)
				k.box(vent + tilt.y * .10, Vector3(.71, .066, 1.44), JADE, K.ENAMEL, tilt)
		turn(Vector3(-.217, 4.189, -5.87), DECK, [
			[.25, -.39, JADE, K.ENAMEL],
			[.18, -.08, K.GOLD, K.METAL],
			[.30, .01, SEA, K.ENAMEL],
			[.27, .13, K.GOLD, K.METAL],
			[.117, .23, K.GOLD, K.METAL],
			[.048, .482, K.GOLD, K.METAL]], 1)
