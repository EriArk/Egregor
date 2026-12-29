# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One clock, no screen reads, independent viewport, particles or TIME. The
## sight glasses view the same tide. The travelling caustic uses the real
## skinned surfaces; the loose shuttle threads share one small indexed mesh.
const K = preload("../nearshore_arch/joinery.gd")

const CHANNEL := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 flow = vec3(0.,.35,0.);
varying vec2 face;
varying vec2 vanishing;
void vertex() {
	face = VERTEX.xy;
	vec3 view_ray = -(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 eye = normalize(view_ray*mat3(MODELVIEW_MATRIX));
	vanishing = eye.xy*.34;
}
float line(float s, float w) {
	return 1.-smoothstep(.28*w,w+max(.001,fwidth(s)),abs(s));
}
void fragment() {
	float t = flow.x;
	float r = length(face);
	vec2 p = face-vanishing*(1.-smoothstep(.04,1.,r));
	float d = length(p);
	float turn = 4.7*d-t*.40;
	vec2 axis = vec2(cos(turn),sin(turn));
	vec2 q = vec2(dot(axis,p),dot(vec2(-axis.y,axis.x),p));
	vec4 dye = texture(grain,q*.71+.062*axis);
	float fold = q.y+.12*sin(7.*q.x+t*.6)+(dye.b-.5)*.087;
	vec3 pool = mix(vec3(.097,.084,.257),vec3(.34,.17,.42),.5+.5*sin(8.*fold));
	pool = mix(pool,vec3(.051,.506,.601),smoothstep(-.075,.22,fold));
	pool += vec3(.091,.284,.237)*line(fold,.16);
	pool += vec3(.46,.72,.62)*line(fold-.079-.123*q.x,.038);
	pool += vec3(.74,.403,.216)*line(length(p+.22*axis)-.365,.024);
	// Three consecutive guide wheels at increasing depth. The brass
	// teeth are staggered, with the same missing tooth on both eyepieces.
	vec3 col = pool*.62;
	for (int i=0; i<3; i++) {
		float j = float(i);
		vec2 local = face-vanishing*(.26+.25*j);
		float cut = length(local)-(.862-.204*j);
		float spin = t*(i==1 ? -.20 : .16)+j*.9;
		vec2 u = local/max(.005,length(local));
		vec2 v = vec2(cos(spin),sin(spin));
		vec2 a = vec2(dot(u,v),dot(u,vec2(-v.y,v.x)));
		vec2 b = vec2(a.x*a.x-a.y*a.y,2.*a.x*a.y);
		vec2 c = vec2(b.x*b.x-b.y*b.y,2.*b.x*b.y);
		float tooth = smoothstep(.78,.9,c.x*c.x-c.y*c.y)*(1.-smoothstep(.91,.98,a.x));
		col = mix(col,vec3(.043,.076,.164),.74*line(cut,.094));
		col += vec3(.045,.418,.352)*line(cut+.029,.017);
		col += vec3(.875,.513,.203)*line(cut,.013+.043*tooth);
	}
	col += vec3(.98,.76,.34)*exp(-117.*d*d);
	col += vec3(.31,.51,.42)*line(r-.966,.016);
	col += vec3(.134,.264,.218)*flow.z*line(d-.28,.182);
	col *= (1.-.72*smoothstep(.94,1.,r))*(.50+.50*flow.y);
	col = clamp(col,vec3(.012),vec3(.99));
	ALBEDO = OUTPUT_IS_SRGB ? col : col*col;
}
"""

# The cover has its own grazing tint and a broken reflection at the edge.
# It has no depth write and no opaque pane across the face.
const GLASS := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec2 film = vec2(.35,0.);
varying vec3 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	float edge = pow(clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.),2.);
	float stripe = abs(pos.x+.196*pos.z+.35);
	float glint = (1.-smoothstep(.014,.069,stripe))*.56;
	glint += .31*(1.-smoothstep(.004,.017,abs(stripe-.098)));
	float skirt = smoothstep(.86,1.16,abs(pos.z));
	vec3 col = mix(vec3(.12,.49,.59),vec3(.67,.994,.858),clamp(edge+glint+.24*film.y,0.,1.));
	ALBEDO = OUTPUT_IS_SRGB ? col : col*col;
	ALPHA = .061+.23*edge+.11*skirt+glint*film.x*.28;
}
"""

# Actor coordinates in metres even if a garment has its own local axes.
# Subtract translations before multiplying to retain precision at a berth.
const CAUSTIC := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform mat4 actor;
uniform vec4 pulse = vec4(0.);
uniform float phase = 0.;
varying vec3 p;
void vertex() {
	vec3 offset = mat3(MODEL_MATRIX)*VERTEX+(MODEL_MATRIX[3].xyz-actor[3].xyz);
	p = transpose(mat3(actor))*offset;
}
void fragment() {
	float edge = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),1.8);
	float line = p.y-pulse.x;
	float crest = 1.-smoothstep(.006,.041+fwidth(line),abs(line));
	float wake = 1.-smoothstep(.0,.32,abs(line));
	float knot = sin(33.*p.y+14.*p.x+phase*3.)*sin(19.*p.z-11.*p.x-phase*2.);
	float net = 1.-smoothstep(.01,.22+fwidth(knot),abs(knot));
	float tailor = max(.0,pulse.w);
	vec3 col = mix(vec3(.259,.91,.916),vec3(1.,.642,.258),tailor);
	col = mix(col,vec3(.96,.92,.74),crest*.92+pulse.y*.078);
	float veil = .093+.53*edge+.19*net+.22*wake+.49*crest;
	// A diagnostic measures a contour without changing the weave.
	if (pulse.w < -.5) { veil = .36*edge+.13*wake+.58*crest; }
	// Let eyes, markings, clothing and headwear show through the new weave.
	veil *= 1.-.49*smoothstep(.91,1.11,p.y)*(1.-edge);
	ALBEDO = OUTPUT_IS_SRGB ? col : col*col;
	ALPHA = pulse.z*min(.77,veil);
}
"""

# Two banks of shuttle threads lift away from opposite flanks, exchange
# colours and draw back in through the same meridians at stabilisation.
const THREAD := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 pulse = vec4(0.);
uniform float phase = 0.;
varying vec3 tint;
varying float density;
void vertex() {
	float i = UV2.x;
	float side = UV2.y;
	float u = UV.x;
	float w = UV.y;
	float n = fract(i*.618034);
	float a = u*3.141593;
	float h = .031+1.536*u;
	float zone = smoothstep(.086,.254,u)*(1.-smoothstep(.61,.72,u));
	float body = .227+.107*zone+.034*sin(a*4.);
	float front = pulse.x;
	float wake = 1.-smoothstep(.03,.52,abs(h-front));
	float part = (1.-pulse.y)*(1.-smoothstep(.80,1.81,front));
	// A specialist pass ties alternate threads in opposing directions.
	float twist = mix(1.48,mix(-5.,5.,step(.5,n)),pulse.w);
	float bend = (i-2.)*.322+phase*.93+a*twist+side*.543;
	float braid = (n-.5)*.115+sin(bend)*(.052+.121*part);
	float radius = body+.031+.057*n+(.098*wake+.055*part)*sin(a);
	vec3 point = vec3(side*(radius+w*.009),h,.114+braid);
	point.x += side*(.021+.029*pulse.w)*sin(a*4.+bend);
	point.z += w*.007;
	float fringe = .5+.5*cos(bend);
	density = (.36+.36*wake+.19*fringe)*pulse.z*sin(a);
	tint = mix(vec3(.31,.97,.886),vec3(1.,.691,.247),step(.61,n+.28*pulse.w));
	tint = mix(tint,vec3(.83,.97,1.),pulse.y*.71);
	VERTEX = point;
}
void fragment() {
	float cross_section = 1.-smoothstep(.04,1.,abs(UV.y));
	ALBEDO = OUTPUT_IS_SRGB ? tint : tint*tint;
	ALPHA = density*cross_section;
}
"""

