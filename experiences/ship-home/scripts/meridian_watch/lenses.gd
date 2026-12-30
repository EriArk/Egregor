# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Two projections in local space. The chief rays meet the route at z = 0
## in each lens's own frame. Only the caller can supply a passing hull.
const Ribbons := preload("../folds/ribbons.gd")
const REACH := 1250.
const DETAIL := 320.
const SUN := Color("ffcd70")
const TIDE := Color("62fff5")
const LIGHT := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 line_tint : source_color;
uniform float response = 0.;
uniform float horizon;
uniform float fine_limit;
varying vec3 dye;
varying float gain;
varying float soft;

void vertex() {
	// The centreline is a space curve. Only the cross-section turns to
	// the eye, so a side window still resolves the depth of the bow.
	float unit = length(MODELVIEW_MATRIX[0].xyz);
	float reach = UV2.y < 0. ? fine_limit : horizon;
	float range_m = length(MODELVIEW_MATRIX[3].xyz);
	float limit = min(reach, max(10., unit * reach / 54.));
	if (range_m >= limit) {
		gain = 0.;
		soft = 0.;
		dye = vec3(0.);
		POSITION = vec4(2.,2.,2.,1.);
	} else {
		vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
		vec3 axis = mat3(MODELVIEW_MATRIX) * NORMAL;
		float d = length(p);
		vec3 wing = cross(p,axis) / max(.00001,d*unit);
		float aspect = length(wing);
		float px = max(.001,-p.z) * 2. / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
		float width = UV2.x * unit;
		soft = smoothstep(.4,2.8,width / px);
		float span = max(width*(1.+response*.21),1.42*px);
		p += wing * (span * UV.y / max(.001,aspect));
		POSITION = PROJECTION_MATRIX * vec4(p,1.);
		float fade = 1.-smoothstep(.69*limit,limit,range_m);
		gain = abs(UV2.y)*fade*smoothstep(.04,.27,aspect)*smoothstep(.045,.20,d/unit);
		vec3 ink = mix(line_tint,COLOR.rgb,COLOR.a);
		dye = mix(ink,vec3(.78,1.,.95),response*.24);
		if (OUTPUT_IS_SRGB) dye = sqrt(dye);
	}
}

