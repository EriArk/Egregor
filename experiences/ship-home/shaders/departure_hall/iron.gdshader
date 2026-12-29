// SPDX-License-Identifier: GPL-3.0-or-later
// One opaque surface per kit part. Two channels of vertex visibility,
// a room-space lamp and occlusion field, one reflected vault per house.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D contacts : repeat_disable, filter_linear;
uniform sampler2D specimens : repeat_disable, filter_linear_mipmap;
uniform sampler2D radiance : repeat_enable, filter_linear_mipmap;
uniform vec3 enamel;
uniform vec3 cloth;
uniform vec3 signal_tint : source_color;
uniform vec3 origin;
uniform vec3 port;
uniform vec3 starboard;
uniform vec4 course_0;
uniform vec4 course_1;
uniform vec4 course_2;
uniform vec4 bearing_0;
uniform vec4 bearing_1;
uniform vec4 bearing_2;
uniform float phase;
varying vec3 ink;
varying vec3 room;
varying vec3 normal_in_room;
varying vec3 eye;
varying flat int finish;

void vertex() {
	finish = int(round(COLOR.a * 255.));
	ink = COLOR.rgb;
	if (finish == 8) ink *= enamel;
	if (finish == 6) ink *= cloth;
	ink *= ink;
	if (finish == 5) {
		// Keep roots and the first row of each leaf on the iron stem.
		float tip = clamp(UV.y,0.,1.);
		VERTEX.x += .019*tip*tip*sin(phase*13.+VERTEX.z*1.73+VERTEX.y);
	}
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room = world-origin;
	eye = CAMERA_POSITION_WORLD-world;
	normal_in_room = mat3(MODEL_MATRIX)*NORMAL;
}

vec3 vault(vec3 ray, float roughness) {
	vec3 extent = vec3(14.76,6.14,9.41);
	vec3 p = clamp(room-vec3(0.,6.14,0.),.01-extent,extent-.01);
	vec3 length_to_wall = (extent-sign(ray)*p)/max(abs(ray),vec3(.0001));
	float travel = min(length_to_wall.x,min(length_to_wall.y,length_to_wall.z));
	vec3 d = normalize(p+ray*travel+vec3(.0,3.94,.0));
	vec2 uv = vec2(.5+atan(d.z,d.x+.00001)/TAU,.5+asin(clamp(d.y,-1.,1.))/PI);
	vec3 lamp = textureLod(radiance,uv,roughness).rgb;
	return lamp*lamp*6.;
}

// Sample the installed exhibit in its own coordinates. Brass trim,
// branches, a palm crown or a scalloped awning leave different shadows.
// A single filtered lookup serves the closest of all six sockets.
vec2 exhibit(vec2 uv) {
	bool left = uv.y < 0.;
	vec3 order = left ? port : starboard;
	vec4 a = left ? vec4(course_0.xy,bearing_0.xy) : vec4(course_0.zw,bearing_0.zw);
	vec4 b = left ? vec4(course_1.xy,bearing_1.xy) : vec4(course_1.zw,bearing_1.zw);
	vec4 c = left ? vec4(course_2.xy,bearing_2.xy) : vec4(course_2.zw,bearing_2.zw);
	vec4 base = b;
	float tile = order.y;
	if (uv.x < .5*(a.x+b.x)) {
		base = a;
		tile = order.x;
	} else if (uv.x > .5*(b.x+c.x)) {
		base = c;
		tile = order.z;
	}
	vec2 d = uv-base.xy;
	vec2 at = vec2(base.z*d.x-base.w*d.y,base.w*d.x+base.z*d.y)*.125;
	vec2 cell = vec2(mod(tile,4.),floor(tile*.25));
	float lod = clamp(length(fwidth(uv))*8.-.34,0.,2.);
	vec2 st = (cell+clamp(.5+at,vec2(.016),vec2(.984)))*vec2(.25,.5);
	return mix(textureLod(specimens,st,lod).rg,vec2(1.),smoothstep(.41,.48,max(abs(at.x),abs(at.y))));
}

