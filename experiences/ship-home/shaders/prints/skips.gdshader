// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
uniform float day = 1.;
varying flat vec4 plume;
varying float level;
varying float vein;

void vertex() {
	plume = INSTANCE_CUSTOM;
	level = VERTEX.y+.5;
	vein = VERTEX.x;
	float kind = plume.x;
	if (kind < .5) {
		// A bead pinches off from the thrown sheet.
		VERTEX.xz *= 1.-VERTEX.y*.84;
		VERTEX.y *= 1.+.69*abs(2.*plume.y-1.);
	} else if (kind > 6.5) {
		VERTEX.x *= 1.17-.71*level;
		VERTEX.z -= .64*level*level;
		VERTEX.x += .16*sin(plume.z)*level;
	} else if (kind > 1.5 && kind < 3.5) {
		VERTEX.z += .38*abs(VERTEX.x)+.29*VERTEX.y*VERTEX.y;
		VERTEX.x += .23*VERTEX.y*VERTEX.y;
	} else if (kind > 3.5 && kind < 4.5) {
		VERTEX.x += VERTEX.y*.31;
	}
	VERTEX *= 1.-smoothstep(.69,1.,plume.y)*.76;
}
void fragment() {
	float kind = plume.x;
	float age = plume.y;
	vec3 col = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) { col *= col*(.305306*col+.682171)+.012523; }
	float sheet = float(kind > 6.5);
	float dew = float(kind < .5)+sheet;
	float leaf = float(kind > 1.5 && kind < 3.5);
	col *= 1.+leaf*(.23*(1.-smoothstep(.02,.052,abs(vein)))-.13*step(.0,vein));
	float hard = float(kind > 3.5 && kind < 4.5);
	float dust = float(kind > 4.5 && kind < 5.5);
	float edge = pow(clamp(1.-abs(dot(NORMAL,VIEW)),0.,1.),2.);
	float drop = mix(.41+.31*edge,.86,level);
	drop *= mix(1.,.34+.38*level,sheet);
	ALBEDO = col*(.66+.46*level);
	ALPHA = mix(mix(.93,drop,dew),.113*(1.-age),dust)*plume.w*(1.-smoothstep(.58,1.,age));
	EMISSION = col*(.15+.29*dew+.38*edge*(dew+hard))*(.35+.65*day);
	ROUGHNESS = .78-.58*dew-.41*hard;
	SPECULAR = .26+.4*(dew+hard);
}
