// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec4 accent : source_color;
uniform vec3 light_filter = vec3(1.);
uniform int family;
uniform vec3 flow; // visit seconds, rain, springs
uniform float reach;

varying vec3 skin;
varying vec2 water_uv;
varying float height;
varying float gleam;
varying float visibility;
varying float slope;

void vertex() {
	float phase = INSTANCE_CUSTOM.x * 6.283185;
	float depth = INSTANCE_CUSTOM.y * .236;
	float turn = 4.*(INSTANCE_CUSTOM.z-.5);
	float tone = INSTANCE_CUSTOM.w;
	float joint = max(0.,UV.x);
	float fringe = max(0.,-UV.x);
	vec3 p = VERTEX;
	float side = sign(p.x);
	if (family < 2) {
		// A narrow travelling wave at the shoulders becomes a broad
		// lateral stroke at the fork. Fold the near fin on the inside.
		float aft = smoothstep(-.133,.352,p.z);
		float kick = sin(phase-9.4*p.z);
		p.x += (.006+.061*aft*aft)*kick + turn*.49*p.z*max(0.,p.z);
		p.z -= .012*aft*kick*kick;
		float paddle = phase*.999 - .4*side*turn;
		p.y += joint*.028*sin(paddle)+fringe*.008*sin(phase+side*fringe);
		p.x += side*joint*(.012*cos(paddle)-.009*max(0.,turn*side));
		p.z += joint*.031*cos(paddle)+fringe*.021*sin(phase*.999+side);
	} else if (family == 2) {
		// An undulating ribbon propels the cuttle mantle-first.
		float wave = phase-17.*p.z+side*.19;
		p.y += joint*(.039+.009*turn*side)*sin(wave);
		p.x += side*joint*.009*cos(wave)+fringe*.024*sin(phase-9.*p.z);
		p.x += turn*.47*max(0.,p.z)*p.z;
		p.z += joint*.01*cos(wave)+fringe*.014*sin(phase-4.*fringe);
	} else {
		// Opposite front and rear flippers. Sweep low on the power
		// stroke and fold toward the shell on the recovery stroke.
		float stroke = phase+(p.z>0. ? 3.141593 : 0.)+.16*side;
		float sweep = sin(stroke);
		p.z += joint*.083*sweep;
		p.y -= joint*.039*cos(stroke);
		p.x += joint*side*(.016-.041*sweep*sweep-.018*max(.0,side*turn));
		p.y += .01*smoothstep(.15,.27,-p.z)*sin(phase+.41);
	}
	p.y += .0035*sin(phase+.31) - p.x*turn*.084 - depth;
	height = p.y;
	vec3 eye = inverse(MODELVIEW_MATRIX)[3].xyz;
	vec3 sight = normalize(eye-p);
	slope = max(.0,sight.y);
	// The lagoon is opaque. Project only the submerged part to the
	// surface along the refracted sight line (air/water index ratio).
	// The dry back, eyes and raised fins retain their true height.
	vec2 ray = .75*sight.xz;
	float column = max(.0,.012-height);
	p.xz += column*ray*inversesqrt(max(.43,1.-dot(ray,ray)));
	p.y += column;
	VERTEX = p;
	water_uv = (MODEL_MATRIX*vec4(p,1.)).xz;
	float d = length(MODELVIEW_MATRIX[3].xyz);
	visibility = (1.-smoothstep(.73*reach,reach,d))*smoothstep(.38,1.14,d);
	gleam = UV.y;
	float warm = tone-.5;
	skin = COLOR.rgb*vec3(1.+.76*warm,1.-.12*warm,1.-.62*warm);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	vec3 sun = mat3(VIEW_MATRIX)*vec3(.51,.81,-.28);
	float facing = .65+.49*max(0.,dot(n,sun));
	float glitter = pow(max(.0,dot(n,normalize(VIEW+sun))),36.);
	vec4 wave = texture(ripples,water_uv*.44+flow.x*vec2(.012,-.031));
	float beam = smoothstep(.56,.75,wave.g+.083*wave.a);
	float below = 1.-smoothstep(-.027,.008,height+.014*(wave.r-.5));
	float down = smoothstep(.0,.212,-height);
	float edge = 1.-smoothstep(.003,.014,abs(height+.012*(wave.b-.5)));
	vec3 pigment = skin*facing;
	vec3 glint = mix(accent.rgb*accent.rgb,vec3(.72,.98,1.),.57);
	float bright = gleam*(.49+.34*flow.z);
	pigment *= 1.-.31*below;
	pigment += vec3(.073,.15,.13)*below*beam;
	pigment += glint*(.32*edge+(.33+.18*flow.y)*glitter+bright*beam*.21);
	ALBEDO = pigment*mix(light_filter,vec3(1.),min(1.,bright));
	ALBEDO += glint*gleam*.17*(.36+flow.z);
	if (OUTPUT_IS_SRGB) ALBEDO = sqrt(ALBEDO);
	ALPHA = visibility*(1.-.96*down)*(1.-below*(.49-.38*slope));
}
