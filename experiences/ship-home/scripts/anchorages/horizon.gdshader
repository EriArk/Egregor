// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 enamel : source_color;
uniform vec3 signal_colour : source_color;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 ink;
varying vec3 p;
varying float lit;
varying float metal;
varying float face;

void vertex() {
	int finish = int(round(COLOR.a*255.));
	vec3 base = pow(COLOR.rgb,vec3(2.2));
	if (finish==8) base *= enamel;
	p = VERTEX;
	vec3 key = normalize(vec3(.414,.85,-.618));
	float direct = max(dot(NORMAL,key),0.);
	float warm = max(dot(NORMAL,vec3(-.69,.48,.53)),0.);
	ink = base*(vec3(.109,.144,.238)+vec3(.94,.825,.67)*direct+vec3(.321,.162,.091)*warm);
	lit = finish==11 ? 1.:0.;
	metal = finish==1 ? 1.:0.;
	face = 1.-abs(NORMAL.y);
	if (lit>.5) {
		ink = base.r>base.b*1.45 ? base*vec3(1.9,1.4,1.):mix(base,signal_colour,.45)*1.51;
	}
}

void fragment() {
	vec2 sheet = vec2(p.x+p.z*.68,p.y*.785-p.z*.041);
	vec2 patina = texture(grain,sheet*.195).ba-.5;
	float grazing = pow(1.-clamp(abs(dot(VIEW,NORMAL)),0.,1.),3.);
	float level = p.y*.222+.073;
	float line = 1.-smoothstep(.012,.037,abs(fract(level)-.5));
	line *= 1.-smoothstep(.023,.182,fwidth(level));
	vec3 finish = ink*(.996+.195*patina.x+.14*patina.y-line*.234*face);
	vec3 bounce = vec3(.055,.092,.161)*(.54+.571*metal)*grazing;
	float edge = pow(max(0.,1.-abs(reflect(-VIEW,NORMAL).y)),9.);
	bounce += metal*edge*vec3(.113,.064,.03);
	ALBEDO = mix(finish+bounce,ink,lit);
	if (OUTPUT_IS_SRGB) ALBEDO = sqrt(max(vec3(0.),ALBEDO));
}
