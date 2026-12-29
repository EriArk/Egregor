// SPDX-License-Identifier: GPL-3.0-or-later
// Shared opaque coat for both legs and trail lift. Single-surface finish IDs
// from tools/skids, with the local pressure in the first instance channel.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool industrial;
uniform float ready;
uniform float ceiling = 1.e8;

varying vec3 dye;
varying vec3 point;
varying flat int finish;
varying flat float pressure;

void vertex() {
	finish = int(round(COLOR.a * 255.));
	point = VERTEX;
	dye = COLOR.rgb;
	pressure = INSTANCE_CUSTOM.a > .5 ? INSTANCE_CUSTOM.r : ready;
	if (finish == 9) {
		dye *= industrial ? vec3(.73,.325,.131) : vec3(.076,.393,.446);
	} else if (finish == 10) {
		dye *= industrial ? vec3(.951,.645,.219) : vec3(.85,.229,.135);
	}
	// While the folded gear feeds through the belly keep the unused part
	// inside the socket. No fragment discard or separate transparent pass.
	if (ceiling < 1.e7) {
		vec3 vertical = vec3(0.,1.,0.) * mat3(MODEL_MATRIX);
		float excess = MODEL_MATRIX[3].y + dot(vertical, VERTEX) - ceiling;
		VERTEX -= max(0., excess) * vertical / dot(vertical, vertical);
	}
}

float stroke(float dist, float half_width, float aa) {
	return 1. - smoothstep(half_width-aa, half_width+aa, abs(dist));
}

// A mechanical pressure indicator. The needle rotates through 240 degrees
// from the low amber sector to the green band as the shock takes weight.
vec3 gauge(vec2 d, float value) {
	float aa = clamp(fwidth(d.x)+fwidth(d.y), .012, .13)*.58;
	float r = length(d);
	float angle = atan(d.x, d.y + .00001);
	float t = clamp((angle + 2.0944) / 4.1888, 0., 1.);
	float sweep = stroke(angle, 2.0944, aa);
	vec3 mint = vec3(.19,1.,.78);
	vec3 amber = vec3(1.,.494,.122);
	vec3 arc = mix(amber, mint, smoothstep(.73,.76,t));
	float mark = stroke(fract(t * 12. + .5)-.5, .079, aa*2.);
	vec3 dial = vec3(.023,.055,.071);
	dial += arc * stroke(r-.782,.061,aa) * sweep;
	dial += vec3(.94,.857,.659) * mark * sweep * stroke(r-.618,.079,aa);
	float needle = mix(-2.05,2.05,value);
	vec2 axis = vec2(sin(needle),cos(needle));
	float along = dot(axis,d);
	float line = stroke(dot(d,vec2(axis.y,-axis.x)), .036, aa);
	dial += vec3(1.,.782,.515) * line * stroke(along-.25,.438,aa);
	return mix(dial, vec3(.954,.618,.195), stroke(r,.122,aa));
}

void fragment() {
	vec2 at = point.xz + vec2(.49, -.68)*point.y;
	vec2 fleck = texture(grain, at*1.21).ba - .5;
	vec3 coat = dye * (1. + dot(fleck,vec2(.17,.214)));
	float rough = .38 + .12*fleck.x;
	float metal = .13;
	float shine = .107;
	if (finish == 1 || finish == 14) {
		float chrome = finish == 14 ? 1. : 0.;
		metal = .58 + .23*chrome;
		rough = .316 - .091*chrome + .123*fleck.x;
		shine = .413 + .341*chrome;
	} else if (finish == 11 || finish == 16) {
		rough = .795;
		metal = .025;
		shine = .031;
		if (finish == 16) {
			vec2 h = point.xz * mat2(vec2(19.,15.),vec2(19.,-15.));
			vec2 ribs = abs(fract(h + .5) - .5);
			float ridge = stroke(min(ribs.x,ribs.y), .1, .06);
			coat *= 1. - .38*ridge*(1.-smoothstep(.24,.67,fwidth(h.x)));
		}
	} else if (finish == 15) {
		float span = point.x + point.z + point.y*1.04;
		float wave = sin(span * 61.);
		float marks = smoothstep(-.19,.21,wave);
		marks = mix(marks,.52,smoothstep(.024,.12,fwidth(span)));
		coat *= mix(vec3(.132,.17,.192),vec3(.99,.668,.186),marks);
	}
	float eye = clamp(dot(NORMAL,VIEW),0.,1.);
	float edge = pow(1.-eye,3.);
	vec3 ray = (INV_VIEW_MATRIX * vec4(reflect(-VIEW,NORMAL),0.)).xyz;
	float horizon = 1.-smoothstep(.016,.34,abs(ray.y-.16));
	vec3 sky = mix(vec3(.22,.129,.074),vec3(.166,.33,.532),smoothstep(-.46,.82,ray.y));
	sky += horizon*vec3(.4,.567,.631);
	vec3 pigment = OUTPUT_IS_SRGB ? coat*.855 : pow(max(vec3(0.),coat),vec3(2.2));
	ALBEDO = pigment;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = .394;
	EMISSION = pigment * vec3(.132,.146,.173)
			+ sky * (shine+.157*edge) * mix(vec3(1.),coat,metal);
	if (finish == 4 || finish == 13) {
		vec3 lens = finish == 4 ? dye : mix(vec3(1.,.46,.092),vec3(.152,1.,.752),pressure);
		ALBEDO = pigment * .072;
		EMISSION = lens * (.922 + .512*eye) + vec3(.22)*pow(eye,5.);
	} else if (finish == 12) {
		ALBEDO = vec3(.011,.026,.039);
		EMISSION = gauge(2.*UV - vec2(1.), pressure) + sky * (.065 + .223*edge);
	}
}
