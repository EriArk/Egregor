// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int family;
uniform float age;
uniform float wet;
uniform float day;
uniform float bloom;
uniform float rush;
uniform vec2 wind;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

varying float gleam;
varying float gloss;
varying vec3 surface;

void vertex() {
	float phase = INSTANCE_CUSTOM.x * TAU;
	float bend = UV2.y;
	// Bark and beds share the coast's already resident detail tile.
	// Coordinates are attached to the unbent surface, not the camera.
	surface = vec3(VERTEX.x + .48*VERTEX.z, VERTEX.y + .22*VERTEX.z, VERTEX.y);
	surface.xy += INSTANCE_CUSTOM.xy*2.;
	float charge = UV2.x;
	float beat = 0.5 + 0.5 * sin(age * 3.1 + phase - VERTEX.y * 2.6);
	float h = max(0., VERTEX.y);
	if (bend > 0.0) {
		// UV is a delta in the radial plane. On a night lily each
		// petal unfolds about its own joint, leaving the stem intact.
		if (family == 2 && UV.x > 0.) {
			float open = clamp(bloom + .048*sin(phase+age*1.67), 0., 1.);
			VERTEX.xz += normalize(VERTEX.xz) * UV.x * open;
			VERTEX.y += UV.y * open;
			NORMAL.y += open * .55;
		}
		vec2 heading = INSTANCE_CUSTOM.zw*2.-1.;
		mat2 to_local = mat2(heading, vec2(-heading.y, heading.x));
		vec2 airflow = to_local * wind;
		vec2 sway = airflow * (.033 + .022*sin(age*2.43+phase+h));
		sway += vec2(.033, .019) * sin(age*2.21 + phase + VERTEX.x*2.);
		if (family == 3) {
			// Pressure bows each pitcher as its neighbour answers.
			float flex = rush * (.5 + .5*sign(heading.x)*sin(5.7*age));
			VERTEX.y -= .055*h*bend*flex;
			VERTEX.x += .076*h*bend*flex;
		}
		if (family == 1 || family == 5) {
			sway += airflow * .135 * rush * (beat + .4);
		}
		VERTEX.xz += bend*sway*h;
		VERTEX.y += .021 * h * bend * sin(4.2*age + phase + VERTEX.x*4.);
	}
	vec3 tone = COLOR.rgb;
	float tint = INSTANCE_CUSTOM.y-.5;
	tone *= vec3(1.+.25*tint,1.+.24*tint,1.-.45*tint);
	// Mineral bands cross the cut faces. The flame travels up the
	// fractured throats, the note crosses the lip of each wind flute.
	if (family >= 4 && bend < .01) {
		float strata = sin(VERTEX.y*27. + 2.*VERTEX.x + sin(VERTEX.z*9.));
		tone *= .93 + .07*strata;
		if (family == 6) {
			beat = .5+.5*sin(age*6.+phase-h*4.);
			tone = mix(tone, vec3(1.,.54,.087), rush*beat*charge*.47);
		}
	}
	COLOR.rgb = tone * mix(.58,1.,smoothstep(-.07,.38,VERTEX.y));
	gleam = charge * (.37 + .55*(1.-day) + .29*beat + rush*(.33+.97*beat));
	gloss = family == 4 ? .81 : charge*.42;
}

void fragment() {
	if (!FRONT_FACING) { NORMAL *= -1.; }
	vec3 chip = texture(grain, surface.xy * vec2(.76,.51)).rgb;
	float rim = 1. - clamp(dot(NORMAL, VIEW), 0., 1.);
	float shine = rim * rim * gloss;
	vec3 coat = COLOR.rgb;
	vec3 hot = vec3(0.);
	if (family >= 4 && UV2.y < .01) {
		// Jagged seams in the grain follow the strata. Only the fresh
		// fractures inside an ash chimney expose hot glass.
		float level = surface.z*6.2 + .24*sin(surface.x*7.) + chip.g*.84;
		float seam = abs(fract(level)-.5);
		float flake = 1.-smoothstep(.019,.101,seam);
		coat *= (.63 + .81*chip.b) * (1.-.27*flake);
		NORMAL = normalize(NORMAL + vec3(chip.rg-.5,0.)*.37);
		if (family == 6) {
			float fissure = flake * smoothstep(.39,.68,chip.b) * smoothstep(.02,.46,surface.z);
			hot = vec3(.97,.156,.015)*fissure*(.34+1.12*rush);
		} else if (family == 4) {
			hot = vec3(.08,.25,.27)*shine*(.71+.74*rush);
		}
	} else {
		coat *= .84 + .35*chip.b;
	}
	ALBEDO = coat;
	ROUGHNESS = clamp(.83 - gloss*.69 - wet*.23, .18, .9);
	METALLIC = gloss * .19;
	EMISSION = coat*(.035 + gleam + .31*shine) + hot;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = sqrt(ALBEDO);
		EMISSION = sqrt(EMISSION)*.64;
	}
}
