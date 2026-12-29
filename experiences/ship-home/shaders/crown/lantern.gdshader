// SPDX-License-Identifier: GPL-3.0-or-later
// Opaque station enamel and self-lit lenses in a single compatibility draw.
// Lantern finish IDs occupy the low nibble. Moving faces carry the centre
// of their bearing in UV. The shaft itself and load paths are stationary.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 enamel : source_color;
uniform vec3 signal_colour : source_color;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float phase;
varying vec3 surface;
varying vec3 p;
varying float polish;
varying float lamp;

void vertex() {
	int coating = int(round(COLOR.a*255.));
	if (coating >= 16) {
		bool vertical = coating >= 32;
		// Whole revolutions over Godot's default one-hour TIME wrap.
		float rate = vertical ? -PI/15. : PI/10.;
		if (coating==30) rate /= 12.;
		float a = rate * TIME + phase;
		mat2 roll = mat2(vec2(cos(a),sin(a)), vec2(-sin(a),cos(a)));
		if (vertical) {
			VERTEX.xz = UV + roll*(VERTEX.xz-UV);
			NORMAL.xz = roll*NORMAL.xz;
		} else {
			VERTEX.yz = UV + roll*(VERTEX.yz-UV);
			NORMAL.yz = roll*NORMAL.yz;
		}
		coating = coating % 16;
	}
	p = VERTEX;
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	if (coating==8) paint *= enamel;
	float light = max(0., dot(NORMAL, normalize(vec3(.414,.85,-.618))));
	float fill = max(0., dot(NORMAL, vec3(-.69,.48,.53)));
	surface = paint*(vec3(.12,.156,.25)+vec3(.94,.825,.67)*light+vec3(.38,.215,.131)*fill);
	polish = coating==1 ? 1. : .23;
	lamp = 0.;
	if (coating==12) {
		// Dyed panes over a dark lining. The local signal colours the glass.
		surface = mix(paint,signal_colour,.19)*(.33+.58*light+.17*NORMAL.y);
		polish = 1.62;
	} else if (coating==11 || coating==13 || coating==14) {
		lamp = 1.;
		surface = paint.r>paint.b*1.45 ? paint*vec3(1.84,1.41,1.) : mix(paint,signal_colour,.41)*1.41;
		if (coating==13) surface *= .88+.27*sin(TIME*(PI/1.8)+phase+p.y*.094);
	}
}

void fragment() {
	vec2 sheet = vec2(p.x+p.z*.68,p.y*.785-p.z*.041);
	vec2 patina = texture(grain,sheet*.195).ba-.5;
	float grazing = pow(1.-clamp(abs(dot(VIEW,NORMAL)),0.,1.),3.);
	float gleam = pow(max(0.,1.-abs(reflect(-VIEW,NORMAL).y-.09)),12.);
	vec3 ink = surface*(.994+.207*patina.x+.165*patina.y);
	float seam = p.y*.224+.071;
	float channel = 1.-smoothstep(.006,.028,abs(fract(seam)-.5));
	channel *= 1.-smoothstep(.023,.158,fwidth(seam));
	ink *= 1.-.16*channel;
	ink += grazing*(.48+.58*polish)*vec3(.068,.13,.216);
	ink += polish*gleam*vec3(.161,.113,.075);
	ALBEDO = mix(ink,surface,lamp);
	if (OUTPUT_IS_SRGB) ALBEDO = sqrt(max(vec3(0.),ALBEDO));
}
