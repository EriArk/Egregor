// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 local;
void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 dye = COLOR.rgb;
	float finish = UV2.x;
	float metal = 1.-step(.5,abs(finish-4.));
	float weave = step(.5,finish)*(1.-step(3.5,finish)) + step(6.5,finish);
	float u = atan(local.x,local.z)*17.188734;
	float du = length(fwidth(local.xz))*17.19/max(.001,length(local.xz));
	float v = UV.y*.167;
	float detail = (1.-smoothstep(.23,.78,fwidth(v))) * (1.-smoothstep(.23,.94,du));
	float grain = sin((u+v*.36)*6.283);
	float coil = sin(v*6.283+.54*grain);
	float twill = sin((v+1.4074074*u)*6.283)*sin((v-1.4074074*u)*6.283);
	vec3 g = fract(floor(local*812.)*.1031);
	g += dot(g,g.yzx+33.33);
	float nap = fract((g.x+g.y)*g.z)-.5;
	if (finish>.5 && finish<1.5) {
		dye *= vec3(.98,.82,.83)*(1.+(.24*coil+.11*grain+.17*twill+.19*nap)*detail);
	} else if (finish>1.5 && finish<2.5) {
		dye *= 1.+(.46*twill+.47*nap)*detail;
	} else if (finish>2.5 && finish<3.5) {
		float seam = 1.-smoothstep(.065,.24,abs(v-1.35));
		float stitch = smoothstep(-.05,.51,sin(u*6.283));
		dye = mix(dye,vec3(.87,.49,.15),detail*seam*stitch*.71);
		dye *= 1.+(.13*twill+.10*nap)*detail;
	} else if (finish>6.5 && finish<7.5) {
		dye *= 1.+(.068*twill+.15*nap)*detail;
	} else if (finish>7.5) {
		float barb = sin(UV.y*137. - abs(UV.x)*9.);
		dye *= .91+.17*barb;
	}
	ALBEDO = dye;
	ROUGHNESS = mix(.72+.07*weave,.255,metal);
	METALLIC = .71*metal;
	SPECULAR = .32+.18*metal;
	EMISSION = dye*(.038+.103*metal);
	RIM = .13*weave;
	RIM_TINT = .69;
}