var canal: ShaderMaterial
var glass: ShaderMaterial
var _skin: ShaderMaterial
var _silk: ShaderMaterial
var _threads: MeshInstance3D
var _targets: Array[MeshInstance3D] = []
var _fill: OmniLight3D
var _projecting := false

static func _ink(label: String, source: String) -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.resource_name = label
	ink.shader = Shader.new()
	ink.shader.code = source
	return ink

func build(parent: Node3D) -> void:
	canal = _ink("Threshold · pressure gallery",CHANNEL)
	canal.set_shader_parameter(&"grain",K.Finish.shared().get_shader_parameter(&"grain"))
	glass = _ink("Threshold · spun glass",GLASS)
	glass.render_priority = 3
	_skin = _ink("Threshold · fitted caustic",CAUSTIC)
	_silk = _ink("Threshold · renewal",THREAD)
	_silk.render_priority = 1
	var s := K.Sheet.new()
	for side: float in K.SIDES:
		for i in 6:
			for j in 25:
				var first := s.vertices.size()
				for w: float in K.SIDES:
					var u := j/24.
					s.vertices.append(Vector3(.34*side,u*1.52,.1+.01*w))
					s.grain.append(Vector2(u,w))
					s.codes.append(Vector2(i,side))
				if j > 0:
					s.indices.append_array(PackedInt32Array([first-2,first-1,first,first,first-1,first+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s.vertices
	arrays[Mesh.ARRAY_INDEX] = s.indices
	arrays[Mesh.ARRAY_TEX_UV] = s.grain
	arrays[Mesh.ARRAY_TEX_UV2] = s.codes
	_threads = MeshInstance3D.new()
	_threads.name = "Shuttles"
	_threads.mesh = ArrayMesh.new()
	(_threads.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_threads.material_override = _silk
	_threads.custom_aabb = AABB(Vector3(-.74,0,-.19),Vector3(1.48,1.62,.69))
	_threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_threads.hide()
	parent.add_child(_threads)
	_fill = OmniLight3D.new()
	_fill.name = "ReadingLamp"
	_fill.light_color = Color("ffe2b6")
	_fill.omni_range = 2.85
	_fill.omni_attenuation = 1.14
	_fill.shadow_enabled = false
	_fill.hide()
	parent.add_child(_fill)

func dress(visual: Node3D) -> void:
	# Never replace an existing overlay, a material, a blend shape or a skin.
	# Skip tiny facial details and anything worn on a tool socket.
	for mesh: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		if _targets.size() == 14:
			break
		if not mesh.mesh or mesh.material_overlay or mesh.get_aabb().size.length_squared() < .0144:
			continue
		var node: Node3D = mesh
		while node and node != visual and node.visible and not node is BoneAttachment3D:
			node = node.get_parent_node_3d()
		if node == visual:
			_targets.append(mesh)

func show_patient(root: Node3D, f: Dictionary, kind: String, gain: float, still: bool) -> void:
	var level: float = f.energy*gain
	var frame: Transform3D = f.visual.orthonormalized()
	var phase: float = 0. if still else 6.*f.progress
	var style := 1. if kind == "special" else (-1. if kind == "scan" else 0.)
	var pulse := Vector4(f.plane,f.settle,level,style)
	var visible := level > .003
	if visible != _projecting:
		_projecting = visible
		for piece in _targets:
			if not is_instance_valid(piece):
				continue
			if visible and piece.material_overlay == null:
				piece.material_overlay = _skin
			elif not visible and piece.material_overlay == _skin:
				piece.material_overlay = null
	if visible:
		_skin.set_shader_parameter(&"actor",root.global_transform*frame)
		_skin.set_shader_parameter(&"pulse",pulse)
		_skin.set_shader_parameter(&"phase",phase)
	_threads.visible = visible and not still and kind != "scan"
	if _threads.visible:
		_threads.transform = frame
		_silk.set_shader_parameter(&"pulse",pulse)
		_silk.set_shader_parameter(&"phase",phase)
	_fill.position = frame*Vector3(.27,.86,1.06)
	_fill.light_energy = (.45+.24*level)*gain
	_fill.visible = not f.done and gain > .001

func atmosphere(clock: float, gain: float, energy: float) -> void:
	canal.set_shader_parameter(&"flow",Vector3(clock,gain,energy))
	glass.set_shader_parameter(&"film",Vector2(gain,energy))

func clear() -> void:
	for piece in _targets:
		if is_instance_valid(piece) and piece.material_overlay == _skin:
			piece.material_overlay = null
	_targets.clear()
	_projecting = false
	if is_instance_valid(_threads):
		_threads.hide()
	if is_instance_valid(_fill):
		_fill.hide()
