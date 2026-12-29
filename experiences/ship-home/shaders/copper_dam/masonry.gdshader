// SPDX-License-Identifier: GPL-3.0-or-later
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D sun_depth : filter_linear, repeat_disable;
uniform vec3 datum;
uniform sampler2D granite : filter_linear_mipmap, repeat_enable;
// Gate opening, bypass, observed, secondary clock. Clock stops with host.
uniform vec4 works;
uniform vec3 blossom;
uniform float age;
varying vec3 point;
varying vec3 facing;
varying vec3 eye;
varying vec3 site;

// One compact projection for all of the cut stone. Filter visibility,
// not height, across the edges of a casting arch. The two rays match
// tools/copper_dam/light.gd. Fine running metalwork only receives light.
vec2 occlusion(vec3 pos) {
	vec2 xy = (pos.xz+vec2(25.5,26.))/44.;
	vec2 q = (xy-vec2(.86,-.49)*pos.y/44.)*512.-.5;
	ivec2 i = clamp(ivec2(floor(q)),ivec2(0),ivec2(510));
	vec4 alt = vec4(texelFetch(sun_depth,i,0).r,
		texelFetch(sun_depth,i+ivec2(1,0),0).r,
		texelFetch(sun_depth,i+ivec2(0,1),0).r,
		texelFetch(sun_depth,i+ivec2(1,1),0).r);
	vec4 shade = smoothstep(vec4(.066),vec4(.248),alt*20.-3.-pos.y);
	vec2 sides = mix(shade.xz,shade.yw,fract(q.x));
	float height = texture(sun_depth,xy).g*20.-3.-pos.y;
	return vec2(mix(sides.x,sides.y,fract(q.y)),smoothstep(.072,.36,height));
}

// Local light and contact falloff are evaluated only on the deck flags.
float foot(vec2 p, vec2 half_size) {
	return length(max(abs(p)-half_size,vec2(0.)));
}

vec3 deck(vec3 stone, vec2 p) {
	float left = foot(p-vec2(-6.01,-3.18),vec2(1.27,.63));
	float right = foot(p-vec2(6.04,-4.1),vec2(1.27,.63));
	float doors = foot(vec2(abs(p.x)-4.23,p.y-7.69),vec2(.62,.73));
	float shadow = min(doors,min(left,right));
	float edges = min(8.36-abs(p.x),9.92-abs(p.y-1.5));
	float light = 1.-.52*(1.-smoothstep(0.,.79,shadow));
	light -= .18*(1.-smoothstep(.0,1.23,edges));
	vec2 lantern = vec2(abs(p.x)-4.08,p.y-7.76);
	vec2 rail = vec2(abs(p.x)-4.28,p.y+8.48);
	vec2 instrument = vec2(abs(p.x)-5.93,p.y+(p.x<0.?2.56:3.46));
	vec3 warm = vec3(.37,.17,.045)/(1.+dot(lantern,lantern));
	warm += vec3(.21,.11,.046)/(1.+dot(rail,rail));
	vec3 cool = vec3(.012,.056,.064)/(1.+dot(instrument,instrument));
	cool += vec3(.0,.107,.119)*exp(-.47*abs(p.y+8.42));
	return stone*light+(warm+cool)*light;
}

void vertex() {
	point = VERTEX;
	facing = mat3(MODEL_MATRIX)*VERTEX;
	site = facing+(MODEL_MATRIX[3].xyz-datum);
	eye = CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 v = normalize(eye);
	vec3 n = normalize(cross(dFdx(facing),dFdy(facing)));
	n = dot(n,v)<0. ? -n : n;
	vec3 a = abs(n);
	vec2 plane = vec2(point.x+.67*point.z,point.y-.13*point.z+.09*point.x);
	vec2 p = mix(plane,point.xz,smoothstep(.24,.87,a.y));
	vec3 grain = texture(granite,p*.17).rgb;
	vec3 fleck = texture(granite,p*.82+.074*grain.rg).rgb;
	float patina = smoothstep(.41,.64,grain.r*.6+fleck.b*.4+.09*age);
	float finish = floor(COLOR.a*8.+.5);
	float metal = float(finish==1. || finish==2.);
	float lamp = float(finish>=3. && finish<7.5);
	vec2 shade = occlusion(site);
	float cut = dot(n,normalize(vec3(.76,.92,.40)));
	float sky = clamp(.48+.48*n.y,.0,1.);
	float key = max(cut,0.);
	vec3 tint = COLOR.rgb;
	float wear = .75+grain.r*.47+fleck.g*.29;
	tint *= mix(wear,.95+.11*fleck.b,metal);
	// Patinated copper picks up cold deposits in the shadow of the cut.
	if (finish==1.) {
		tint = mix(tint,vec3(.18,.43,.39),patina*(.21+.16*age));
	} else if (finish==2.) {
		tint = mix(tint,vec3(.38,.79,.59),patina*.32);
		tint = mix(tint,tint*blossom+.14*blossom,.13);
	}
	vec3 ambient = vec3(.325,.418,.535)+sky*vec3(.135,.136,.148);
	ambient *= 1.-.18*shade.y-.095*shade.x;
	vec3 direct = vec3(.63,.498,.33)*(.16+.84*key)*(1.-.86*shade.x);
	vec3 base = tint*(ambient+direct);
	float wash = (1.-smoothstep(2.8,6.1,abs(site.x)))*smoothstep(8.,12.,-site.z);
	wash *= 1.-smoothstep(4.,8.,site.y);
	base += vec3(.019,.125,.156)*wash*(.67+.33*sin(site.x*3.+works.w*3.14159265));
	float edge = 1.-abs(dot(v,n));
	base += vec3(.057,.16,.20)*pow(edge,3.)*(.37+.89*metal);
	float glint = max(0.,dot(n,normalize(v+vec3(.59,.66,.46))));
	base += metal*(vec3(.66,.55,.36)*pow(glint,19.)+vec3(.046,.046,.046)*sky)*(1.-shade.x*.71);
	base += vec3(.25,.17,.060)*max(0.,-n.x)*(.42+.38*key)*metal;
	if (finish==8.) {
		base = deck(base,point.xz);
	}
	if (lamp>.5) {
		float wave = sin(works.w*6.2831853*.375+point.y*1.17);
		vec3 enamel = COLOR.rgb;
		if (finish==4.) {
			vec3 warning = mix(vec3(1.,.54,.21),vec3(1.,.83,.37),works.y);
			enamel = mix(warning,vec3(.31,1.,.86),works.x);
		} else if (finish==5.) {
			enamel = mix(vec3(.34,.19,.12),vec3(1.,.83,.41),works.y);
		} else if (finish==6.) {
			enamel *= blossom;
			enamel *= .68+.34*key;
		} else if (finish==7.) {
			enamel = mix(vec3(1.,.85,.29),vec3(.38,1.,.87),works.z);
		}
		base = enamel*(.868+.062*wave+.154*key+.041*n.x)+vec3(.052,.039,.022);
	}
	ALBEDO = OUTPUT_IS_SRGB ? base : base*base;
}
