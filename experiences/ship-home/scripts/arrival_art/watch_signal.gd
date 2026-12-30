# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A second skin on the actual concave meniscus. Only the outline of the
## arrival outfit crosses the water. No face, player model or game gate pulse.
const Craft = preload("craft.gd")

# Height, left and right edge in trainer-avatar-1 centimetres. Eyes at 80,
# shoulder 64, hip 44, knee 26. Keep the cloth and the limbs in separate
# sections so light can pass under the sleeves and between the legs.
const SECTIONS := [
	[ # Loose tee, neck, jaw and the soft, uneven edge of the hair.
		Vector3(39,0,0), Vector3(43,-9,9), Vector3(46,-12,11.5),
		Vector3(49,-11,11), Vector3(53,-9.5,9), Vector3(60,-10,10),
		Vector3(64,-11,10), Vector3(66,-8,9), Vector3(68,-3.8,4),
		Vector3(70,-3.8,4), Vector3(71,-7,6), Vector3(74,-10,10),
		Vector3(77,-12,12.5), Vector3(79,-13.5,13), Vector3(81,-12,12),
		Vector3(83,-15,14), Vector3(87,-14,15), Vector3(90,-14,13),
		Vector3(94,-12,12), Vector3(96,-10,8), Vector3(98,-7,6),
		Vector3(99,-5,2), Vector3(100,-2,-2)
	],
	[ # Hanging hand, wrist, elbow and short sleeve.
		Vector3(34,-21,-21), Vector3(36,-23,-19), Vector3(39,-23,-17),
		Vector3(41,-22,-18), Vector3(43,-21,-17), Vector3(49,-20,-14),
		Vector3(53,-18,-12), Vector3(56,-17,-10), Vector3(57,-19,-8),
		Vector3(62,-15,-6), Vector3(65,-12,-6), Vector3(66,-8,-8)
	],
	[ # The other forearm turns out to catch balance.
		Vector3(43,28,28), Vector3(45,25,31), Vector3(48,21,31),
		Vector3(50,17,28), Vector3(52,15,24), Vector3(55,12,21),
		Vector3(57,9,19), Vector3(59,7,20), Vector3(64,6,14),
		Vector3(66,9,9)
	],
	[ # Canvas shoe, sock, wide turned-up breeches.
		Vector3(0,-14,-14), Vector3(1,-18,-7), Vector3(3,-18,-5),
		Vector3(5,-16,-5), Vector3(8,-13,-5), Vector3(10,-12,-6),
		Vector3(16,-12,-5), Vector3(17,-15,-3), Vector3(20,-16,-3),
		Vector3(25,-14,-2.5), Vector3(33,-13,-1.5), Vector3(39,-12,1),
		Vector3(44,-11,3), Vector3(47,-5,-5)
	],
	[ # Raised knee, heel trailing behind it.
		Vector3(6,16,16), Vector3(7,11,19), Vector3(10,8,19),
		Vector3(14,8,15), Vector3(16,9,15), Vector3(21,10,17),
		Vector3(22,7,20), Vector3(26,7,21), Vector3(30,5,20),
		Vector3(34,2,17), Vector3(39,-1,14), Vector3(44,-3,11),
		Vector3(47,5,5)
	]
]