void fragment() {
	float r = abs(UV.y);
	float edge = 1.-r;
	float thread = 1.-smoothstep(.04,mix(.65,.245,soft),r);
	float intensity = (.53+.29*response)*thread + (.23+.32*response)*edge*edge;
	float taper = smoothstep(0.,.115,min(UV.x,1.-UV.x));
	ALBEDO = dye;
	ALPHA = min(1.,intensity * gain * taper);
}
"""

static var _shader: Shader
static var _outline: ArrayMesh
static var _filigree: ArrayMesh

var _centres: PackedVector3Array
var _radius: float
var _glass: Array[ShaderMaterial] = []
var _last := Vector2.ZERO


func _init(first: Vector3, last: Vector3, radius: float) -> void:
	name = "MeridianLenses"
	if radius <= 0. or not is_finite(radius) or not first.is_finite() or not last.is_finite():
		return
	_centres = PackedVector3Array([first, last])
	_radius = radius
	if not _shader:
		_shader = Shader.new()
		_shader.code = LIGHT
		_outline = Optics.new().pattern(false)
		_filigree = Optics.new().pattern(true)
	for i in 2:
		var glass := ShaderMaterial.new()
		glass.shader = _shader
		glass.render_priority = -1 # Behind the cabin glazing, even as its centre crosses the eye.
		glass.set_shader_parameter("line_tint", SUN if i == 0 else TIDE)
		glass.set_shader_parameter("horizon", REACH)
		glass.set_shader_parameter("fine_limit", DETAIL)
		_glass.append(glass)
		_mount(i, _outline, REACH, "Bow")
		_mount(i, _filigree, DETAIL, "Vernier")


func _mount(i: int, shape: ArrayMesh, distance: float, label: String) -> void:
	var view := MeshInstance3D.new()
	view.name = label + str(i)
	view.mesh = shape
	view.material_override = _glass[i]
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.position = _centres[i]
	view.rotation.y = PI * i
	view.scale = Vector3.ONE * _radius
	view.custom_aabb = shape.get_aabb().grow(.12)
	# GameDisplay can halve visibility ranges. Keep the hard cut behind
	# the optical fade even on Near. The fine mesh retires separately.
	view.visibility_range_end = distance * 2.
	add_child(view)


func signal_at(body: Vector3) -> void:
	for i in _glass.size():
		var offset := body - _centres[i]
		var strength := 0.
		if offset.is_finite() and offset.x * offset.x + offset.y * offset.y <= _radius * _radius:
			strength = 1. - smoothstep(.035, .92, absf(offset.z) / _radius)
		if strength != _last[i]:
			_last[i] = strength
			_glass[i].set_shader_parameter("response", strength)


class Optics extends Ribbons:
	# Transparent pigment selects the lens colour. All lengths below are
	# fractions of the corridor radius, including the out-of-plane relief.
	const KEY := Color(0., 0., 0., 0.)
	const ICE := Color("b1fff4")
	const SKY := Color("57bcff")
	const GOLD := Color("ffbd60")
	const Y := Vector3.UP
	const Z := Vector3.BACK
	const START := .103
	const END := 1.184
	var _band := 1.

	func pattern(fine: bool) -> ArrayMesh:
		_band = -1. if fine else 1.
		for sign_x: float in [-1., 1.]:
			var side := Vector3.RIGHT * sign_x
			_resonator(side, fine)
			for up: Vector3 in [Y, -Y]:
				if fine:
					_bow(side, up, Vector2(.066, -.152 * up.y), 16, .012, ICE, .55)
					_divisions(side, up)
				else:
					_bow(side, up, Vector2.ZERO, 20, .041, KEY, 1.15)
					_bow(side, up, Vector2(.126, .216 * up.y), 16, .024, SKY, .78)
					var tip := side * cos(END) + up * sin(END)
					_ray(tip * .888, tip * 1.086, .032, KEY, 1.07)
		return resource(null)

	func _bow(x: Vector3, y: Vector3, arch: Vector2, cuts: int,
			width: float, dye: Color, gain: float) -> void:
		var path := PackedVector3Array()
		for i in cuts + 1:
			var t := float(i) / cuts
			var a := lerpf(START, END, t)
			var sweep := sin(t * PI)
			var radial := x * cos(a) + y * sin(a)
			path.append(radial * (1. + arch.x * sweep) + Z * arch.y * sweep)
		_stroke(path, width, dye, gain)

	func _divisions(x: Vector3, y: Vector3) -> void:
		for i in 9:
			var a := lerpf(START, END, (i + 1.) / 10.)
			var radial := x * cos(a) + y * sin(a)
			var major := i % 4 == 0
			_ray(radial * (.865 if major else .925), radial * .976,
					.017 if major else .009, GOLD if major else KEY, .94)
		for i in 6:
			var a := START + (i + .46) * (END - START) / 6.
			var mark := (x * cos(a) + y * sin(a)) * .829
			var tangent := (y * cos(a) - x * sin(a)) * .037
			_ray(mark - tangent, mark + tangent, .012, KEY, .8)

	# A small armillary on either beam. The inclined planes cross over
	# the ferry's side windows even when the main arc is seen edge-on.
	func _resonator(p: Vector3, fine: bool) -> void:
		if fine:
			_orbit(p, p * .121 - Z * .079, Y * .078 + Z * .061, 20, .015, GOLD)
			_orbit(p, p * .057 + Y * .048, Z * .086 - Y * .052, 16, .013, ICE)
			for direction: Vector3 in [Z, -Z]:
				_ray(p + direction * .184, p + direction * .283, .014, KEY, .86)
				_ray(p + direction * .305, p + direction * .344, .011, ICE, .68)
			return
		_orbit(p, p * .088 + Z * .121, Y * .127, 20, .026, KEY)
		_ray(p - Y * .081, p + Y * .081, .034, ICE, 1.16)
		_ray(p * .914, p * 1.086, .031, KEY, 1.06)
		_ray(p - Z * .174, p + Z * .174, .031, KEY, 1.06)

	func _orbit(p: Vector3, a: Vector3, b: Vector3, cuts: int, width: float, dye: Color) -> void:
		var path := PackedVector3Array()
		for i in cuts:
			var angle := TAU * i / cuts
			path.append(p + a * cos(angle) + b * sin(angle))
		_stroke(path, width, dye, .94, true)

	func _ray(a: Vector3, b: Vector3, width: float, dye: Color, gain: float) -> void:
		_stroke(PackedVector3Array([a, b]), width, dye, gain)

	func _stroke(path: PackedVector3Array, width: float, dye: Color, gain: float, loop := false) -> void:
		var n := path.size()
		var start := points.size()
		var style_code := Vector2(width, gain * _band)
		for i in n:
			var before := path[(i + n - 1) % n if loop else maxi(0, i - 1)]
			var after := path[(i + 1) % n if loop else mini(i + 1, n - 1)]
			var tangent := before.direction_to(after)
			var t := .5 if loop else float(i) / (n - 1)
			var index := points.size()
			vertex(path[i], tangent, dye, Vector2(t, -1.), style_code)
			vertex(path[i], tangent, dye, Vector2(t, 1.), style_code)
			if i > 0:
				face(index - 2, index)
		if loop:
			face(points.size() - 2, start)
