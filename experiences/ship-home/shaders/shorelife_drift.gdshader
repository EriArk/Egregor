// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, specular_disabled;
// orchard silk, copper leaf, mesa husk, gnats, fen lights, prism scales, cinders
uniform int kind;
uniform float age;
uniform float night;
uniform float rain;
uniform vec2 wind;
varying vec3 glow;

mat2 spin(float a) {
	float s = sin(a), c = cos(a);
	return mat2(vec2(c,s), vec2(-s,c));
}

void vertex() {
	vec4 gene = INSTANCE_CUSTOM;
	float phase = gene.z * TAU;
	float t = age * (.84 + .32 * gene.y);
	float size = .65 + .67 * gene.w;
	float yaw = phase + t;
	float roll = 0.;
	vec3 drift = vec3(0.);
	glow = vec3(0.);
	if (kind == 3 || kind == 4) {
		// A figure of eight around a reed head. Nearby lights blink
		// out of phase, coming much closer to the water during rain.
		float a = 1.6*t + phase;
		drift.xz = vec2(.65*sin(a), .52*cos(1.7*a)) + wind*.19;
		drift.y = .72 + gene.x * .92 + .23*sin(2.4*a) - .31*rain;
		float pulse = smoothstep(.38, .96, sin(2.3*t + phase));
		VERTEX.y += max(0., abs(VERTEX.x)-.012) * sin(t*79.+phase);
		yaw = atan(.65*cos(a),.88*sin(1.7*a));
		float lamp = step(.0,VERTEX.z)*step(abs(VERTEX.x),.014);
		if (kind == 4) {
			glow = vec3(.48,1.,.24)*(.16+.84*lamp)*(.24+night)*(.32+1.37*pulse);
			size *= .71 + .44*pulse + .41*night;
		} else {
			size *= .83;
			glow = vec3(.64,.54,.22) * (.32 + .53*pulse)*(.29+.71*lamp);
		}
	} else if (kind == 6) {
		// A short hot updraft, then weight takes over.
		float u = fract(gene.x + t*(.28+.11*gene.z));
		float h = 3.8 + 6.1*gene.w;
		drift.y = .08 + u*(h - u*(h-.53));
		drift.xz = vec2(sin(phase),cos(phase))*u*.85 + wind*(1.24*u*u);
		drift.xz += .29*u*vec2(sin(t*5.+phase),cos(t*6.+phase));
		size *= 1.17;
		roll = 8.*t;
		size *= smoothstep(0.,.06,u)*(1.-smoothstep(.56,1.,u));
		glow = mix(vec3(2.2,1.35,.33),vec3(1.72,.083,.021),smoothstep(.0,.55,u));
		glow *= 1.-smoothstep(.24,.92,u);
		COLOR.rgb *= vec3(.48,.24,.14)*(1.-u);
	} else {
		float u = fract(gene.x + t*(.11+.061*gene.z));
		size *= smoothstep(0.,.13,u)*(1.-smoothstep(.84,1.,u));
		drift.xz = wind*(u-.5)*2.5 + vec2(.25*sin(t*1.6), .23*cos(t*1.32));
		drift.y = .78 + 1.63*gene.w + .31*sin(t*1.88+phase);
		roll = .54*sin(t*2.2 + phase);
		if (kind == 1) {
			drift.y = .16 + (1.-u)*(3.52+gene.w) + .23*sin(t*2.1);
			roll = t*2.95;
			yaw += t*1.46;
			COLOR.rgb *= vec3(1.,.46+.54*gene.x,.63);
		} else if (kind == 2) {
			drift.y = .23 + abs(sin(t*1.47+phase))*(.48+gene.w);
			roll = t*4.53;
		} else if (kind == 5) {
			drift.y = .42 + u*3.1 + .13*sin(t*1.76);
			roll = 2.05*t;
			glow = mix(vec3(.12,.83,1.),vec3(.76,.32,1.),gene.w)*(.36+.58*night);
		}
		glow += COLOR.rgb*.16;
	}
	mat2 rock = spin(roll), turn = spin(yaw);
	VERTEX.xy = rock*VERTEX.xy;
	VERTEX.xz = turn*VERTEX.xz;
	NORMAL.xy = rock*NORMAL.xy;
	NORMAL.xz = turn*NORMAL.xz;
	VERTEX = VERTEX*size + drift;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = glow;
	ROUGHNESS = .84;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(ALBEDO);
		EMISSION = .73*sqrt(EMISSION);
	}
}
