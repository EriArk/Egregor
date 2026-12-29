// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D botany : filter_nearest, repeat_disable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform sampler2D occlusion : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec3 island_origin;
uniform float shade_scale;
uniform float reach = 31.;
uniform vec3 light_filter = vec3(1.);
uniform vec3 solar = vec3(.51,.81,-.28);
uniform vec4 weather; // wind, rain, seconds outdoors
uniform vec2 cycle = vec2(1.,0.); // daylight, aquifer
uniform bool vesper = false;
varying vec3 pigment;
varying vec2 fibre;
varying vec2 enamel;

void vertex() {
	// One eye-space test per vertex, coherent across a whole instance.
	// Skip the four texture reads and articulation behind the eye or
	// past a frustum edge. Include the full three-dimensional envelope.
	vec4 centre = MODELVIEW_MATRIX[3];
	vec4 clip = PROJECTION_MATRIX*centre;
	vec2 limit = clip.w+1.26*(vec2(1.)+abs(vec2(PROJECTION_MATRIX[0].x,PROJECTION_MATRIX[1].y)));
	float d = length(centre.xyz);
	if (d>=reach || d<=.49 || any(greaterThan(abs(clip.xy),limit))) {
		VERTEX = vec3(0.);
		pigment = vec3(0.);
		fibre = vec2(0.);
		enamel = vec2(0.);
	} else {
		int row = int(INSTANCE_CUSTOM.x*4.)*3;
		vec4 opened = texelFetch(botany,ivec2(VERTEX_ID,row),0);
		vec4 closed = texelFetch(botany,ivec2(VERTEX_ID,row+1),0);
		vec3 ink = texelFetch(botany,ivec2(VERTEX_ID,row+2),0).rgb;
		float seed = INSTANCE_CUSTOM.z;
		float health = INSTANCE_CUSTOM.w;
		float rain = weather.z;
		float noon = vesper ? 1.-cycle.x : cycle.x;
		float warmed = smoothstep(.04,.89,noon+.34*(seed-.5));
		float spread = mix(.16,.98,warmed)*(1.-.27*rain);
		float spring = smoothstep(.08*seed,.75+.23*seed,cycle.y);
		float unfold = opened.w>1.5 ? spring : min(1.,spread+spring*.19);
		vec3 p = mix(closed.xyz,opened.xyz,unfold);
		vec3 anchor = MODEL_MATRIX[3].xyz - island_origin;
		float size = length(MODEL_MATRIX[1].xyz);
		mat3 local = transpose(mat3(MODEL_MATRIX));
		vec3 up = (local*vec3(0.,1.,0.))/max(.001,size);
		// Pointing away from the face at the ankle, growing upright higher
		// up. The whole shoot shares a gust, then the tips lag behind it.
		float h = max(0.,p.y);
		vec2 breeze = weather.xy/max(1.,length(weather.xy));
		float phase = dot(anchor.xz,breeze)*.81-weather.w*1.82;
		float wave = sin(phase+.56*seed+1.91*h)+.32*sin(2.42*phase+seed*3.);
		float bend = (.024+.034*wave)*h*h;
		vec3 drift = (local*vec3(breeze.x,0.,breeze.y))/max(.001,size);
		p += (up - vec3(0.,1.,0.))*h*.89*smoothstep(.038,.25,h);
		p += drift*bend - up*rain*h*h*.039;
		// Fade in metre space. The near clip clears an eye passing through
		// a slope, keeping blooms beneath standing travellers full size.
		float fade = smoothstep(.49,1.29,d)*(1.-smoothstep(.72*reach,reach,d));
		VERTEX = p*fade;

		float tint = INSTANCE_CUSTOM.y-.5;
		float shade = textureLod(occlusion,.5+anchor.xz*shade_scale,0.).r;
		pigment = ink * vec3(1.+.52*tint,1.+.07*tint,1.-.55*tint);
		pigment *= mix(vec3(.41,.46,.64),vec3(1.),shade);
		pigment *= (.77+.31*health)*(.51+.49*smoothstep(.0,.265,h));
		float luminous = vesper ? mix(1.23,.4,cycle.x) : .38;
		enamel.x = closed.w*luminous*(.58+.72*health+.26*spring);
		enamel.y = opened.w>.5 ? 1. : .0;
		fibre = vec2(opened.x+.56*opened.z,opened.y+.23*opened.z)*vec2(4.7,1.3)+seed;
	}
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	face = dot(face,VIEW)<0. ? -face : face;
	vec3 sun = mat3(VIEW_MATRIX)*solar;
	float top = .5+.5*dot(face,VIEW_MATRIX[1].xyz);
	float incidence = dot(face,sun);
	float transmission = .16+.12*enamel.y;
	float grass = texture(ripples,fibre).g;
	float back = transmission*max(.0,-incidence);
	float key = .055+.53*smoothstep(-.48,.96,incidence)+back;
	float rim = pow(1.-clamp(dot(face,VIEW),.0,1.),3.);
	float highlight = max(.0,dot(face,normalize(VIEW+sun)));
	float gloss = pow(highlight,31.)*(.036+.25*weather.z);
	vec3 tint = mix(vec3(.34,.35,.46),vec3(.58,.62,.69),top);
	vec3 dye = pigment*(.79+.42*grass)*(.99-.14*weather.z);
	vec3 lit = dye*(tint+key)+vec3(.14,.19,.24)*rim*(.23+weather.z*.29)+gloss;
	vec3 color = lit * light_filter + enamel.x*pigment;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(vec3(0.),color)) : color;
}