const INTAKE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec4 tide; // rim, arrival, light, quiet drift
uniform vec4 settle; // descent, lean, wrist, heel
uniform sampler2D sections : filter_linear, repeat_disable;
varying vec2 point;
void vertex() {
	point = VERTEX.xy;
}
float contour(vec2 p, float row) {
	vec4 cut = texture(sections,vec2((p.y+12.5)/128.,(row+.5)/5.));
	vec2 side = (cut.rg-.5)*100.-p.x;
	return max(side.x*cut.b,-side.y*cut.a);
}
void fragment() {
	float r = length(point)/1.839;
	float wave = sin(point.y*14.+tide.w)*.014 + sin(point.y*6.-tide.w*.7)*.025;
	float rim = 1.-smoothstep(.02,.14,abs(r-.88+.04*tide.x+wave*.57));
	float pool = 1.-smoothstep(.25,1.06,r);
	vec3 hue = mix(vec3(.28,.91,.93),vec3(1.,.895,.671),pool);
	hue = mix(hue,vec3(.907,.987,.967),tide.z*.78);
	if (tide.y > 0. && abs(point.x) < .72 && abs(point.y) < 1.1) {
		// Same eye scale as the walker. Let the portal swell bend the edges.
		vec2 p = point*(79.9/1.15);
		p.y += 56.5+settle.x;
		p.x += wave*23.+clamp((p.y-46.)*.083,-.6,4.)+settle.y*smoothstep(48.,94.,p.y);
		float wrist = settle.z*(1.-smoothstep(43.,61.,p.y));
		float heel = settle.w*(1.-smoothstep(12.,33.,p.y));
		float near_side = min(contour(p,0.),contour(p+vec2(wrist*.55,0.),1.));
		near_side = min(near_side,contour(p,3.));
		float far_side = min(contour(p+vec2(-wrist,wrist),2.),contour(p+vec2(heel*.6,heel),4.));
		float blur = mix(6.5,3.6,tide.y);
		float edge = min(near_side,far_side);
		float shadow = 1.-smoothstep(-blur,blur,edge);
		// More water between the eye and the far sleeve and bent leg.
		float wash = .5*smoothstep(-blur,blur,near_side);
		wash += (1.-shadow)*(.42+wave*2.);
		vec3 ink = mix(vec3(.095,.22,.326),vec3(.21,.46,.54),wash);
		hue = mix(hue,ink,shadow*tide.y*(1.-.95*tide.z));
	}
	float veil = tide.x*(.14+.64*rim+.18*pool)+tide.y*pool*.71+tide.z;
	ALBEDO = OUTPUT_IS_SRGB ? hue : hue*hue;
	ALPHA = min(1.,veil)*(1.-smoothstep(.954,1.,r));
}
"""

var _coat := ShaderMaterial.new()
var _pool := MeshInstance3D.new()
var _bounce := OmniLight3D.new()
var _table: MeshInstance3D
var _cup: MeshInstance3D
var _rest := Vector3.ZERO
var _original: Mesh
var _bare: ArrayMesh
var _bell: MeshInstance3D
var _angle := 0.
var _strike := INF

# Five filtered rows, built once. RG holds the edges, BA their normal scales.
func _sections() -> ImageTexture:
	var data := Image.create(128,SECTIONS.size(),false,Image.FORMAT_RGBA8)
	var spans := PackedVector2Array()
	spans.resize(data.get_width())
	for row in SECTIONS.size():
		var cuts: Array = SECTIONS[row]
		var next := 1
		for i in spans.size():
			var h := float(i-12)
			while next < cuts.size()-1 and h > cuts[next].x:
				next += 1
			var a: Vector3 = cuts[next-1]
			var b: Vector3 = cuts[next]
			if h < a.x or h > b.x:
				# Close both ends beyond the tip, including at clamped UVs.
				var tip := a if h < a.x else b
				var gap := minf(14.,absf(h-tip.x))
				spans[i] = Vector2(tip.y+gap,tip.z-gap)
			else:
				var cut := a.lerp(b,(h-a.x)/(b.x-a.x))
				spans[i] = Vector2(cut.y,cut.z)
		# Average over the penumbra. Limit horizontal spread at cuffs and soles.
		for i in spans.size():
			var slope := (spans[mini(i+2,spans.size()-1)]-spans[maxi(i-2,0)])*.25
			var side := spans[i]*.01+Vector2(.5,.5)
			data.set_pixel(i,row,Color(side.x,side.y,
				1./sqrt(1.+minf(1.5,slope.x*slope.x)),1./sqrt(1.+minf(1.5,slope.y*slope.y))))
	return ImageTexture.create_from_image(data)

func build(stage: Node3D, gate: Node3D) -> void:
	var lens := gate.get_node(^"Meniscus") as MeshInstance3D
	_bell = gate.get_node_or_null(^"SoundingBell") as MeshInstance3D
	_coat.shader = Shader.new()
	_coat.shader.code = INTAKE
	_coat.set_shader_parameter(&"sections",_sections())
	_pool.name = "IncomingLight"
	_pool.mesh = lens.mesh
	_pool.material_override = _coat
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.transform = gate.transform*lens.transform.translated_local(Vector3.BACK*.065)
	stage.add_child(_pool)
	_bounce.name = "ReflectedLight"
	_bounce.position = gate.transform*(Craft.EYE+Vector3(.48,-.56,1.38))
	_bounce.light_color = Color("73f4ef")
	_bounce.omni_range = 5.4
	_bounce.shadow_enabled = false
	stage.add_child(_bounce)
	_unbatch(stage,gate)

# The household is one indexed surface. Split only its draw indices, once,
# while the watch is running. The island's shared mesh remains immutable.
func _unbatch(stage: Node3D, gate: Node3D) -> void:
	_table = gate.get_node_or_null(^"Household") as MeshInstance3D
	var cut: Vector2i = gate.get_meta(&"watch_saucer",Vector2i.ZERO)
	if not _table or cut.x >= cut.y:
		return
	_original = _table.mesh
	var data := _original.surface_get_arrays(0)
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if cut.y > indices.size():
		return
	# Joinery.face emits consecutive vertices per face. Only upload the
	# cup's own vertices to its moving draw, with a matching small AABB.
	var subset := indices.slice(cut.x,cut.y)
	var first := subset[0]
	var count := 0
	for i in subset.size():
		subset[i] -= first
		count = maxi(count,subset[i]+1)
	var tea := []
	tea.resize(Mesh.ARRAY_MAX)
	for slot: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		tea[slot] = data[slot].slice(first,first+count)
	tea[Mesh.ARRAY_INDEX] = subset
	var dish := ArrayMesh.new()
	dish.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tea)
	_bare = ArrayMesh.new()
	data[Mesh.ARRAY_INDEX] = indices.slice(0,cut.x)+indices.slice(cut.y)
	_bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_cup = MeshInstance3D.new()
	_cup.name = "TeaBreak"
	_cup.mesh = dish
	_cup.material_override = _table.material_override
	_cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cup.visibility_range_end = _table.visibility_range_end
	_cup.transform = gate.transform*_table.transform
	_rest = _cup.position
	stage.add_child(_cup)
	_table.mesh = _bare

# One damped response to the change of pressure, first crest at 23.90.
# Return any independent swing written by Gate.tick during the shot.
func _chime(age: float, drift: float) -> void:
	if not is_instance_valid(_bell):
		return
	var borrowed := is_finite(_strike) and is_equal_approx(_strike,_bell.rotation.z)
	if drift <= 0. or age < 0. or age >= 2.43:
		if borrowed:
			_bell.rotation.z = _angle
		_strike = INF
		return
	if not borrowed:
		_angle = _bell.rotation.z
	var swing := sin(PI*age/.7)*smoothstep(0.,.13,age)*(1.-smoothstep(.35,2.43,age))
	_strike = _angle+.211*drift*swing
	_bell.rotation.z = _strike

func pose(t: float, drift: float, offset: Vector3) -> void:
	if is_instance_valid(_cup):
		_cup.position = _rest+offset
	_chime(t-23.55,drift)
	var signal_strength := smoothstep(23.55,25.25,t)
	_pool.visible = signal_strength > 0.
	_bounce.visible = _pool.visible
	if not _pool.visible:
		return
	var figure := smoothstep(35.95,37.78,t)
	var light := smoothstep(38.32,40.,t)
	_coat.set_shader_parameter(&"tide",Vector4(signal_strength,figure,light,(t-23.55)*drift))
	if figure > 0.:
		# The hand catches up first, then the dangling foot. Absolute shot time.
		_coat.set_shader_parameter(&"settle",Vector4(-12.*(1.-figure),
			2.4*(.5-smoothstep(36.6,39.6,t)),2.6*(smoothstep(36.7,38.9,t)-.5),
			4.*(smoothstep(37.25,39.8,t)-.5))*drift)
	_bounce.light_energy = signal_strength*(1.54+drift*.45)+figure*.79+light*.39

func release() -> void:
	_chime(-1.,0.)
	if is_instance_valid(_table) and _bare and _table.mesh == _bare:
		_table.mesh = _original