void fragment() {
	vec3 n = normalize(normal_in_room);
	vec3 v = normalize(eye);
	vec3 paint = ink;
	vec2 sample_at = room.xz+vec2(.43,.76)*room.y;
	vec4 brush = texture(grain,sample_at*.634);
	vec2 patina = brush.ba-.5;
	float ao = UV2.x;
	float lamp = UV2.y;
	float shine = .071;
	float metal = .119;
	float blur = 2.67;
	float side_light = .45;
	float aisle = 0.;
	if (finish == 10) {
		vec2 st = room.xz*vec2(.03125,.046875)+.5;
		vec4 field = texture(contacts,st);
		vec2 mask = exhibit(room.xz);
		ao = field.r*(.52+.48*field.r)*mask.r*(.81+.19*mask.g);
		lamp = field.g*field.g;
		side_light = field.b*(.07+.93*mask.g);
		aisle = field.a;
		// Inlaid stone tiles with a rolled brass thread by the aisle.
		vec2 slab = vec2(room.x*.689,room.z*.712);
		vec2 edge = min(fract(slab),1.-fract(slab));
		vec2 seam = smoothstep(vec2(.0),max(.008+fwidth(slab),vec2(.009)),edge);
		float fade = 1.-smoothstep(.017,.164,max(fwidth(slab).x,fwidth(slab).y));
		paint *= mix(1.,.64+.36*seam.x*seam.y,fade);
		paint *= .844+.113*patina.x+.164*patina.y;
		shine = .167;
		blur = 1.79+patina.x*.264;
		metal = .177;
	} else if (finish == 0) {
		vec2 wood = texture(grain,UV*vec2(.61,.409)).rg;
		paint *= clamp(.964+1.66*(wood.x-.52)+.16*patina.y,.47,1.49);
		shine = .117;
	} else if (finish == 1) {
		metal = .884;
		shine = .331;
		blur = 1.62+.86*patina.x;
		paint *= 1.+.296*patina.x+.17*patina.y;
	} else if (finish == 5) {
		if (dot(n,v)<0.) n = -n;
		float vein = 1.-smoothstep(.041,.112+fwidth(UV.x),abs(UV.x));
		paint *= .916+.162*patina.x+.21*vein;
		ao = mix(ao,1.,.21);
		metal = .021;
		shine = .028;
	} else if (finish == 6 || finish == 3) {
		paint *= .981+.251*patina.x;
		shine = .014;
		metal = .023;
	} else if (finish == 12) {
		n.xz += vec2(sin(room.z*12.+phase*22.),cos(room.x*14.+phase*17.))*.041+patina*.041;
		n = normalize(n);
		shine = .404;
		blur = 1.12;
		metal = .246;
	} else {
		paint *= 1.+.179*patina.x;
	}

	float face = clamp(abs(dot(n,v)),0.,1.);
	float rim = pow(1.-face,3.);
	vec3 ray = reflect(-v,n);
	vec3 sheen = vault(ray,blur);
	float key = max(dot(n,vec3(.413,.719,.58)),0.);
	float fill = max(dot(n,vec3(-.769,.314,-.556)),0.);
	vec3 warm = vec3(1.,.599,.254);
	vec3 cool = mix(vec3(.45,.716,1.),signal_tint,.344);
	vec3 diffuse = vec3(.243,.267,.352)+vec3(.894,.818,.653)*key*(.26+.674*side_light);
	diffuse += vec3(.92,.758,.53)*fill*.32+cool*max(n.y,.0)*.13;
	diffuse += warm*(.151+1.56*lamp+.375*aisle);
	float flare = pow(max(0.,1.-abs(ray.y-.383)),11.);
	vec3 lighting = paint*diffuse*ao;
	lighting += (.33*rim+shine)*sheen*mix(vec3(1.),paint,.416*metal)*ao;
	lighting += metal*ao*(flare*.147*warm+rim*.256*cool);
	lighting += vec3(.009,.015,.031)*(.66+.334*n.y);
	if (finish==4 || finish==11) {
		lighting = ink*(finish==4 ? 1.429 : 1.099);
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(lighting,vec3(.0))) : lighting;
}
