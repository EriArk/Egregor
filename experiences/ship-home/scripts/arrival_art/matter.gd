# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A solid, two-sided meniscus. Only the fine wakes in front of it blend.
## The island supplies the entire clock, including for Compatibility.
const K = preload("../nearshore_arch/joinery.gd")
const Craft = preload("craft.gd")
const Landing = preload("landing.gd")
const LENS := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 flow = vec4(0.,4.,4.,0.);
varying vec2 face;
varying vec2 recess;
void vertex() {
	face = VERTEX.xy/1.839;
	float rim = clamp(1.-dot(face,face),0.,1.);
	float tide = sin(5.*face.x+flow.x*1.4)*sin(face.y*6.-flow.x);
	VERTEX.z += rim*(.024*tide + .142*flow.w);
	vec3 toward = -(MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 eye = (toward*mat3(MODELVIEW_MATRIX))/max(.4,length(toward));
	recess = face - eye.xy*.215*rim;
}
float ribbon(float u, float width) {
	float edge = max(.001,fwidth(u));
	return 1.-smoothstep(width*.29,width+edge,abs(u));
}
float incoming(vec2 p, float age) {
	float swell = smoothstep(0.,.127,age)*(1.-smoothstep(.14,.73,age));
	return swell * (ribbon(length(p)-age*1.72,.156)+.67*exp(-7.*dot(p,p)));
}
void fragment() {
	float t = flow.x;
	float r = length(face);
	vec2 p = recess + .044*vec2(cos(t*.46),sin(t*.6));
	// The front and back folds turn at different depths; there is no
	// angular seam across the centre, even at an almost tangential view.
	float d = length(p);
	float a = 4.32*d + .24*sin(t*.8)-t*.32;
	vec2 dir = vec2(cos(a),sin(a));
	vec2 q = vec2(dot(p,dir),dot(p,vec2(-dir.y,dir.x)));
	vec4 comb = texture(grain, q*.52+vec2(.024*sin(t),.018*cos(t*.6)));
	vec4 silt = texture(grain, mat2(vec2(1.1,-.52),vec2(.52,1.1))*p + .051*dir);
	float current = (comb.g-.5)*.097 + (silt.b-.5)*.076;
	float thread = q.y + .143*sin(5.6*q.x+t*.6)+current;
	float split = thread - .094-.125*q.x;
	float curl = length(p+dir*.281)-.476+current*.8;
	float wash = .5+.5*sin(6.*thread+1.4*d+.37*cos(2.*t));
	vec3 rgb = mix(vec3(.069,.085,.246),vec3(.29,.175,.498),wash);
	rgb = mix(rgb,vec3(.067,.626,.708),smoothstep(-.12,.23,thread)*(.84+.16*comb.r));
	rgb += vec3(.084,.224,.255)*ribbon(thread,.177);
	rgb += vec3(.239,.46,.428)*ribbon(split,.074)*(.65+.6*comb.g);
	rgb += vec3(.226,.366,.386)*ribbon(split-.055,.014);
	rgb += vec3(.604,.337,.186)*ribbon(curl,.028)*smoothstep(.08,.81,d);
	rgb += vec3(.467,.209,.235)*ribbon(curl-.054,.092)*(.2+.8*silt.r);
	// Pearl at the vanishing point and a deep contact line under the lip.
	rgb += vec3(.934,.718,.316)*exp(-58.*dot(p,p));
	rgb += vec3(.054,.19,.168)*smoothstep(.58,.943,r);
	float braid = r+.016*sin(face.y*18.+t*1.2)+current*.3;
	rgb += vec3(.342,.667,.544)*ribbon(braid-.89,.034);
	rgb *= 1.-.35*smoothstep(.91,.981,r);
	rgb += vec3(.28,.702,.557)*ribbon(r-.982,.023);
	float wake = incoming(face-vec2(.0,-.173),flow.y)+incoming(face-vec2(-.425,-.173),flow.z);
	rgb += vec3(.482,.524,.402)*min(wake,1.27);
	rgb += (silt.a-.5)*.047;
	rgb = clamp(rgb,vec3(.008),vec3(1.35));
	ALBEDO = OUTPUT_IS_SRGB ? rgb : rgb*rgb;
}
"""

# UV.x is length along one ribbon, UV.y is the signed half width. UV2
# carries the independent arrival slot and blade number. Inactive blades
# collapse to a point; the whole surface sleeps between arrivals.
const WAKE := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec2 age = vec2(4.);
uniform float delay;
uniform vec3 first;
uniform vec3 second;
uniform vec3 start_first;
uniform vec3 start_second;
varying vec3 light_tint;
varying float radiance;
void vertex() {
	bool guest = UV2.x > .5;
	float t = guest ? age.y : age.x;
	vec3 end = guest ? second : first;
	vec3 begin = guest ? start_second : start_first;
	float i = UV2.y;
	float u = UV.x;
	float width = UV.y;
	float seed = fract(.261+i*.618034);
	float turn = i*2.399963 + (guest ? 1.31 : .0);
	vec3 point = end;
	float glow = .0;
	light_tint = mix(vec3(.382,1.,.95),vec3(1.,.709,.239),step(.649,seed));
	if (i < 7.) {
		float fade = smoothstep(.0,.125,t)*(1.-smoothstep(delay-.132,delay+.085,t));
		float path = clamp(t/delay - u*(.21+.26*seed),0.,1.);
		// A short taper already in front of the throat at release. The
		// middle stays open for the real player and their falling pose.
		float angle = turn + path*2.63 - u*.32;
		float radius = .488+.21*sin(3.141593*path)+.092*seed;
		point = mix(begin,end,path);
		point.y += .59+1.32*path*(1.-path);
		point.xy += vec2(cos(angle),sin(angle))*(radius+width*(.013+.013*seed)*fade);
		point.y = max(end.y+.026,point.y);
		glow = fade*(.45+.52*seed);
	} else if (i < 21.) {
		// Loose light thrown up from the welt after contact.
		float life = clamp((t-delay-.112*seed)/(.391+.292*seed),0.,1.);
		float phase = max(.0,life-.079*u);
		vec2 dir = vec2(cos(turn),sin(turn));
		point.xz += dir*(.235+(.342+.431*seed)*phase);
		point.xz += vec2(dir.y,-dir.x)*width*(.009+.013*seed)*sin(3.141593*life);
		point.y += .034+(1.26+seed*.967)*phase*(1.-phase);
		glow = sin(life*3.141593);
	} else {
		float life = clamp((t-delay)/.531,.0,1.);
		float angle = (i-21.)*2.094395+u*1.921+.49*life;
		vec2 dir = vec2(cos(angle),sin(angle));
		point.xz += dir*(.197+(.765+.016*width)*life+.021*width);
		point.y += .02+.05*sin(life*3.141593);
		glow = (1.-life)*smoothstep(.0,.119,life);
	}
	vec3 eye = (MODELVIEW_MATRIX * vec4(point,1.)).xyz;
	radiance = max(.0,glow)*smoothstep(.38,.94,-eye.z);
	VERTEX = glow > .0001 ? point : end;
}
void fragment() {
	float thread = 1.-smoothstep(.07,1.,abs(UV.y));
	float tail = smoothstep(0.,.23,UV.x)*(1.-smoothstep(.48,1.,UV.x));
	ALBEDO = light_tint;
	ALPHA = radiance*thread*tail;
}
"""

var lens: ShaderMaterial
var threads: MeshInstance3D
var burst: ShaderMaterial
var bounce: OmniLight3D

func build(k: K, release: Vector3, guest_release: Vector3, fall: float) -> void:
	lens = _paint("Threshold · tide pool",LENS)
	lens.set_shader_parameter("grain",K.Finish.shared().get_shader_parameter("grain"))
	var skin := _part(k.root,"Meniscus",_pool(),lens)
	skin.transform = Craft.spindle()
	skin.extra_cull_margin = .18
	burst = _paint("Threshold · luminous lint",WAKE)
	burst.set_shader_parameter("first",Landing.PRIMARY)
	burst.set_shader_parameter("second",Landing.SPARE)
	burst.set_shader_parameter("start_first",release)
	burst.set_shader_parameter("start_second",guest_release)
	burst.set_shader_parameter("delay",fall)
	threads = _part(k.root,"Handoff",_ribbons(),burst)
	threads.custom_aabb = AABB(Vector3(-2.567,.09,-2.73),Vector3(3.688,3.047,4.12))
	threads.hide()
	bounce = OmniLight3D.new()
	bounce.name = "PoolLight"
	bounce.position = Craft.EYE+Vector3(0,-.71,1.01)
	bounce.light_color = Color("7df9ea")
	bounce.omni_range = 4.47
	bounce.omni_attenuation = 1.48
	bounce.shadow_enabled = false
	bounce.hide()
	k.root.add_child(bounce)

static func _paint(label: String, code: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = label
	material.shader = Shader.new()
	material.shader.code = code
	return material

static func _part(parent: Node3D, label: String, mesh: ArrayMesh, coat: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = coat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _pool() -> ArrayMesh:
	# Share concentric rings instead of a screen-facing quad. Leave .025 m
	# inside the ironwork around the entire circumference.
	const N := 64
	const BANDS := 8
	var xyz := PackedVector3Array([Vector3(0,0,-.132)])
	var index := PackedInt32Array()
	for i in BANDS:
		var r := (i+1.)/BANDS
		for j in N:
			var dir := Vector2.from_angle(j*TAU/N)*r*1.839
			xyz.append(Vector3(dir.x,dir.y,-.132+.15*r*r))
			var a := 1+i*N+j
			var b := 1+i*N+(j+1)%N
			if i == 0:
				index.append_array(PackedInt32Array([0,b,a]))
			else:
				index.append_array(PackedInt32Array([a-N,b,a,a-N,b-N,b]))
	return _mesh(xyz,index)

static func _ribbons() -> ArrayMesh:
	var xyz := PackedVector3Array()
	var index := PackedInt32Array()
	var uv := PackedVector2Array()
	var id := PackedVector2Array()
	for slot in 2:
		var start := Landing.SPARE if slot == 1 else Landing.PRIMARY
		for i in 24:
			var count := 12 if i < 7 else (4 if i < 21 else 16)
			for cut in range(count+1):
				var a := xyz.size()
				for s: float in K.SIDES:
					var t := float(cut)/count
					xyz.append(start+Vector3(s*.01,.015,t*.214))
					uv.append(Vector2(t,s))
					id.append(Vector2(slot,i))
				if cut > 0:
					index.append_array(PackedInt32Array([a-2,a-1,a,a-1,a+1,a]))
	return _mesh(xyz,index,uv,id)

static func _mesh(xyz: PackedVector3Array, indices: PackedInt32Array,
		uv := PackedVector2Array(), id := PackedVector2Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = xyz
	arrays[Mesh.ARRAY_INDEX] = indices
	if not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = id
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
